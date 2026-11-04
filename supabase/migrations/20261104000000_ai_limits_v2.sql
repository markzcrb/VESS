-- AI limits v2 (mirrors what was applied live on 2026-11-04; reconstructed from its description,
-- compare with the live definitions before pushing: see README.md, "Check against live").
-- Limits per day: free Coach 3 / photo+menu 1 / Chef 1 (unchanged); UMEVA+ 30 / 30 / 10; testers 50 / 30 / 30.
-- UMEVA+ counts Production and Sandbox subscriptions (App Review buys in Sandbox); Xcode and LocalTesting don't.
-- Burst limit: at most 1 AI call per 5 s and 30 per hour per user; consume_ai_quota answers -2 then
-- (20261104000100_ai_burst_code.sql changes that to -3).
-- ai_calls keeps only the time of each call for a day, for the burst limit: no content, kind or result.

create table if not exists public.ai_calls (
  user_id uuid not null,
  at timestamptz not null default now()
);
create index if not exists ai_calls_user_at on public.ai_calls (user_id, at desc);
alter table public.ai_calls enable row level security;
revoke all on public.ai_calls from public, anon, authenticated;

create or replace function public.ai_user_plan(p_user uuid)
returns text language sql stable set search_path = '' as $$
  select case
    when exists (select 1 from public.ai_testers t where t.user_id = p_user) then 'tester'
    when exists (
      select 1 from public.subscriptions s
      where s.user_id = p_user and s.revoked_at is null and s.expires_at > now()
        and s.environment in ('Production','Sandbox')
    ) then 'plus'
    else 'free'
  end;
$$;

create or replace function public.ai_user_daily_limit(p_user uuid, p_kind text)
returns integer language sql stable set search_path = '' as $$
  select case
    when public.ai_daily_limit(p_kind) = 0 then 0
    else case public.ai_user_plan(p_user)
      when 'tester' then case p_kind when 'coach' then 50 when 'photo' then 30 when 'chef' then 30 end
      when 'plus'   then case p_kind when 'coach' then 30 when 'photo' then 30 when 'chef' then 10 end
      else public.ai_daily_limit(p_kind)
    end
  end;
$$;

-- Returns remaining for today (>= 0), -1 the user's daily limit, -2 the global cap or the burst limit.
create or replace function public.consume_ai_quota(p_user uuid, p_kind text)
returns integer language plpgsql security definer set search_path = '' as $$
declare
  lim integer := public.ai_user_daily_limit(p_user, p_kind);
  used integer;
  g integer;
begin
  if p_user is null then raise exception 'no user'; end if;
  if lim = 0 then raise exception 'unknown kind'; end if;

  -- One call at a time per user, so two parallel calls can't both pass the burst check.
  perform pg_advisory_xact_lock(hashtextextended(p_user::text, 0));
  delete from public.ai_calls where user_id = p_user and at < now() - interval '1 day';
  if exists (select 1 from public.ai_calls where user_id = p_user and at > now() - interval '5 seconds')
     or (select count(*) from public.ai_calls where user_id = p_user and at > now() - interval '1 hour') >= 30 then
    return -2;
  end if;

  insert into public.ai_usage_global (day, count) values ((now() at time zone 'utc')::date, 1)
  on conflict (day) do update set count = public.ai_usage_global.count + 1
    where public.ai_usage_global.count < public.ai_global_daily_limit()
  returning count into g;
  if g is null then return -2; end if;
  insert into public.ai_usage (user_id, day, kind, count)
  values (p_user, (now() at time zone 'utc')::date, p_kind, 1)
  on conflict (user_id, day, kind) do update set count = public.ai_usage.count + 1
    where public.ai_usage.count < lim
  returning count into used;
  if used is null then
    update public.ai_usage_global set count = greatest(count - 1, 0) where day = (now() at time zone 'utc')::date;
    return -1;
  end if;
  insert into public.ai_calls (user_id) values (p_user);
  return lim - used;
end $$;

revoke all on function public.ai_user_plan(uuid) from public, anon, authenticated;
revoke all on function public.ai_user_daily_limit(uuid, text) from public, anon, authenticated;
revoke all on function public.consume_ai_quota(uuid, text) from public, anon, authenticated;
grant execute on function public.ai_user_plan(uuid) to service_role;
grant execute on function public.ai_user_daily_limit(uuid, text) to service_role;
grant execute on function public.consume_ai_quota(uuid, text) to service_role;

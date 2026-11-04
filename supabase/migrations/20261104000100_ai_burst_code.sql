-- The burst limit (1 call per 5 s, 30 per hour per user) gets its own code, -3, so the edge
-- functions can tell it from the global cap (-2) and answer 429 slow_down with Retry-After.
-- consume_ai_quota returns: remaining (>= 0), -1 user's daily limit, -2 global cap, -3 burst limit.
-- Only the burst branch changes from 20261104000000_ai_limits_v2.sql.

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
    return -3;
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

revoke all on function public.consume_ai_quota(uuid, text) from public, anon, authenticated;
grant execute on function public.consume_ai_quota(uuid, text) to service_role;

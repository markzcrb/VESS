-- Anonymous daily totals of AI usage, to see what each AI feature costs. One row per UTC day,
-- kind, provider and model with counters only: no user, message, photo or answer, and no link
-- to anyone. The edge functions add to it after a successful upstream call (log_ai_tokens).

create table if not exists public.ai_token_usage (
  day date not null default (now() at time zone 'utc')::date,
  kind text not null,
  provider text not null,
  model text not null,
  calls integer not null default 0 check (calls >= 0),
  input_tokens bigint not null default 0 check (input_tokens >= 0),
  output_tokens bigint not null default 0 check (output_tokens >= 0),
  primary key (day, kind, provider, model)
);
alter table public.ai_token_usage enable row level security;
revoke all on public.ai_token_usage from public, anon, authenticated;

-- Adds one call and its tokens to today's row.
create or replace function public.log_ai_tokens(p_kind text, p_provider text, p_model text, p_in bigint, p_out bigint)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if p_kind not in ('coach', 'photo', 'menu', 'chef', 'prices') then raise exception 'unknown kind'; end if;
  insert into public.ai_token_usage (day, kind, provider, model, calls, input_tokens, output_tokens)
  values ((now() at time zone 'utc')::date, p_kind, left(coalesce(p_provider, 'unknown'), 32), left(coalesce(p_model, 'unknown'), 64),
          1, greatest(coalesce(p_in, 0), 0), greatest(coalesce(p_out, 0), 0))
  on conflict (day, kind, provider, model) do update set
    calls = public.ai_token_usage.calls + 1,
    input_tokens = public.ai_token_usage.input_tokens + excluded.input_tokens,
    output_tokens = public.ai_token_usage.output_tokens + excluded.output_tokens;
end $$;

revoke all on function public.log_ai_tokens(text, text, text, bigint, bigint) from public, anon, authenticated;
grant execute on function public.log_ai_tokens(text, text, text, bigint, bigint) to service_role;

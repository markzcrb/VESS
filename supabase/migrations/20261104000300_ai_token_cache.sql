-- Prompt caching for Coach: Anthropic reports cached input separately from input_tokens
-- (cache_read_input_tokens at 0.1x, cache_creation_input_tokens at 1.25x the base input price).
-- Two more anonymous totals per day, kind, provider and model. Still no user id.

alter table public.ai_token_usage
  add column if not exists cache_read_tokens bigint not null default 0,
  add column if not exists cache_write_tokens bigint not null default 0;

drop function if exists public.log_ai_tokens(text, text, text, bigint, bigint);

create or replace function public.log_ai_tokens(
  p_kind text, p_provider text, p_model text, p_in bigint, p_out bigint,
  p_cache_read bigint default 0, p_cache_write bigint default 0)
returns void
language plpgsql
security definer
set search_path to ''
as $function$
begin
  if p_kind not in ('coach', 'photo', 'menu', 'chef', 'prices') then raise exception 'unknown kind'; end if;
  insert into public.ai_token_usage (day, kind, provider, model, calls, input_tokens, output_tokens, cache_read_tokens, cache_write_tokens)
  values ((now() at time zone 'utc')::date, p_kind, left(coalesce(p_provider, 'unknown'), 32), left(coalesce(p_model, 'unknown'), 64),
          1, greatest(coalesce(p_in, 0), 0), greatest(coalesce(p_out, 0), 0),
          greatest(coalesce(p_cache_read, 0), 0), greatest(coalesce(p_cache_write, 0), 0))
  on conflict (day, kind, provider, model) do update set
    calls = public.ai_token_usage.calls + 1,
    input_tokens = public.ai_token_usage.input_tokens + excluded.input_tokens,
    output_tokens = public.ai_token_usage.output_tokens + excluded.output_tokens,
    cache_read_tokens = public.ai_token_usage.cache_read_tokens + excluded.cache_read_tokens,
    cache_write_tokens = public.ai_token_usage.cache_write_tokens + excluded.cache_write_tokens;
end $function$;

revoke all on function public.log_ai_tokens(text, text, text, bigint, bigint, bigint, bigint) from public, anon, authenticated;
grant execute on function public.log_ai_tokens(text, text, text, bigint, bigint, bigint, bigint) to service_role;

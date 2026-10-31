-- Prices (PRICES-API.md). Shared, per country and food. Never stores who asked.
-- price_cache: Open Prices medians (7 days) and AI estimates (30 days).
-- price_typical: hand-checked typical prices, no expiry.
-- price_rate: per-minute request counts under a one-way hash, kept 2 minutes, for the 60/min limit.
-- price_ai_daily: project-wide daily cap on AI estimate calls (wallet protection).

create table if not exists public.price_cache (
  country text not null check (country ~ '^[A-Z]{2}$'),
  item_key text not null check (length(item_key) <= 120),
  currency text not null check (currency ~ '^[A-Z]{3}$'),
  amount numeric(12,2) not null check (amount > 0),
  basis text not null check (basis in ('kg','unit')),
  unit_grams numeric(8,1) check (unit_grams is null or unit_grams > 0),
  source text not null check (source in ('open_prices','ai_estimate')),
  reports integer,
  confidence text not null check (confidence in ('high','medium','low')),
  as_of date not null,
  expires_at timestamptz not null,
  primary key (country, item_key)
);
create index if not exists price_cache_expires on public.price_cache (expires_at);

create table if not exists public.price_typical (
  country text not null check (country ~ '^[A-Z]{2}$'),
  food_key text not null,
  currency text not null check (currency ~ '^[A-Z]{3}$'),
  amount numeric(12,2) not null check (amount > 0),
  basis text not null check (basis in ('kg','unit')),
  unit_grams numeric(8,1),
  updated_at timestamptz not null default now(),
  primary key (country, food_key)
);

create table if not exists public.price_rate (
  caller text not null,
  minute timestamptz not null,
  n integer not null default 0,
  primary key (caller, minute)
);

create table if not exists public.price_ai_daily (
  day date primary key default (now() at time zone 'utc')::date,
  count integer not null default 0
);

alter table public.price_cache enable row level security;
alter table public.price_typical enable row level security;
alter table public.price_rate enable row level security;
alter table public.price_ai_daily enable row level security;
revoke all on public.price_cache, public.price_typical, public.price_rate, public.price_ai_daily from anon, authenticated;

-- Returns the caller's request count in the current minute (after counting this one).
create or replace function public.price_rate_hit(p_caller text)
returns integer language plpgsql security definer set search_path = '' as $$
declare m timestamptz := date_trunc('minute', now()); c integer;
begin
  delete from public.price_rate where minute < now() - interval '2 minutes';
  insert into public.price_rate (caller, minute, n) values (p_caller, m, 1)
  on conflict (caller, minute) do update set n = public.price_rate.n + 1
  returning n into c;
  return c;
end $$;

-- true if an AI estimate call is allowed today (cap 3000 calls a day, each up to 40 foods).
create or replace function public.consume_price_ai()
returns boolean language plpgsql security definer set search_path = '' as $$
declare c integer;
begin
  insert into public.price_ai_daily (day, count) values ((now() at time zone 'utc')::date, 1)
  on conflict (day) do update set count = public.price_ai_daily.count + 1
    where public.price_ai_daily.count < 3000
  returning count into c;
  return c is not null;
end $$;

revoke all on function public.price_rate_hit(text) from public, anon, authenticated;
revoke all on function public.consume_price_ai() from public, anon, authenticated;
grant execute on function public.price_rate_hit(text) to service_role;
grant execute on function public.consume_price_ai() to service_role;

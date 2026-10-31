-- Negative cache for prices: foods no source could price, per country, so they aren't re-asked on every open.
-- AI said unknown: 7 days. Barcode with no product name: 1 day. Never stores who asked.
create table if not exists public.price_unknown (
  country text not null check (country ~ '^[A-Z]{2}$'),
  item_key text not null check (length(item_key) <= 120),
  expires_at timestamptz not null,
  primary key (country, item_key)
);
create index if not exists price_unknown_expires on public.price_unknown (expires_at);
alter table public.price_unknown enable row level security;
revoke all on public.price_unknown from anon, authenticated;

-- Make the privacy copy hold even for people who stop using AI:
-- request times (public.ai_calls) are kept 24 hours, the prices rate-limit hash (public.price_rate) 2 minutes.
-- Before this, both were pruned only when someone made another call.

create extension if not exists pg_cron;

select cron.schedule(
  'umeva-ai-calls-cleanup',
  '* * * * *',
  $$delete from public.ai_calls where at < now() - interval '24 hours';
    delete from public.price_rate where minute < now() - interval '2 minutes';$$
);

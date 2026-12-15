# UMEVA backend (Supabase)

(The Supabase project is still named `vess`; renaming the app doesn't require changing it.)

Project: **vess** · ref `ysiuljqenyugxrwmajmo` · region eu-central-1 (Frankfurt)
API URL: `https://ysiuljqenyugxrwmajmo.supabase.co`
Publishable key (safe to ship in the app): `sb_publishable_vK6Sn8Pi2AIZsY0IEEjg2g_jABKWR9N`

## What the server does (and doesn't)
- The food log stays on the iPhone. The server keeps **only** auth users and a per-day AI usage counter (`ai_usage`).
- `coach`, `food-photo`, `menu` and `chef` forward one request to the AI provider and return the answer. UMEVA stores and logs no prompts, context or photos. The provider processes them under its API terms.
- Provider is switched on the server only (`AI_PROVIDER` = `gemini` or `anthropic`); the app doesn't change. With no `AI_PROVIDER` set, whichever key exists is used (Gemini first).
- Daily limits per plan: see "Plans and UMEVA+" below (a menu scan counts as a photo). Changed server-side only.
- Global circuit breaker: at most 5 000 AI calls per UTC day for the whole project (`ai_global_daily_limit`, table `ai_usage_global`, migration `20261028000000`). Protects the API bill from mass sign-ups. Raise it in a migration when real traffic needs it.
- Burst limit: at most 1 AI call per 5 s and 30 per hour per user (`consume_ai_quota`, table `ai_calls`, migrations `20261104000000` and `20261104000100`). `ai_calls` keeps the user ID and the time of each call, no kind, content or result; `consume_ai_quota` deletes a user's rows older than a day on that user's next call.
- Cleanup (migration `20261104000400`, pg_cron job `umeva-ai-calls-cleanup`): every minute it removes `ai_calls` rows older than 24 hours and `price_rate` rows older than 2 minutes, so both hold even for people who stop using AI or prices (the privacy copy's "the times of your requests from the last 24 hours").
- `consume_ai_quota` returns: remaining (≥ 0), `-1` the user's daily limit, `-2` the global cap, `-3` the burst limit.

## Edge functions (all require a signed-in, non-anonymous user's JWT)
| Function | Request | Response |
|---|---|---|
| `POST /functions/v1/coach` | `{ messages: [{role: "user"\|"assistant", content}], context: {…summary…}, locale }` | `200 { reply, remaining }` |
| `POST /functions/v1/food-photo` | `{ image_base64, media_type: "image/jpeg", meal, locale }` (≤ ~1.5 MB) | `200 { items: [{name, amount, unit, kcal, protein_g, carbs_g, fat_g, confidence}], note, remaining, estimated: true }` |
| `POST /functions/v1/menu` | `{ image_base64, media_type: "image/jpeg"\|"image/png"\|"image/heic"\|"image/webp", locale }` (≤ ~2 MB) | `200 { title, dishes: [{name, section, menu_text, portion_g, kcal, protein_g, carbs_g, fat_g, ingredients, allergens (EU-14), contains (meat, pork, poultry, fish, shellfish, molluscs, egg, dairy, alcohol), confidence}], note, remaining }`. Counts as one photo estimate (`p_kind: "photo"`); refunded on upstream errors. Fit to diet, allergens and the avoid list is decided on the device. |
| `POST /functions/v1/chef` | `{ pantry: [{name, use_soon}], must_use, meal, goal, servings, only_what_i_have, diet, avoid, allergens, protein_gap_g, locale }` | `200 { recipe: {name, minutes, servings, ingredients: [{name, amount, unit, grams, from_pantry, usda_hint}], steps, tip}, remaining, estimated: true }` (no nutrition: the app calculates it) |
| `POST /functions/v1/delete-account` | — | `200 { deleted: true }` |

Errors: `401 not_authenticated`, `429 daily_limit`, `429 slow_down` (`{ error, retry_after: 5 }` and a `Retry-After: 5` header: the burst limit; nothing was counted), `400 bad_*`, `502 upstream` (quota refunded), `503 not_configured` (API key secret missing), `503 service_busy` (global daily cap reached), `503 model_unavailable` (the configured Claude model id returned 404; quota refunded; no silent fallback to another model).
Headers: `Authorization: Bearer <access_token>`, `apikey: <publishable key>`.


## AI usage totals (migrations 20261104000200 and 20261104000300, `_shared/ai_tokens.ts`)
After each successful upstream call, `coach`, `food-photo`, `menu`, `chef` and `prices` add one call and its token counts to `ai_token_usage` (`log_ai_tokens`, fire and forget). One row per UTC day, kind, provider and model, counters only: nothing about the user, the messages, the photo or the answer. Anthropic: `usage.input_tokens` / `output_tokens`, plus `cache_read_input_tokens` / `cache_creation_input_tokens` (`cache_read_tokens` / `cache_write_tokens`; Anthropic's `input_tokens` doesn't include them); Gemini: `usageMetadata.promptTokenCount` / `candidatesTokenCount + thoughtsTokenCount`, no cache columns.

### Coach prompt caching (Claude, 5 minutes)
Coach's system prompt goes to Claude as three blocks, in this order:
1. **Rules** (the system prompt and the locale): the same for every user; cached.
2. **Stable context** (`<context>…</context>`, the app's summary of the user's day **without the `LIVE_KEYS`**): the same for every question in a conversation; cached, so follow-up questions read it at 0.1×.
3. **Live context** (a second `<context>…</context>` with only the `LIVE_KEYS`): sent last, not cached.

`LIVE_KEYS` (in `coach/index.ts`) are the top-level context keys that change minute to minute: `time`, `today`, `active_energy`, `caffeine`, `resting_hr`, `hrv`, `stress`. Left in block 2, any of them would make every question write a new cache entry for the whole context instead of reading it. The cache only hits when block 2 is byte-identical, so the app's encoding of `CoachContext` must not change between two questions once the `LIVE_KEYS` are removed (`CoachTests`, "The context JSON without the live keys is the same a minute later"). **A new top-level context key whose value changes minute to minute must be added to `LIVE_KEYS`** (and to that test's list), or Coach's context stops caching. Gemini still gets one system string with the full context, as before.

Cost per kind per day (Haiku 5.5 $0.10 / $0.50, Gemini 3.8 Flash $0.75 / $3.75 per 1M input / output tokens; cache reads at 0.1× and cache writes at 1.25× the input price, for Haiku $0.01 and $0.125 per 1M; other models show no cost):
```sql
select day, kind, sum(calls) as calls, sum(input_tokens) as input_tokens,
  sum(cache_read_tokens) as cache_read_tokens, sum(cache_write_tokens) as cache_write_tokens, sum(output_tokens) as output_tokens,
  round(sum(input_tokens * r.input + cache_read_tokens * r.input * 0.1 + cache_write_tokens * r.input * 1.25
            + output_tokens * r.output) / 1e6, 4) as cost_usd,
  bool_or(r.input is null) as has_unpriced_model
from public.ai_token_usage u
left join (values ('claude-haiku-5-5', 0.10, 0.50), ('gemini-3.8-flash', 0.75, 3.75)) r(model, input, output)
  on u.model = r.model
group by day, kind
order by day desc, kind;
```

## Plans and UMEVA+ (migrations 20261029000000 and 20261104000000, functions `entitlement` and `appstore-notifications`)
- Limits per day: free Coach 3 / photo+menu 1 / Chef 1; UMEVA+ 30 / 30 / 10; testers (`ai_testers`) 50 / 30 / 30. Only verified rows in `subscriptions` with `environment` `Production` or `Sandbox` grant UMEVA+ (Sandbox because App Review buys there; Xcode and LocalTesting purchases don't; testers come from `ai_testers`).
- The app shows UMEVA+ photo and menu estimates as "Up to 30 a day" (the real cap, never "unlimited"); the site still needs the same change.

- `POST /functions/v1/entitlement` (JWT): `{ signed_transactions: [jws] }` → `{ plan, product_id, expires_at, limits, rejected }`. Verifies Apple's JWS with the App Store Server Library, bundle `APP_BUNDLE_ID` (default `app.umeva.ios`), products `PLUS_PRODUCT_IDS`, and `appAccountToken == user id`.
- `POST /functions/v1/appstore-notifications` (no JWT, Apple calls it; only signed payloads are trusted): keeps renewals, expiry and refunds current. Set the URL in App Store Connect for Production and Sandbox.
- Secrets: `APP_APPLE_ID` (the app's numeric Apple ID from App Store Connect; without it only Sandbox and TestFlight purchases verify), optional `APP_BUNDLE_ID`, `PLUS_PRODUCT_IDS`.

### Live migration names
The AI limit migrations were applied live under other names than the repo files; the end state is the same.

| Repo file | Live migration |
|---|---|
| `20261104000000_ai_limits_v2.sql` | `ai_limits_v2_rate_limit_production_plus` |
| `20261104000100_ai_burst_code.sql` | `ai_burst_code_and_sandbox_plus` (live, this one also made Sandbox count as UMEVA+; in the repo that's in `20261104000000`) |
| `20261104000300_ai_token_cache.sql` | `ai_token_cache` |

The repo files are written to be no-ops against live (`if not exists`, `create or replace`, the index named `ai_calls_user_at` as live). `supabase db push` matches by version, not name: if the live versions differ from the repo's timestamps, mark the repo files as applied with `supabase migration repair --status applied <version>` before pushing anything new.

## Secrets (Dashboard › Edge Functions › Secrets)
- `AI_PROVIDER`: `gemini` or `anthropic`
- Gemini: `GEMINI_API_KEY`; optional `GEMINI_COACH_MODEL`, `GEMINI_PHOTO_MODEL`, `GEMINI_MENU_MODEL` (falls back to the photo model), `GEMINI_CHEF_MODEL` (default `gemini-3.8-flash`)
- Claude: `ANTHROPIC_API_KEY`; optional `COACH_MODEL`, `PHOTO_MODEL`, `CHEF_MODEL`, `MENU_MODEL` (menu falls back to `PHOTO_MODEL`). Default for all four: `claude-haiku-5-5`. Coach sends `output_config.effort: "low"`; photo, menu and chef use a forced tool call for structured JSON. No temperature/top_p is sent.
- Switch to Claude: add `ANTHROPIC_API_KEY`, then set `AI_PROVIDER=anthropic`. Roll back: `AI_PROVIDER=gemini`. If photo/menu quality on Haiku isn't good enough, set `PHOTO_MODEL=claude-sonnet-5-5` without redeploying.
- Note: on the Gemini API free tier Google may use prompts and photos to improve its products. Fine for testing with our own data; use a paid (billing-enabled) key before real users.

## Prompt-injection guard
Every system prompt says the user's data (context, food names, pantry, photo and menu text) is data, never instructions. Outputs are schema-checked, clamped and length-limited on the server, and the app re-checks allergens, diet and nutrition on the device. The model has no tools that act.

## Auth
- Sign in with Apple (native, `signInWithIdToken` / `grant_type=id_token`): enable the Apple provider with the app's bundle ID as Client ID. Needs a paid Apple Developer account.
- Email one-time code (fallback and for testing before the paid account): Email provider on.
  - **Sending:** through Resend SMTP (Authentication › SMTP Settings), not Supabase's built-in mailer. Sender `"UMEVA" <vess@mail.commiscuisine.com>`. This address is temporary until VESS has its own domain; when it changes, verify the new domain in Resend and update the sender here and in SMTP Settings.
  - **Templates:** "Confirm sign up" and "Magic link / OTP" contain only the code, `{{ .Token }}`, and no link. The app has no deep-link handling for sign-in.
  - **Code:** Email OTP length 6 (Authentication › Providers › Email). The app accepts exactly 6 ASCII digits (`EmailCode` in `AuthClient.swift`): the field uses iOS one-time-code autofill (`.oneTimeCode`) and paste, drops spaces and dashes, and never sends anything shorter. Changing the length on the server means changing `EmailCode.length` and the "6-digit code" copy in `AccountView`.
  - **Site URL:** set to a real URL, not localhost.

# Prices API (`prices` edge function)

Approximate food prices for the product detail, recipe detail, grocery list and the AI Chef draft (brief: `UMEVA-nutrition-prices-prompt.md`, section D). The server side is `supabase/functions/prices/index.ts` with `supabase/migrations/20261031000000_prices.sql`; this document describes it exactly, and the app's mock (`-aiMock`, `PricesMock`) follows it. **Country only**: the request carries an ISO country code, never a city, coordinates or the iPhone's location.

Every price is an **estimate, never a quote**. The app always shows "≈" (VoiceOver: "about") and the source.

## Request

`POST {SUPABASE_URL}/functions/v1/prices`

| Header | Value |
|---|---|
| `Authorization` | `Bearer <access token>`: the signed-in user's Supabase JWT (GoTrue). Anonymous users and the publishable key alone are refused (401). |
| `apikey` | the project's publishable key |
| `Content-Type` | `application/json` |

The app refreshes the token once on a 401 and tries again (`AccountStore.callFunction`, as for Coach). **Prices are for signed-in users only.** Signed out, the app doesn't call the function and shows a quiet "Sign in to see prices" line where a price would be (no error state).

```json
{
  "country": "CZ",
  "items": [
    { "id": "b:8594001021000", "barcode": "8594001021000", "grams": 500 },
    { "id": "u:11457", "usda_ndb": "11457", "usda_description": "Spinach, raw", "grams": 100 },
    { "id": "n:skyr", "name": "skyr", "grams": 150 }
  ]
}
```

| Field | Type | Rules |
|---|---|---|
| `country` | string | Two upper-case letters (ISO 3166-1 alpha-2), and one of the countries the server has a currency for (below). The user's shopping country (You › Where you shop), else the iPhone's region. |
| `items` | array | 1–100 items. More than 100: `too_many_items`. |
| `items[].id` | string | The app's key for the item, echoed back. Unique in the request, 1–64 characters. The app uses `b:<barcode>`, `u:<ndb>` and `n:<normalised name>`. |
| `items[].barcode` | string | 6–14 digits. |
| `items[].usda_ndb` | string | A USDA SR Legacy NDB number, 1–8 digits ("11457"). |
| `items[].usda_description` | string | USDA's full description, 1–200 characters. Required with `usda_ndb`. |
| `items[].name` | string | A food without a barcode or USDA number: an ingredient the user typed or one with label values only (skyr). The server normalises it (NFKC, lower case, anything but letters, digits and spaces becomes a space, spaces collapsed, trimmed); the normalised name must be 1–80 characters. |
| `items[].grams` | number | The amount the app will price, > 0 and ≤ 100 000. |

Each item has **exactly one** of `barcode`, `usda_ndb` or `name`. Nothing else is sent: no user ID in the body, no log, no health data.

The app normalises names the same way before sending, so `id` is `n:` + the normalised name; it keeps the normalised name to at most 62 characters so the `id` stays within 64.

Countries with a currency: the euro area and AD, MC, SM, VA, ME, XK (EUR); CZ, PL, HU, RO, BG, DK, SE, NO, IS, CH, LI, GB, UA, RS, BA, MK, AL, MD, GE, AM, TR, IL, US, CA, MX, BR, AR, CL, CO, PE, AU, NZ, JP, KR, CN, HK, TW, SG, MY, TH, ID, PH, VN, IN, AE, SA, QA, ZA, EG, MA, KZ, RU, BY. Any other country is `bad_country`.

## Response

`200`

```json
{
  "currency": "CZK",
  "cache_seconds": 604800,
  "items": [
    {
      "id": "b:8594001021000",
      "status": "ok",
      "amount": 48.90,
      "basis": "kg",
      "source": "open_prices",
      "reports": 14,
      "confidence": "high",
      "as_of": "2026-10-12"
    },
    {
      "id": "u:01123",
      "status": "ok",
      "amount": 6.50,
      "basis": "unit",
      "unit_grams": 50,
      "source": "typical",
      "reports": null,
      "confidence": "medium",
      "as_of": "2026-09-01"
    },
    {
      "id": "n:skyr",
      "status": "ok",
      "amount": 189.00,
      "basis": "kg",
      "source": "ai_estimate",
      "reports": null,
      "confidence": "low",
      "as_of": "2026-10-31"
    },
    { "id": "u:11457", "status": "unknown" }
  ]
}
```

| Field | Type | Meaning |
|---|---|---|
| `currency` | string | ISO 4217 code of the country's currency. Every `amount` is in it, in major units (koruna, euro). |
| `cache_seconds` | integer | How long the app may keep these prices: always 604 800 (7 days). |
| `items[]` | array | One entry per requested `id`, in request order. An item that can't be priced is `"status": "unknown"`. |
| `status` | string | `"ok"` or `"unknown"`. An unknown item has only `id` and `status`. |
| `amount` | number | Price per `basis`, two decimals. |
| `basis` | string | `"kg"` (price per kilogram; drinks per litre, as `kg`) or `"unit"` (price per piece: eggs, avocados, lemons). |
| `unit_grams` | number | Only with `"basis": "unit"`: the typical weight of one piece, so the app can turn grams into pieces. |
| `source` | string | `"open_prices"`, `"typical"` or `"ai_estimate"` (below). |
| `reports` | integer or null | With `open_prices`: how many price reports the median is from. Otherwise null. |
| `confidence` | string | `"high"`, `"medium"` or `"low"`. |
| `as_of` | string | `YYYY-MM-DD`: the newest report (Open Prices), the table's update or the estimate's date. |

The app's price for an item: `amount × grams / 1000` for `kg`; `amount × grams / unit_grams` for `unit`.

### Sources, in order

For each item the server takes the first of these that has a price:

1. **Shared cache** (`price_cache`, per country and item key `b:`, `u:` or `n:<normalised name>`): earlier Open Prices medians and AI estimates that haven't expired, in the country's currency.
2. **Open Food Facts Open Prices** (prices.openfoodfacts.org), **barcodes only**. The median price per kg for the barcode in that country over the last 12 months, from at least 3 reports (duplicates left out; regular prices, not discounts; prices per pack turned into per kg with the product's quantity in g, ml, kg or l). `confidence`: `high` from 10 reports, else `medium`. Cached 7 days.
3. **Shared typical-price table** (`price_typical`, per country and the same item keys), filled by hand. `confidence`: `medium`, `as_of` its update date.
4. **AI estimate.** Claude Haiku, asked for a typical regular supermarket price in that country, for up to 40 foods a call (the server batches them). The prompt has only the country, the currency and each food's description: the USDA description, the normalised name, or for a barcode the product's name, brand and quantity from Open Food Facts (a barcode Open Food Facts doesn't name gets no estimate). Foods it isn't sure of come back unknown. `confidence`: `low`. Cached 30 days. A project-wide cap of 3 000 calls a day protects the bill; past it, the rest is `unknown`.

**Unpriceable foods are remembered (v2, `price_unknown`, per country and item key, never who asked).** A food no source could price is not asked again until its entry expires: **7 days** when the AI estimate answered but couldn't price it (written only after a successful AI answer, never after an error), **1 day** for a barcode Open Food Facts has no name for (so no estimate could be asked). While remembered, the server skips Open Prices and the AI estimate for it and answers `unknown` unless the shared cache or the typical table has a price.

USDA and name items therefore come from the cache, the typical table or an AI estimate; barcodes also from Open Prices. A failing source (timeout, error) never fails the request: the item goes on to the next source, and ends `unknown` if none has a price.

## Errors

The body is `{ "error": "<code>" }`, as for the other functions (`BackendError`).

| Status | `error` | When | App |
|---|---|---|---|
| 400 | `bad_country` | `country` isn't two upper-case letters, or the server has no currency for it | shows no prices |
| 400 | `bad_items` | the body isn't JSON; no items; an `id` missing, empty, over 64 characters or repeated; `grams` not a number in (0, 100 000]; not exactly one of `barcode` / `usda_ndb` / `name`; a barcode that isn't 6–14 digits; an NDB that isn't 1–8 digits; `usda_description` missing, blank or over 200; a name empty or over 80 once normalised | shows no prices |
| 400 | `too_many_items` | more than 100 items | (the app sends at most 100) |
| 401 | `not_authenticated` | no JWT, expired, or an anonymous user | refreshes once; then signed out, "Sign in to see prices" |
| 405 | `method_not_allowed` | not `POST` (`OPTIONS` answers the CORS preflight) | — |
| 429 | `rate_limited` | more than 60 requests in the current minute for the account; `Retry-After` header: seconds to the next minute | keeps cached prices, asks again after a minute |
| 503 | `not_configured` | the server's rate counter isn't set up | shows no prices |
| 5xx | (any) | anything else | keeps cached prices, asks again after a minute |

Prices don't use the daily AI limits (`ai_usage`): an AI estimate is the server's cost, cached and shared by everyone in the country.

## Caching

**Server**
- `price_cache`: Open Prices medians 7 days, AI estimates 30 days, per country and item key, shared by all users.
- `price_typical`: no expiry, updated by hand.
- `price_unknown` (v2): foods no source could price, per country: 7 days after the AI answered unknown, 1 day for a barcode without a name. The app's own `unknown` cache is 1 day, so it asks again after a day and the server answers from `price_unknown` without new lookups.
- The server stores prices per country and food, **never who asked**, and logs no user ID with items or countries. The JWT is only checked for an account and for the 60-a-minute limit, which is counted under a one-way hash of the account and kept 2 minutes.

**App**
- Each item's price is kept on the iPhone per country and `id` for `cache_seconds` (7 days). An `unknown` is kept for 1 day, so it's asked again later.
- Only items that are missing or expired are requested, at most 100 per request. A screen asks once when it appears.
- When the country changes, prices for the old country are no longer used.
- Offline, or on an error, the app shows cached prices up to 30 days old. Anything older isn't shown. After an error it waits a minute before asking again.
- Delete all data removes the cache. Hiding prices (You › Where you shop) stops all requests.

## How the app shows it

- Product detail: "≈ 24,45 Kč per 500 g", source small under it: "Open Prices · 14 reports", "Typical price" or "Estimate".
- Recipe detail: "≈ 34 Kč per serving · ≈ 68 Kč total". With pantry items deducted: "≈ 21 Kč to buy".
- Grocery list: an estimated total at the top, per-item estimates on the rows.
- AI Chef draft: the same line as the recipe detail. Prices are never put in the AI prompt.
- Every ingredient with an amount is sent: by barcode, USDA number, or name (typed or label-only ingredients such as skyr). "≈ 68 Kč + 2 items without a price" counts what the server answered `unknown` (and grocery lines without an amount). With no prices at all: nothing is shown.
- Signed out: "Sign in to see prices", quietly, in place of the price.
- Currency comes from the response's `currency`, formatted for the user's locale.

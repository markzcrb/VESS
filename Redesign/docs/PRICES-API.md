# Prices API (`prices` edge function)

Approximate food prices for the product detail, recipe detail, grocery list and the AI Chef draft (brief: `UMEVA-nutrition-prices-prompt.md`, section D). The server builds this; the app only calls it, and builds against a mock (`-aiMock`) until it is live. **Country only**: the request carries an ISO country code, never a city, coordinates or the iPhone's location.

Every price is an **estimate, never a quote**. The app always shows "≈" (VoiceOver: "about") and the source.

## Request

`POST {SUPABASE_URL}/functions/v1/prices`

| Header | Value |
|---|---|
| `Authorization` | `Bearer <access token>`: the signed-in user's Supabase JWT (GoTrue). The publishable key alone is refused. |
| `apikey` | the project's publishable key |
| `Content-Type` | `application/json` |

The app refreshes the token once on a 401 and tries again (`AccountStore.callFunction`, as for Coach). Without an account the app doesn't call the function and shows no prices.

```json
{
  "country": "CZ",
  "items": [
    { "id": "b:8594001021000", "barcode": "8594001021000", "grams": 500 },
    { "id": "u:11457", "usda_ndb": "11457", "usda_description": "Spinach, raw", "grams": 100 }
  ]
}
```

| Field | Type | Rules |
|---|---|---|
| `country` | string | ISO 3166-1 alpha-2, upper case. The user's shopping country (You › Where you shop), else the iPhone's region. |
| `items` | array | 1–100 items. |
| `items[].id` | string | The app's key for the item, echoed back. Unique in the request, at most 64 characters. The app uses `b:<barcode>` and `u:<ndb>`. |
| `items[].barcode` | string | EAN-8, EAN-13, UPC-A or UPC-E digits. |
| `items[].usda_ndb` | string | A USDA SR Legacy NDB number ("11457"). |
| `items[].usda_description` | string | USDA's full description, at most 200 characters, for the cache and the AI estimate. Required with `usda_ndb`. |
| `items[].grams` | number | The amount the app will price, > 0 and ≤ 100 000. The response is per kg or per unit; `grams` lets the server choose the right pack or unit. |

Each item has **exactly one** of `barcode` or `usda_ndb`. Nothing else is sent: no user ID in the body, no names, no log, no health data.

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
      "id": "u:11457",
      "status": "ok",
      "amount": 189.00,
      "basis": "kg",
      "source": "ai_estimate",
      "reports": null,
      "confidence": "low",
      "as_of": "2026-10-31"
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
    { "id": "b:4000000000000", "status": "unknown" }
  ]
}
```

| Field | Type | Meaning |
|---|---|---|
| `currency` | string | ISO 4217 code of the country's currency. Every `amount` is in it, in major units (koruna, euro). |
| `cache_seconds` | integer | How long the app may keep these prices (default 7 days; the server may shorten it). |
| `items[]` | array | One entry per requested `id`, in any order. Nothing is left out: an item that can't be priced is `"status": "unknown"`. |
| `status` | string | `"ok"` or `"unknown"`. An unknown item has only `id` and `status`. |
| `amount` | number | Price per `basis`, two decimals. |
| `basis` | string | `"kg"` (price per kilogram; also used for drinks, at 1 kg = 1 l) or `"unit"` (price per piece: eggs, avocados). |
| `unit_grams` | number | With `"basis": "unit"`: the typical weight of one piece, so the app can turn grams into pieces. |
| `source` | string | `"open_prices"`, `"typical"` or `"ai_estimate"` (below). |
| `reports` | integer or null | With `open_prices`: how many price reports the median is from. Otherwise null. |
| `confidence` | string | `"high"`, `"medium"` or `"low"`. |
| `as_of` | string | `YYYY-MM-DD`: the newest report (Open Prices), the table's update or the estimate's date. |

The app's price for an item: `amount × grams / 1000` for `kg`; `amount × grams / unit_grams` for `unit`.

### Sources, in order

The server tries these in order and returns the first that answers:

1. **Open Food Facts Open Prices** (prices.openfoodfacts.org). The median price for the barcode in that country over the last 12 months. For a USDA food, the median of its Open Prices category in that country. Use this only with at least 3 reports. `confidence`: `high` from 10 reports, else `medium`. Prices per pack are turned into per kg with the product's quantity.
2. **Shared typical-price table** (`price_typical`: country, generic food key, amount, basis, unit_grams, updated_at), filled by the team and by earlier AI estimates that were checked. `confidence`: `medium`.
3. **AI estimate.** Claude Haiku, asked for a typical supermarket price in that country for the USDA description or the product. Cached per country and food for 30 days. `confidence`: `low`. The prompt has the country, the food and the currency, nothing about the user.

If a source fails (timeout, error), the server goes on to the next. If every source fails, the item is `unknown`. A failing source never fails the whole request.

## Errors

The body is `{ "error": "<code>" }`, as for the other functions (`BackendError`).

| Status | `error` | When | App |
|---|---|---|---|
| 400 | `bad_country` | `country` isn't an ISO alpha-2 code | shows no prices |
| 400 | `bad_items` | no items, more than 100, duplicate `id`, both or neither of `barcode` / `usda_ndb`, `grams` out of range | shows no prices |
| 401 | (any) | no JWT, expired or not a user's | refreshes once; then signed out, no prices |
| 429 | `rate_limited` | more than 60 requests a minute for the user; `Retry-After` header in seconds | keeps cached prices, retries after `Retry-After` |
| 503 | `not_configured` | the function's sources aren't set up | shows no prices |
| 5xx | (any) | anything else | keeps cached prices, retries on the next screen visit |

Prices don't use the daily AI limits (`ai_usage`): an AI estimate is the server's cost, cached and shared by everyone in the country.

## Caching

**Server**
- Open Prices medians: per country and barcode (or category), 7 days.
- AI estimates: per country and food (barcode or NDB), 30 days. Shared by all users.
- `price_typical`: no expiry, updated by hand.
- The server stores prices per country and food, **never who asked**. It logs no user ID with items or countries. The JWT is used only to check that the caller has an account and for the rate limit.

**App**
- Each item's price is kept on the iPhone per country and `id` for `cache_seconds` (7 days). An `unknown` is kept for 1 day, so it's asked again later.
- Only items that are missing or expired are requested, at most 100 per request. A screen asks once when it appears.
- When the country changes, prices for the old country are no longer used.
- Offline, or on an error, the app shows cached prices up to 30 days old. Anything older isn't shown.
- Delete all data removes the cache. Hiding prices (You › Where you shop) stops all requests.

## How the app shows it

- Product detail: "≈ 24,45 Kč per 500 g", source small under it: "Open Prices · 14 reports", "Typical price" or "Estimate".
- Recipe detail: "≈ 34 Kč per serving · ≈ 68 Kč total". With pantry items deducted: "≈ 21 Kč to buy".
- Grocery list: an estimated total at the top, per-item estimates on the rows.
- AI Chef draft: the same line as the recipe detail. Prices are never put in the AI prompt.
- Items without a price: "≈ 68 Kč + 2 items without a price". With no prices at all: nothing is shown.
- Currency comes from the response's `currency`, formatted for the user's locale.

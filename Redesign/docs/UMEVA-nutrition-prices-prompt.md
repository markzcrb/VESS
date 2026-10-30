# UMEVA: UI fixes, custom pantry date, vitamins and minerals, shopping country and prices

Branch `redesign`. One commit per item, tests green, verified on Mark's iPhone 17 Pro in light and dark. Never push to `main`. Do A first (small fixes), then B, C and D in order. Stop after B for a check-in with Mark.

## A. UI fixes from Mark's screenshots
1. **W01 Hydration ring.** The sublabel "of 1,6 L · last drink 3:49 AM" is wider than the inside of the ring and touches the track. Inside every ScoreRing, the sublabel gets a maximum width of the inner circle minus 16 pt and wraps to 2 lines: "of 1,6 L" / "last drink 3:49 AM". Check all rings with long sublabels (W01, F01, S01, Energy, Sleep) at the default size and AX5.
2. **Recipe detail with a photo.** At rest, a pale header band covers the top of the hero photo with a hard edge under the back button.
   - Over a hero photo, the header is fully transparent at rest. Only the floating back button shows.
   - The material and the centred title fade in once the photo has scrolled under the header (as done for the title).
   - Same on every screen with a hero image.
3. **AI recipe draft: the back button looks doubled** (an offset second outline around the circle). Use the same back button component as every other pushed screen, with no extra border, shadow or background behind it. Then compare its size and position with recipe detail pixel for pixel.
4. **Pantry item: custom expiry date.**
   - Add a chip "Pick a date…" after "No date". It opens the shared date sheet: future dates only, today selectable.
   - The chosen date shows as the selected chip ("12 Nov"). The subtitle shows "Fridge · expires 12 Nov".
   - Do the same in the Add-to-pantry flow.
   - Unit test: a custom date survives save and reload and drives the "use soon" logic.

## B. Vitamins, minerals and other nutrients
The goal is a full nutrition label like the big trackers, built from the data we already have.
- **Data**
  - Regenerate the bundled USDA SR Legacy food data with the micronutrients. Source: USDA FoodData Central SR Legacy download (CSV), and keep the converter script in `scripts/`. Fields, per 100 g, null when USDA has no value:
    - fibre, sugars, saturated fat, monounsaturated fat, polyunsaturated fat, trans fat, cholesterol;
    - sodium and salt (sodium × 2.5);
    - potassium, calcium, iron, magnesium, zinc, phosphorus, selenium, copper, manganese;
    - vitamins A (RAE), C, D, E, K, B1, B2, B3, B5, B6, folate (B9) and B12.
  - Keep the bundle size reasonable: store compactly and report the size before and after.
  - Map the same fields from Open Food Facts `nutriments` for barcode products, when present.
  - Recipes: recalculate every recipe's per-serving micronutrients from its ingredients with the same script that computes macros. Unknown values stay unknown and are never zero.
- **Food detail ("Nutrition facts")**, under the existing macros:
  - Carbs: fibre and sugars.
  - Fat: saturated, mono, poly and trans.
  - Other: cholesterol, salt and sodium.
  - **Vitamins** and **Minerals**, each value with % of the EU Nutrient Reference Value, from Regulation 1169/2011, Annex XIII. Put the NRVs in one table in code and test them.
  - A missing value shows "—", never 0.
  - Collapsible sections, the same row style as the rest of the app, and numbers through the shared formatter.
- **Day view.** Nutrition › a new "Nutrients" screen: today's totals with % of NRV and bars. Mark nutrients with partial data as "partial: some foods have no data". 7- and 30-day averages.
- **Recipe detail.** A "Nutrition facts" row opens the same list per serving.
- **Plans** (Mark to confirm; default):
  - free: food detail with all nutrients, and today's Nutrients screen;
  - UMEVA+: 7- and 30-day nutrient averages and trends.
- **Coach.** Add micronutrient day totals to `CoachContext` only as already consented nutrition data, and update the disclosure text and its key test.
- Tests: the converter on 5 known foods against USDA values, NRV %, recipe aggregation with unknowns, and the formatting.

**→ Stop here.** Report the data size, screenshots of food detail, Nutrients and recipe nutrition facts, and wait for Mark's OK before C and D.

## C. Shopping country and city
- In You › Settings, a new **"Where you shop"** row: country (suggested from the device region) and an optional city. Ask once in onboarding, after the targets, with a skip.
- **Use:**
  - Open Food Facts search and barcode lookups prefer products sold in that country (`countries_tags`);
  - prices (D) use that country, and the city only to prefer local prices.
- **Privacy.** Stored on the device. Only the country code is sent to our server for prices. The city never leaves the iPhone unless D's Open Prices lookup needs it, and then only as a filter, not stored. Update APP-STORE-PRIVACY.md.

## D. Approximate prices for products, dishes and the grocery list
**Server** (the backend side builds this; the app only calls it). The edge function `prices`:
- input: country code plus a list of items (barcode, or generic food key and USDA description, with grams);
- output: per item an estimated price per kg or unit in the local currency, a source and a confidence;
- **sources, in order:**
  1. Open Food Facts **Open Prices** (prices.openfoodfacts.org): the median for the barcode or category in that country over the last 12 months;
  2. a shared server cache table of typical prices per country and generic food;
  3. an AI estimate (Claude Haiku, a typical supermarket price), cached per country and food for 30 days;
- always labelled as an estimate, never as a quote.

Build the app side against a mock until the function is live.

**App:**
- **Product detail:** "≈ 1,20 € per 500 g", with the source shown small ("Open Prices · 14 reports" or "estimate").
- **Recipe detail:** "≈ 3,40 € per serving · ≈ 6,80 € total" in the stats row area. When the ingredients the user already has in the pantry are deducted, also show "≈ 2,10 € to buy".
- **Grocery list:** an estimated total at the top, with per-item estimates.
- **AI Chef:** shows the estimate on the draft. Prices never enter the AI prompt unless Mark asks later.
- Currency from the country, with the shared formatter. Estimates use "≈" and the word "about" for VoiceOver.
- A setting to hide prices.
- Tests: aggregation with unknown prices (shown as "≈ 6,80 € + 2 items without a price"), currency formatting and the mock source labels.

## Report
- commits;
- before/after screenshots for A;
- B's data size, coverage and screenshots;
- C and D screenshots on the mock;
- anything for Mark to decide.

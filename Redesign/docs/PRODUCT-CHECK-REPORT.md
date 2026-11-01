# Product check: report

The barcode health check from `UMEVA-product-check-prompt.md`, steps 1–5. Branch `redesign`, not pushed. Date: 2026-11-01.

## Commits

| Step | Commit | What |
|---|---|---|
| 1 Data | e6bfd4e | Open Food Facts fields, additives table and script, FSA levels, swap search and cache |
| 2 Score | 0644d0b | `ProductScore` and the verdict line |
| 2 Fix | 5ecb46b | NOVA 2 reads "a processed culinary ingredient" (Mark) |
| 3a For you | c877290 | `ProductFit`: allergens, traces, don't-eat list, diet fit |
| 3b Swaps | c693110 | `ProductSwaps`: country, allergies, diet, higher score, best 3 |
| 3c Offline | 13547cb | Saved check per barcode; Delete all data clears it |
| 3d C01 | 8110a06 | Peek over the camera in Barcode mode |
| 3e C02 | 25d9c37 | Product check screen, `ProductDayImpact` |
| 3f C03 | 473efa3 | How the score works |
| 3g Entry points | 222ca54 | Add › Barcode, food detail row, grocery "Scan to check"; "Product found" removed |
| Strings | fdd730a | String catalog |
| Swap fix | 51064bd | Unclear diet fit is left out when a diet is set (Mark) |
| 4 Sources | 50511e1 | Sources and methods + SOURCES.md §3, WHO 2015 sugars reference, privacy notes |
| 5 UI tests | edaab04 | 4 UI tests; drink demo |
| AX5 fixes | a227212 | Header, peek and ring at accessibility sizes |

## Tests

- **Unit (VESSTests):** 582/582 on the iPhone 18 Pro simulator (iOS 27). `PlusStoreKitTests/askToBuy` failed once in the full run and passed when run on its own (StoreKit test session on the simulator; nothing in this round touches StoreKit).
- **Product check unit tests:** `ProductScoreTests`, `NutrientLevelsTests`, `ProductFitTests` (allergens, "may contain", don't-eat, diet fit, tag mapping), `ProductSwapsTests` (country, allergies, traces, diet, better score, max 3, no score), `ProductDayImpactTests`, `ProductCheckCacheTests` (offline), `AdditivesTableTests`, `ProductFactsMappingTests` and `ProductCheckClientTests` (missing data, the country is never sent), `SourcesTests/productCheck` (the page matches the constants).
- **UI (ProductCheckUITests):** 4/4 on the simulator, run again after the AX5 fixes. Covers: scan → peek → Details → How the score works → back; Log it gives a food log, and a drink log for a drink; a free user sees the swaps lock.

## Screens next to Figma

The captures are in `Redesign/Captures/product-check/`. That folder is git-ignored, so they're local only. They were taken on the simulator at @3x; the Figma frames are @1x/402 pt.

| Capture | Figma | Result |
|---|---|---|
| `c01-dark.png` | C01 272:72 | Matches; the sheet floats inset (iOS 27 sheet at a height detent) |
| `c01-light.png` | — | Tokens only, no light frame for C01 |
| `c02-dark.png` | C02 270:6790 | Matches within ~2 pt after the 150 pt ring fix |
| `c02-light.png`, `c02-light-bottom.png` | C02 272:421 | Matches |
| `c03-dark.png` | C03 272:194 | Matches |
| `c01-ax5.png`, `c02-ax5.png` | — | AX5, after the fixes in a227212 |
| `grocery-scan-dark.png` | — | Grocery "Scan to check" → peek |

Approved differences (data over mockup, Mark updates Figma):
- E322 and E500 read "no overexposure risk listed (EFSA)", and E500's function is "Stabiliser" (as in the data).
- Fibre and protein have no level mark; a Fat row is added (FSA has four nutrients).
- "% of what's left today".
- Vegan reads "No" without the ingredient.

## Additives table

726 additives, 56,730 bytes (`VESS/Resources/off-additives.json`). Built by `scripts/off-additives.py` from the Open Food Facts additives taxonomy of 2026-10-30.

## Sources and privacy

- **Sources and methods** has a "Product check" section, matched by SOURCES.md §3. It covers:
  - the score formula (UMEVA's own);
  - Nutri-Score (Santé publique France, 2023, as computed by Open Food Facts);
  - NOVA (Monteiro et al., 2019);
  - EFSA additive re-evaluations;
  - the UK front-of-pack levels;
  - WHO 2015 free sugars ("Sugars vs the 50 g reference": total sugars against a free-sugars guideline, an orientation only);
  - For you, Better swaps and In your day as UMEVA's own rules;
  - what is sent.
- **Links to that section:** Better swaps ("How swaps are chosen"), the C02 footnote and C03 ("Sources and methods").
- **Privacy:** only the barcode and, for swaps, the product's category go to Open Food Facts; tested that the country is never sent. In `APP-STORE-PRIVACY.md`, the notes and the Search History row now name the category; the labels themselves don't change.
- **Copy search** ("toxic", "dangerous", "harmful", "cure", "detox"), run over the app (`VESS/`, string catalog included), `APP-STORE-PRIVACY.md` and `Redesign/docs/appstore`: no hits in any copy. The only match is a USDA product name in the bundled food data ("HORMEL, Cure 81 Ham").

## Accessibility

- **AX5, checked on the simulator.** The fixes are in a227212:
  - the name and product line moved under the photo, because they broke mid-word beside it;
  - the peek scrolls;
  - its buttons stack;
  - "SCORE" stays inside the ring.
  - C02's tiles and scales stack and read correctly.
- **Not checked yet:**
  - C03 at AX5;
  - VoiceOver on a device (the For-you conflict is read first: `accessibilitySortPriority`, not heard yet).
- **Reduce Motion:** the product ring doesn't animate; the sheets use the system transitions.

## Still open: Mark's iPhone (Release)

Nothing in this round has run on the iPhone yet. Steps:

1. In Xcode select "Mark's iPhone 17 Pro" and the Release configuration, then Run (or `devicectl` install as for the launch-timing runs).
2. Add › Photo › Barcode: scan a pack. Check the peek appears with the camera still live, the haptic (a warning for a product with nuts, otherwise success), and that a second pack replaces the sheet.
3. Details → How it's calculated → back; Sources and methods from the footnote.
4. Log it on a food and on a drink (soda, beer or coffee): the drink must land in Hydration, not as food.
5. Airplane mode: scan a product scanned before (it shows the saved check with "You're offline."), then a new one (the offline message).
6. Food search › barcode button and Plan › Grocery › Scan to check: both show the peek.
7. Settings › Accessibility › Larger Text at the largest size: repeat 2 and 3, and check C03.
8. VoiceOver: on a product with an allergy, the For-you block is read first on C02.
9. Phone test suite: run VESSTests and ProductCheckUITests on the iPhone (MCP RunSomeTests works there).

## Five products from Mark's kitchen

To fill in after Mark scans them. Nothing here is guessed.

| # | Product (barcode) | Score · band | Verdict | For you | Missing in Open Food Facts |
|---|---|---|---|---|---|
| 1 | | | | | |
| 2 | | | | | |
| 3 | | | | | |
| 4 | | | | | |
| 5 | | | | | |

## Slovak products in Open Food Facts

Not known until the five scans. The check shows "Not in the product data" for each missing field, "Not enough data for a score" without a Nutri-Score, and "Processing not known" without NOVA. The scans will show which fields Slovak products lack most often: Nutri-Score, NOVA, serving size, categories (which swaps need) or countries.

## Questions for Mark

1. SOURCES.md §4 and Sources and methods still call the 50 g sugar line on Coach's sugar chart "UMEVA's own rule". It's the same constant (`TodayRingRules.sugarLimitGrams`) that the product check now cites from WHO 2015. Should that row cite WHO too?

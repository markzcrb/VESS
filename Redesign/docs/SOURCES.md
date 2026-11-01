# Sources and methods

What UMEVA's numbers are based on, as shown in the app (You › About › Sources and methods, `VESS/Features/Profile/SourcesView.swift`). For the App Review notes and the website.

**Rule:** only sources the code actually uses. Where a rule has no published source it says "UMEVA's own rule" and explains it; no citation is invented. Each line names where it lives in the code. `SourcesTests` checks that every link is https and that the page's numbers match the code's constants; keep this file, the page and the code in step.

UMEVA is not a medical device and doesn't diagnose or treat. Talk to a doctor.

## 1. Energy needs

Your starting targets come from a published formula; you can change every one.

| Item | What the app does | Source | Code |
|---|---|---|---|
| Resting energy | Mifflin-St Jeor: 10 × weight (kg) + 6.25 × height (cm) − 5 × age, + 5 for men, − 161 for women, − 78 (the midpoint) when sex isn't given | Mifflin MD, St Jeor ST, Hill LA, Scott BJ, Daugherty SA, Koh YO. A new predictive equation for resting energy expenditure in healthy individuals. Am J Clin Nutr 1990;51(2):241–247. https://doi.org/10.1093/ajcn/51.2.241 | `NutritionTargetCalculator.restingEnergy` |
| Activity factors | × 1.2 sedentary, 1.375 light, 1.55 moderate, 1.725 active, 1.9 very active | The multipliers commonly used with this equation (no single source cited) | `NutritionTargetCalculator.activityFactor` |
| Goals | UMEVA's own rule: × 0.85 to lose weight, × 1.10 to gain weight or build muscle, otherwise × 1.0; rounded to 50 kcal; never below 1,200 kcal | UMEVA's own rule | `goalAdjustment`, `minimumCalories` |
| Protein, fat, carbs | UMEVA's own rule: protein 1.2 g/kg (1.6 to lose or gain weight, 1.8 to build muscle or high-protein diet); fat 28 % of energy (35 % lower carb); carbs the rest; 4 kcal/g protein and carbs, 9 kcal/g fat | UMEVA's own rule | `NutritionTargetCalculator.targets`, `proteinPerKilogram` |
| Workouts you enter | MET × weight (kg) × hours; recorded workouts use Apple Health's measurement | Compendium of Physical Activities. https://pacompendium.com/ | `WorkoutEnergy` |
| Fuel score | UMEVA's own summary of today's logging, not a health measurement: 40 % energy, 30 % protein, 20 % water, 10 % eating at your usual times | UMEVA's own rule (`PRODUCT-LOGIC.md` #1) | `FuelScore` |

## 2. Food data

Nutrition comes from public databases and is worked out on the iPhone.

| Item | What the app does | Source | Code |
|---|---|---|---|
| Generic foods, common foods, recipe ingredients, vitamins and minerals | Bundled SR Legacy data per 100 g | USDA FoodData Central, SR Legacy, U.S. Department of Agriculture. Public domain. https://fdc.nal.usda.gov/ | `GenericFoodDatabase`, `StarterCatalog`, `Resources/usda-sr-legacy.json` |
| Packaged products by name or barcode | Product data from the Open Food Facts API | Open Food Facts, © Open Food Facts contributors, https://world.openfoodfacts.org/ , under the Open Database License (ODbL) https://opendatacommons.org/licenses/odbl/1-0/ | `OpenFoodFactsClient`, `OpenFoodFactsMapper` |
| Food additives (product check) | Bundled table: E-number, English name, functions and EFSA's overexposure risk where present; version 2026-10-30 (the taxonomy's Last-Modified date), 726 additives, 56,730 bytes; rebuilt with `scripts/off-additives.py` | Open Food Facts additives taxonomy, © Open Food Facts contributors, https://static.openfoodfacts.org/data/taxonomies/additives.json , under the Open Database License (ODbL) | `AdditivesTable`, `Resources/off-additives.json` |
| Recipes | UMEVA's own calculation: the sum of the ingredients for their weight, divided by servings; a value an ingredient doesn't report makes the total partial | UMEVA's own calculation | `RecipeNutritionCalculator`, `RecipeDerivation` |
| Drinks | UMEVA's table of typical values per 100 ml; milk, juice, smoothies, soft, energy and sports drinks add the nutrients of a matching USDA food | UMEVA's own table; USDA SR Legacy for the linked foods | `DrinkPreset`, `DrinkNutrients` |

## 3. Vitamins and minerals

The % of daily value uses the EU's reference values for adults.

| Item | What the app does | Source | Code |
|---|---|---|---|
| % NRV | Nutrient Reference Values for adults | Regulation (EU) No 1169/2011, Annex XIII, Part A. https://eur-lex.europa.eu/eli/reg/2011/1169/oj | `Nutrients.swift` (NRV table) |
| Fibre target | 25 g a day by default (Fuel, Macros, Nutrients, the Fibre ring, Coach's fibre chart, You › Goals); editable | EFSA Panel on Dietetic Products, Nutrition and Allergies. Scientific Opinion on Dietary Reference Values for carbohydrates and dietary fibre. EFSA Journal 2010;8(3):1462. https://doi.org/10.2903/j.efsa.2010.1462 | `UserProfile.defaultFiberTargetGrams` |
| Sugar | 50 g reference line on Coach's sugar chart, information only | UMEVA's own rule | `TodayRingRules.sugarLimitGrams` |

## 4. Hydration, alcohol, sleep, heart

Where a published rule exists it's named; otherwise it's UMEVA's own rule, explained here.

| Item | What the app does | Source | Code |
|---|---|---|---|
| Water target | 33 ml per kg, rounded to 100 ml, between 1.5 and 4 L; editable | UMEVA's own rule | `NutritionTargetCalculator.waterTargetMilliliters` |
| How drinks count toward water | Water 100 %, tea and black coffee 90 %, juice 85 %, coffee with milk about 80 %, soft drinks 70 %, energy drinks 60 %, alcohol 0 %; editable per drink | UMEVA's own estimates | `DrinkType` / `DrinkPreset.defaultHydrationContributionPercent` |
| Caffeine limit | 400 mg a day | EFSA Panel on Dietetic Products, Nutrition and Allergies. Scientific Opinion on the safety of caffeine. EFSA Journal 2015;13(5):4102. https://doi.org/10.2903/j.efsa.2015.4102 | `CaffeineModel.dailyLimitMilligrams` |
| Caffeine in the body | Halves every 5 hours; labelled an estimate | UMEVA's own estimate | `CaffeineModel.halfLifeHours` |
| Standard drink | 10 g of alcohol; grams = ml × % ABV × 0.789 (ethanol density); 7 kcal per gram | WHO, AUDIT: The Alcohol Use Disorders Identification Test, Guidelines for Use in Primary Care, 2nd ed. (2001). https://www.who.int/publications/i/item/WHO-MSD-MSB-01.6a | `StandardDrink`, `AlcoholRules` |
| Sleep | Last night = main sleep ending 03:00–14:00; usual = median of the 28 nights before; target 8 h by default, editable | UMEVA's own rules | `SleepRules`, `UserProfile.defaultSleepTargetMinutes` |
| Resting heart rate | Usual range = 10th–90th percentile of the 30 days before today | UMEVA's own rule | `HeartRules` (`HealthRules.swift`) |
| Stress estimate | HRV and resting heart rate against the user's own 28-day baseline; an estimate, not a medical measurement | UMEVA's own rule | `StressRules` (`HealthRules.swift`) |
| BMI ranges | WHO adult ranges | World Health Organization, body mass index. https://www.who.int/data/gho/data/themes/topics/topic-details/GHO/body-mass-index | `BodyRules` (`HealthRules.swift`) |

## 5. Prices

Approximate prices, always estimates, never quotes (`PRICES-API.md`).

| Item | What the app does | Source | Code |
|---|---|---|---|
| Products | Median price in the country over the last 12 months, from at least 3 reports | Open Food Facts Open Prices. https://prices.openfoodfacts.org/ | `supabase/functions/prices` |
| Typical prices | A table of typical prices per country, kept by UMEVA | UMEVA's own table (`price_typical`) | `supabase/functions/prices` |
| No data | An AI estimate of a typical supermarket price, shown as "Estimate" | Anthropic Claude (see 6) | `supabase/functions/prices` |

## 6. AI

Coach, photo and menu estimates and AI Chef use Anthropic's Claude. Estimates can be wrong; you can edit everything before it's saved. AI Chef's nutrition is worked out from USDA, not taken from the AI.

| Item | Source | Code |
|---|---|---|
| Anthropic Claude | https://www.anthropic.com/claude | `AIConsent`, `CoachClient`, `FoodPhotoClient`, `ChefDraft` |
| Anthropic's privacy policy | https://www.anthropic.com/legal/privacy | — |

## Not used (don't add)

Harris-Benedict, Katch-McArdle, EFSA water reference values, WHO free-sugars guidance and any other source not named above: the code doesn't use them.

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

## 3. Product check

The barcode check scores a product from published methods. Allergies and diet are shown separately ("For you") and never change the score. Only the barcode and, for swaps, the product's category go to Open Food Facts; the country, profile and allergies stay on the iPhone.

| Item | What the app does | Source | Code |
|---|---|---|---|
| Product score | UMEVA's own formula, 0–100: Nutri-Score A 60, B 45, C 30, D 15, E 0; NOVA 1: 20, 2: 15, 3: 10, 4: 0; additives 20 less 10 per high and 5 per moderate EFSA overexposure risk, never below 0. 80–100 Good, 50–79 Fair, 25–49 Poor, 0–24 Bad. No Nutri-Score: no score; no NOVA: the other parts scaled to 100. The verdict line comes from fixed phrases | UMEVA's own rule | `ProductScore` |
| Nutri-Score | The A–E grade as Open Food Facts computes it, shown on UMEVA's own scale (not the registered logo or its colours) | Santé publique France, Nutri-Score, 2023 algorithm, as computed by Open Food Facts. https://www.santepubliquefrance.fr/en/nutri-score | `ProductFacts.nutriScore` |
| NOVA | The group 1–4 as Open Food Facts reports it, with one line per group | Monteiro CA, Cannon G, Lawrence M, Costa Louzada ML, Pereira Machado P. Ultra-processed foods: what they are and how to identify them. Public Health Nutr 2019;22(5):936–941. https://doi.org/10.1017/S1368980018003762 | `ProductFacts.novaGroup`, `ProductCheckView.novaExplanation` |
| Additives | Name, functions and EFSA's overexposure risk as the bundled table records them (see 2) | EFSA food additive re-evaluations. https://www.efsa.europa.eu/en/topics/topic/food-additive-re-evaluations | `AdditivesTable` |
| Nutrient levels | Low / medium / high per 100 g for fat, saturates, sugars and salt; half for drinks | Department of Health and Social Care, Food Standards Agency. Guide to creating a front of pack (FoP) nutrition label for pre-packed products sold through retail outlets (2016). https://www.gov.uk/government/publications/front-of-pack-nutrition-labelling-guidance | `NutrientLevels` |
| Sugars vs the 50 g reference | One serving's sugars against 50 g, an orientation only: Open Food Facts reports total sugars, the guideline is about free sugars | WHO. Guideline: sugars intake for adults and children. Geneva: World Health Organization; 2015. Free sugars under 10 % of energy, about 50 g at 2,000 kcal. https://www.who.int/publications/i/item/9789241549028 | `ProductDayImpact.sugarLineGrams` (= `TodayRingRules.sugarLimitGrams`) |
| For you | Allergens and "may contain" traces against the profile's allergies and don't-eat list; vegan, vegetarian and pescatarian from the ingredient analysis and categories; what the data doesn't settle is "not clear", never a fit | UMEVA's own rule, from Open Food Facts' tags | `ProductFit` |
| Better swaps | Same most specific category, sold in the user's country (matched on the iPhone), higher score, none of the user's allergens (traces included) or don't-eat items, clearly fitting the diet when one is set; the best 3; cached 7 days per category and country | UMEVA's own rule | `ProductSwaps`, `SwapCandidateCache` |
| In your day | One serving (Open Food Facts' serving size, else 100 g or ml) as kcal against what's left of today's energy target, protein, and sugars vs the 50 g reference | UMEVA's own calculation | `ProductDayImpact` |

## 4. Vitamins and minerals

The % of daily value uses the EU's reference values for adults.

| Item | What the app does | Source | Code |
|---|---|---|---|
| % NRV | Nutrient Reference Values for adults | Regulation (EU) No 1169/2011, Annex XIII, Part A. https://eur-lex.europa.eu/eli/reg/2011/1169/oj | `Nutrients.swift` (NRV table) |
| Fibre target | 25 g a day by default (Fuel, Macros, Nutrients, the Fibre ring, Coach's fibre chart, You › Goals); editable | EFSA Panel on Dietetic Products, Nutrition and Allergies. Scientific Opinion on Dietary Reference Values for carbohydrates and dietary fibre. EFSA Journal 2010;8(3):1462. https://doi.org/10.2903/j.efsa.2010.1462 | `UserProfile.defaultFiberTargetGrams` |
| Sugars vs the 50 g reference | 50 g reference line on Coach's sugar chart: total sugars against a free-sugars guideline, an orientation only, never a warning (the same row as §3) | WHO. Guideline: sugars intake for adults and children. Geneva: World Health Organization; 2015. Free sugars under 10 % of energy, about 50 g at 2,000 kcal. https://www.who.int/publications/i/item/9789241549028 | `TodayRingRules.sugarLimitGrams`; one citation in the app: `SourcesCatalog.sugarReference` |

## 5. Hydration, alcohol, sleep, heart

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

## 6. Prices

Approximate prices, always estimates, never quotes (`PRICES-API.md`).

| Item | What the app does | Source | Code |
|---|---|---|---|
| Products | Median price in the country over the last 12 months, from at least 3 reports | Open Food Facts Open Prices. https://prices.openfoodfacts.org/ | `supabase/functions/prices` |
| Typical prices | A table of typical prices per country, kept by UMEVA | UMEVA's own table (`price_typical`) | `supabase/functions/prices` |
| No data | An AI estimate of a typical supermarket price, shown as "Estimate" | Anthropic Claude (see 7) | `supabase/functions/prices` |

## 7. AI

Coach, photo and menu estimates and AI Chef use Anthropic's Claude. Estimates can be wrong; you can edit everything before it's saved. AI Chef's nutrition is worked out from USDA, not taken from the AI.

| Item | Source | Code |
|---|---|---|
| Anthropic Claude | https://www.anthropic.com/claude | `AIConsent`, `CoachClient`, `FoodPhotoClient`, `ChefDraft` |
| Anthropic's privacy policy | https://www.anthropic.com/legal/privacy | — |

## Licences

Artwork by others that UMEVA uses, with its licence. Shown after the sections, outside `SourcesCatalog` (not a source of numbers), with the full licence text; details in `THIRD-PARTY.md`.

| Item | Source | Code |
|---|---|---|
| Country flags: flag-icons by Panayiotis Lipiridis, MIT License (full text shown) | https://github.com/lipis/flag-icons (v7.10.0), licence https://github.com/lipis/flag-icons/blob/v7.10.0/LICENSE | `VESSFlag`, `ThirdPartyLicence.flagIcons`, `Assets.xcassets/Flags` |

## Not used (don't add)

Harris-Benedict, Katch-McArdle, EFSA water reference values and any other source not named above: the code doesn't use them.

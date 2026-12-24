# Rows: which screens take the card row style

Reference: `Redesign/References/components/settings-rows.png`. Each settings, navigation, value, toggle or selection row becomes its own card (8 pt apart, no hairlines). Data tables, timelines, status and metric rows, strength set rows and the rest of Today stay hairline. Exception (2026-12-24, Mark): on Today the Energy, Protein, Fibre and Hydration rows, the Meals list, the Water block, the Habits row and the Cycle row are cards; their section headers stay tracked caps. Also cards (2026-12-24, Mark): the diary's logged foods and drinks with Caffeine, Add exercise and the Add a habit suggestions; and, with the diary's hierarchy (name `rowCardTitle`, portion secondary, kcal `rowCardValue` with a small unit, under the name at accessibility sizes), the food search results and Recent, Favourites and My foods, the Drinks list and Today's drinks, supplements, Add ingredient, Add to slot, the Habits list and the workout summary's exercises. Caffeine, Hydration and Alcohol logs, recipe lists and Plan slots stay hairline.

Inventory of every file that uses `VESSListRow`, `VESSRowGroup` or `VESSCardGroup` (grep of `VESS/`, at 675c4f0). **Mixed** means the file has both kinds: only the groups named convert.

## Design system

| File | Verdict | Reason |
|---|---|---|
| Core/DesignSystem/Components/VESSRow.swift | component | Defines the rows and groups; gets the opt-in card style |
| Core/DesignSystem/Components/VESSSwipeActions.swift | component | Swipe must work on a card row, clipped to its radius |
| Core/DesignSystem/Components/VESSDateSheet.swift | follows container | `VESSDateRow` is a value row and follows its group's style; the sheet itself has no list |
| Core/DesignSystem/Components/VESSOptionRow.swift | follows container | Selection row; styled by the group it sits in |
| Core/DesignSystem/Components/VESSHabitRow.swift | keep | Habit list with day dots (status rows); only its preview uses a group |
| Core/DesignSystem/DesignSystemGallery.swift | gallery | Shows both styles |

## Features

| File | Verdict | Reason |
|---|---|---|
| Activity/ActivityDetailViews.swift | keep | Step and workout stats are value tables |
| Activity/ActivityView.swift | mixed | Metric rows and Movement stats keep; the "Strength statistics" link row converts |
| Activity/Strength/StrengthExerciseDetailView.swift | keep | Records and history are data tables |
| Activity/Strength/StrengthExercisePicker.swift | convert | Each exercise a card, muscle-group headers in sentence case (2026-12-24, Mark) |
| Activity/Strength/StrengthStatsView.swift | keep | New bests list is data |
| Activity/Strength/StrengthSummarySheet.swift | convert | Each exercise a card on the sheet's card surface; Exercises and Energy headers in sentence case; How we count is a capsule under the energy card (2026-12-24, Mark) |
| Activity/Strength/StrengthTemplateEditor.swift | keep | Strength exercise and set rows |
| Add/AddSupplementsContent.swift | convert | Today's supplements and the catalogue are cards; every header in sentence case (2026-12-24, Mark) |
| Add/MenuScanViews.swift | keep | Dish list and dish facts are data |
| Coach/CoachView.swift | keep (sheet) | "What Coach sees" is a navigation row, but in a card-toned sheet |
| Cycle/CycleView.swift | mixed | "Log today" value rows convert, and Today's Cycle row is a card (exception); recent and all cycles keep (data) |
| Habits/AddHabitSheet.swift | convert | Suggestions are cards; every header on the sheet in sentence case (2026-12-24, Mark) |
| Habits/HabitsView.swift | convert | Today's list on Habits is cards, headers in sentence case (2026-12-24, Mark); the same list in the Add sheet stays hairline; Edit habits unchanged; Today's Habits row is a card (exception) |
| Health/HealthComponents.swift | convert | "Apple Health isn't sharing … Check access" is a navigation row |
| Health/HealthViews.swift | mixed | Sleep target setting row converts; Health hub status list, sleep stages and heart readings keep (status and metric) |
| Insights/InsightsView.swift | convert | Explore rows are navigation rows |
| Nutrition/AddDrinkSheet.swift | mixed | The Drinks list (More…) and Today's drinks are cards on the card surface, Drinks' headers in sentence case (2026-12-24, Mark); the Add drink form keeps |
| Nutrition/AddFoodSheet.swift | keep | Macro entry form fields |
| Nutrition/AlcoholView.swift | mixed | "Start an alcohol-free streak" link converts; what you logged and last 30 days keep (timeline and stats) |
| Nutrition/CaffeineView.swift | keep | Day's caffeine log (timeline) |
| Nutrition/CustomFoodForm.swift | keep | Barcode row inside a form |
| Nutrition/FoodDetailView.swift | keep | Serving and facts table |
| Nutrition/FoodSearchSheet.swift | convert | "Other ways to add", the saved foods and the search results are cards; every header inset over them (2026-12-24, Mark) |
| Nutrition/HydrationView.swift | keep | Breakdown, today's drinks and last days are data and timeline |
| Nutrition/NutrientList.swift | keep | Nutrient table |
| Nutrition/NutritionFactsList.swift | keep | Nutrition facts table |
| Nutrition/NutritionSections.swift | convert | Logged foods, drinks and Caffeine are cards (2026-12-24, Mark) |
| Nutrition/NutritionView.swift | convert | "Nutrients" is a navigation row |
| Nutrition/SavedFoodsView.swift | convert | Favourites and My foods are cards (2026-12-24, Mark) |
| Onboarding/AllSetView.swift | keep | Targets are metric rows |
| Onboarding/OnboardingSteps.swift | keep | Onboarding is its own next phase |
| Plan/AddToSlotView.swift | convert | Meals are cards, Search header in sentence case (2026-12-24, Mark) |
| Plan/GroceryViews.swift | keep | Grocery checklist and "Needed for" are data |
| Plan/PantryView.swift | keep | Pantry items are content |
| Plan/PlanTrainingSection.swift | keep | Training day cards and set rows |
| Plan/PlanView.swift | keep | Meal slots are a timeline |
| Plan/PlannedMealView.swift | keep | Ingredients table |
| Plan/RecipeView.swift | mixed | "Nutrition facts" link converts; ingredients keep |
| ProductCheck/ProductCheckView.swift | keep | Nutrient levels, additives, ingredients are data; locked swaps row is status |
| ProductCheck/ProductScoreSheet.swift | keep | Sources table in a sheet |
| Profile/AccountView.swift | convert | Account settings rows |
| Profile/PersonalProfileView.swift | convert | Personal value rows and account rows |
| Profile/ProfileEditViews.swift | mixed | Goals (selection and value) and Body (value and toggle) convert; Nutrition preferences keeps: its chip sections use caps headers, and two card rows under one caps header mixed two header styles on a page. It converts with the chip headers or not at all. The meal-times sheet keeps (in-sheet picker) |
| Profile/ProfileView.swift | convert | Settings groups below My statistics (the stat cards stay) |
| Profile/SettingsViews.swift | mixed | Notifications, Appearance, Help and Privacy's toggles and export convert; Apple Health keeps (Status and Last sync are status rows, Read from Health is a non-tappable list) and Privacy's "what is stored where" facts keep (explanatory table) |
| Profile/ShoppingLocationView.swift | convert | Country selection and value row |
| Profile/SourcesView.swift | keep | Citations with long explanations (reference table) |
| Profile/SupplementsView.swift | convert | Each supplement a card with its circle and switch (2026-12-24, Mark) |
| Profile/WeightDetailView.swift | keep | Weighings are data |
| Recipes/AIChefContent.swift | keep | Recipe results list |
| Recipes/AddIngredientSheet.swift | convert | Results are cards; Show more links sit between them without a card (2026-12-24, Mark) |
| Recipes/CreateWithAI.swift | mixed | Servings and option value rows convert; ingredients keep |
| Recipes/MyRecipesContent.swift | keep | Recipe content list |
| Recipes/RecipeEditorView.swift | mixed | Servings and Time value rows convert; ingredients keep |
| Recipes/RecipesContent.swift | mixed | Collection links ("N for you") convert; recipe lists keep |
| Shared/AIConsentSheet.swift | keep | What is sent, an explanatory list in a sheet |
| Sober/SoberView.swift | mixed | "Log a craving" row converts; since-start and sleep stats keep |
| Today/EnergyDetailView.swift | keep | Today is locked |
| Today/FuelInfoSheet.swift | keep | Today is locked |
| Today/FuelView.swift | keep | Today is locked |
| Today/TodaySections.swift | mixed | Energy, Protein, Fibre and Hydration rows, the Meals list and the Water block are cards (exception); the rest of Today keeps |

## Counts

The table and counts are the first inventory; the final decisions are in **Rollout** below.

Features (61 files): **convert 10** (2 of them ask first), **mixed 12**, **keep 39**. Design system: 6 files (2 components, 2 that follow their container, 1 keep, the gallery).

Convert: CoachView, HealthComponents, InsightsView, NutritionView, OnboardingSteps (ask first), AccountView, PersonalProfileView, ProfileView, ShoppingLocationView, SupplementsView (ask first).

Mixed (convert only the named groups): ActivityView, CycleView, HealthViews, AlcoholView, FoodSearchSheet, RecipeView, ProfileEditViews, SettingsViews, CreateWithAI, RecipeEditorView, RecipesContent, SoberView.

This round converts SettingsViews, ProfileView, PersonalProfileView and ProfileEditViews only.

## Rollout (design-overhaul, 2026-12-23)

**Rule:** a page converts its rows and all its headers together. Navigation, value and toggle rows become card rows; every section header on the page takes the sentence-case header. Data tables, timelines, charts, logged items and status rows stay hairline under the new headers. (CLAUDE.md design rule 3 still says "converting a page's rows and headers together or not at all"; Mark updates CLAUDE.md.)

Headers:
- Over card rows: `VESSSectionHeader` inside `.vessRowStyle(.cards)`, inset 10 pt past the card's edge.
- Over hairline tables, chips and tiles: `.vessSentenceCaseHeaders()` on the page's scroll content (or `ProfilePage(sentenceCaseHeaders:)` / `HealthPage(sentenceCaseHeaders:)`), flush with the margin. Off by default, so Today and untouched pages render as before. Custom headers (`DiaryHeader`, `ActivitySectionHeader`) read the same environment value.
- Sub-labels inside a section or a card (Cycle's Flow and Symptoms, kickers, card captions) stay small caps.

Final convert list (card rows):
- SettingsViews: Notifications, Privacy (AI toggles, Sober toggles, Export), Appearance, Help
- ProfileView: the settings groups below My statistics
- PersonalProfileView (Profile)
- ProfileEditViews: Goals, Body, Nutrition preferences (Recipes rows; chip-section headers in sentence case)
- AccountView
- ShoppingLocationView (Where you shop)
- RecipesContent: Collections (the whole page)
- NutritionView (diary): Nutrients link; meal and drink headers in sentence case, logged items and drinks as cards
- RecipeView: Nutrition facts link; Ingredients and Method headers, lists hairline
- AlcoholView: alcohol-free streak link; log and 30-day figures hairline
- ActivityView: Strength statistics; metrics, workouts and the training week hairline
- HealthViews hub: From Apple Health rows; tiles unchanged
- HealthViews Sleep: Sleep target and Check access; stages and week bars unchanged
- CycleView: Note; the calendar and cycles list unchanged
- SoberView (tracker): Log a craving; figures hairline
- InsightsView: Explore
- RecipeEditorView: Servings and Time; ingredient and step lists unchanged

Kept hairline:
- Apple Health (SettingsViews): Status and Last sync are status rows, Read from Health is a list you can't tap.
- Privacy's "what is stored where" facts: an explanatory table.
- Heart and Stress (HealthViews): untouched pages; their Check access row stays hairline without an icon.
- OnboardingSteps, AllSetView: onboarding is its own next phase.
- SupplementsView: was kept as a checklist; converted 2026-12-24 (Mark).

Icons added in this round: Nutrients and Nutrition facts `list.bullet.clipboard`, From Apple Health `bed.double` / `heart` / `face.smiling` / `brain.head.profile`, Sleep target `bed.double`, Check access `exclamationmark.circle` (card rows only), Cycle Note `doc.text`, Recipe editor Servings `person.2` and Time `clock`, Usual meal times `clock`. Existing icons kept: streak `calendar.badge.checkmark`, Strength statistics `chart.line.uptrend.xyaxis`, craving `bolt`, Explore `circle.dashed` / `wineglass`.

Rules learned on the way:
- Sheets never inherit the card style: the sheets card pages open reset to hairline at their root, and call sites inside card regions reset too.
- A view-based `NavigationLink` destination inside a card group gets `.vessRowStyle(.hairline)` (and `.vessSentenceCaseHeaders(false)`), so the pushed page keeps its own lists.
- `.vessSentenceCaseHeaders()` goes inside the scroll view, below the page's `.sheet` modifiers, so sheets don't inherit it.

### Sheets

A card row on a sheet's `card` surface fills with `VESSColor.fill` and drops the elevation (`.vessRowStyle(.cards, onCardSurface: true)`); a sheet on the page background takes plain `.cards`.

Converted (settings and navigation rows):
- CoachView: the Coach settings sheet (What Coach sees, Share cycle), on the card surface.
- FoodSearchSheet: "Other ways to add". The Add sheet uses the page background, so plain cards.
- CreateWithAI: Servings, Only what I have, Diet and avoid, on the card surface.
- SoberView: the new tracker sheet's rows, on the card surface; the notifications note moved below the cards.

Every section header on these sheets is sentence case: the Add sheet's Food tab (Other ways to add, Recent / Favourites / My foods, On this iPhone, Generic foods, Open Food Facts), Create with AI (Must use, Meal, Goal) and the new tracker sheet (What do you want to track?). Diet and avoid's value truncates to one line (`valueTruncates`), the title keeps priority, VoiceOver reads the full value.

Kept hairline (facts, single values or forms):
- AIConsentSheet: the facts list is an explanation, not settings.
- VESSDateSheet, NumberEditSheet, MealTimesSheet: one value or a short form to edit.
- VESSConfirmSheet, HealthInfoSheet: text, not rows.
- CountryPickerSheet: a long picker list.
- SupplementEditSheet: a form mixing fields, chips and caps headers. (AddHabitSheet converted 2026-12-24: card suggestions, sentence-case headers.)

### Icons

Every navigation and value card row has a leading SF Symbol, outlined as on hairline rows (secondary grey; the automatic `.fill` was dropped 2026-12-24, Mark) and hidden at accessibility sizes. Toggles and selection options (System / Light / Dark, goal direction, country picker) have none.

| Screen | Row | Symbol |
|---|---|---|
| Profile | Name | `person` |
| Profile, Body | Sex | `person.crop.square` |
| Profile, Body | Year of birth | `birthday.cake` |
| Profile, Body | Height | `ruler` (no fill) |
| Profile, Body | Activity level | `bolt.heart` |
| Profile | Strength units | `scalemass` |
| Profile | Sign out | `rectangle.portrait.and.arrow.right` |
| Profile | Delete account and data, Delete all data | `trash` |
| Profile | Sign in | `person.crop.circle` |
| Profile, Account | Signed-in identity | `apple.logo` / `envelope` (existing) |
| Appearance | Week starts on | `calendar.circle` |
| Appearance | Language | `globe.europe.africa` |
| Appearance | Data sources | `book.closed` |
| Notifications | Supplement reminders | `pills` |
| Notifications | Quiet hours From / To | `moon` / `sunrise` |
| Privacy | Export my data | `square.and.arrow.up` |
| Help | Getting started, How estimates work, Plan grocery and pantry, Apple Health | `flag`, `plusminus.circle`, `cart`, `heart` |
| Goals | Calories, Protein, Carbs, Fat, Fibre, Water, Steps | `flame`, `fish`, `carrot`, `circle.hexagongrid`, `leaf`, `drop`, `figure.walk` (no fill; as on You) |
| Body | Weight | `scalemass` |
| Body | Waist | `lines.measurement.horizontal` (no fill) |
| Body | Body fat | `chart.pie` |
| Where you shop | Country | `mappin.circle` |
| Collections | each collection | `square.stack` |
| Coach settings | What Coach sees | `eye` |
| Create with AI | Servings, Diet and avoid | `person.2`, `fork.knife.circle` |
| New Sober tracker | Sober since, Goal, What it costs you, How much before, Why it matters, Time | `calendar.circle`, `flag`, `banknote`, `chart.bar`, `heart.text.square`, `clock` |

Phase B (2026-12-23) reconverted the pages first reverted by the old "or not at all" rule; see the list above.


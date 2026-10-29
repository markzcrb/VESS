# UX/UI consistency and motion sweep (bugfix item 14)

Done on 29 Oct 2026 on the `redesign` branch. It had two passes:

1. **Code pass** over all 93 files in `VESS/Features`. It checked transitions, inline show/hide, list insert/delete, numeric text, haptics and header components.
2. **Visual pass** on the iPhone 17 Pro simulator ("Sweep A") with demo data (`-seedSampleData -demoClock`). It covered Dark at the default size, AX5 and Light, across Today, Nutrition, Plan, You, the Add sheet and Coach. Screenshots of every issue are in `Redesign/Captures/bugfix/sweep/`.

**Margins:** the brief says 16 pt side margins, but `CLAUDE.md` and the reference screens use 20 pt, and so does the whole app. I checked against 20 pt and changed nothing (see Open decisions).

## Fixed

| Screen | Issue | Fix | Commit |
|---|---|---|---|
| All number steppers and live totals (17 places) | `.contentTransition(.numericText())` only plays inside an animated change. Most steppers set the value directly, so the digits jumped. | New `vessNumericText(value:)` pairs the numeric transition with a Reduce Motion-aware animation on the value. | `27eb5ac` |
| Move meal day strip | No selection haptic. Item 7 had added it to the Diary only. | The haptic now lives in `VESSDayStrip`, so every strip plays it once per day picked. | `27eb5ac` |
| Every "Something went wrong" alert | No haptic. | `vessErrorAlert` plays the warning haptic. MOTION.md is updated. | `27eb5ac` |
| Today · Intake total | Number jumped | `vessNumericText` | `ed60cf8` |
| Nutrition · food detail, Add a drink, Edit drink, Custom drink | Calories, amount, estimate and caffeine jumped | `vessNumericText` | `c69f9bb` |
| Plan · Grocery item, Pantry item, Recipe servings | Amounts jumped. The servings stepper had no numeric transition at all. | `vessNumericText` | `197e9d2` |
| Plan · Discover | "Show why" text appeared instantly | Expands with `VESSMotion.selection` | `197e9d2` |
| Plan · Recipe editor | Added and removed ingredients and steps popped in and out | `vessListChanges` on the count | `197e9d2` |
| You · Supplements, Notifications | The "notifications are off" note appeared instantly | Fades in with `VESSMotion.selection` | `504c582` |
| You · number editor, Add a habit counts | Numbers jumped | `vessNumericText` | `504c582` |
| Add · Weight, Menu totals, Workout minutes and estimate | Numbers jumped | `vessNumericText` | `aed46a6` |
| Nutrition · Edit entry sheet | Only the 20 pt text of "Delete entry" was tappable; its 44 pt frame sat outside the button. | The frame and content shape are on the label. | not committed yet |
| Nutrition · Edit entry sheet | "Calories" used a sentence-case label under the caps "AMOUNT" label. | Caps section label, the same as the field labels | not committed yet |
| You · Settings › About | The Data sources line was cut off with "…" | Wraps up to 3 lines | not committed yet |
| Add sheet at AX3+ | The type chips ran 20 pt past both screen edges. The bleeding row sat in a full-width container. | Text row gets the screen inset back | not committed yet |
| Copy (Coach chart, Diary, food search, demo data) | "Favorites", "Fiber" and "Omega 3" against the app's British "Favourites", "Fibre", "Colour" and the "Omega-3" preset. | British spelling and "Omega-3" | not committed yet |

## Checked, no change needed

- **Pushes, pops, sheets and covers:** all use the system transition. The only inline show/hide flags without animation were the three listed above. The others already use `withAnimation(VESSMotion.selection)` or `VESSToggle`, which animates its own change.
- **Lists:** Grocery, Habits, Diary, Drinks and Menu use `vessListChanges`. Pantry and Supplements only change on a pushed screen or in a sheet.
- **Headers:**
  - Every sheet ✕ and ‹ is `VESSIconButton` or `VESSSheetHeader`. The only exception is onboarding's own back button, which is 44 pt.
  - The visual pass flagged trailing toolbar buttons (Energy, Coach, Habits) as 36 pt tall. That was the glyph's frame; the screenshots show the same 44 pt glass circle as the back button.
- **Scroll edge:** the visual pass flagged Pantry and Energy content "under the header". The screenshots show the iOS 26 soft scroll edge fading it out, which is the item 9 behaviour.
- **Pinned buttons (Quick add, Workout, food detail at AX5):** the content seen under the button was mid-scroll, passing under the 16 pt fade. In Quick add at full scroll, the last row ends 40 pt above the button. Workout and food detail at AX5 were captured only at the top.
- **Loading:** no lone spinner or empty frame was seen anywhere.
- **Margins:** content starts at x = 20 pt on every screen visited.
- **Number format:** consistent in the app. Thousands use a space ("1 843") and decimals a comma ("1,6 L"), following the simulator's locale.
- **Light mode and AX5:** Today, You, Plan › Recipes, the Add sheet and food detail look correct, apart from the items in these lists.

## Decisions (Mark, 29 Oct) and what was done

Screenshots of the original issues are in `Redesign/Captures/bugfix/sweep/`.

| # | Decision | Done | Commit |
|---|---|---|---|
| 1 | Side margins stay 20 pt (design wins) | No change | — |
| 2 | Diary drinks: value column always volume; caffeine in the subtitle | Subtitle reads "18:40 · 36 mg caffeine". Alcohol kcal and grams moved there too. | `45fbe58` |
| 3 | Chart axes and row times follow the device's hour cycle, one shared formatter | `VESSFormat.time` everywhere and `VESSFormat.axisHour` on the six day charts; `FormattingTests/hourCycle` | `dc16d80` |
| 4 | You root gets the centred YOU title | Done. It also fixed the scroll jump (see below). | `b56db2b` |
| 5 | Recipe title fades into the header once the photo scrolls away | `RecipeBarTitle` on recipe detail and the AI draft | `4818546` |
| 6 | Screen renamed APPEARANCE to match the row | Done | `b56db2b` |
| 7 | Recipes tabs at AX5: one sideways-scrolling row, selected tab in view | `VESSTextTabs` falls back to a `VESSBleedingRow` | `4818546` |
| 8 | Wording | "Add drink" everywhere; every meal button reads Add breakfast / Add lunch / Add dinner / Add a snack; Diary › switches to the Nutrition tab on today (`testDiaryOpensNutritionOnToday`) | `45fbe58`, `664eb07`, `4c8f360` |
| 9 | One meal-choice pattern in Add | `AddMealSelector` ("To dinner ⌄" at the top) in Food and Quick add; the bottom row is gone | `45fbe58` |
| 10 | Today accessibility | The strip's Fuel ring is hidden from VoiceOver; the Intake chart reads "1 843 kcal today, most at lunch" with an audio graph. No ungrouped calorie format was left in the code: every figure goes through `VESSFormat.calories`. | `4c8f360` |
| 11 | Errors use the system error haptic; warning stays for deletes | `VESSHaptic.error` in `vessErrorAlert`; MOTION.md updated | `d231263` |

The Plan rename "Add to Thu dinner" was kept: it plans a recipe into a slot, it doesn't log a meal.

## You root scroll jump: reproduced and fixed

`NavigationStabilityUITests/testYouScrollPositionSurvivesBack` (You › Notifications › back, ×10, then tap Supplements):

- **Old root:** failed. After the first back the list moved from y = 495.3 to 503.0.
- **With the YOU title:** passes.

**Cause:** the root hid its navigation bar while every pushed screen showed one, so each pop changed the top inset.

## Tests

- **Simulator (Sweep A):** VESSTests ran 450 of 451. `PlusStoreKitTests/expiry()` failed twice in a row: after `expireSubscription` the entitlement never turned off.
- **Mark's iPhone 17 Pro:** all 5 `PlusStoreKitTests` pass, `expiry()` included.

This is a simulator-only StoreKit issue: the simulator's StoreKit test session doesn't report the expiry in time. The app's code is not at fault.

## Not reproduced or not reached
- **Live camera:** in the demo the user isn't signed in, so Photo shows "Photo estimates need an account". The camera modes were covered on the phone in items 3 and 10.
- **Onboarding, B01–B04 and the paywall:** not visited in this visual pass. They were covered by the phone UI test run (472 of 482) and the item 2 captures.

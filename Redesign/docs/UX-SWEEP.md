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

## Open decisions for Mark

These need a design or product call. Screenshots are in `Redesign/Captures/bugfix/sweep/`.

1. **Side margins:** the brief says 16 pt; the design and the app use 20 pt. I kept 20.
2. **Drinks in the Diary** (`nutrition-diary-drinks-mixed-units-and-caffeine-value.png`): the value column mixes volume ("330 ml") and caffeine ("36 mg" for green tea). Should every row show volume, with caffeine in the subtitle?
3. **Chart axes** (`today-root-chart-24h-vs-ampm-times.png`): Intake and Through the day use 24-hour axis labels ("00 06 12 18 24"), while every time in the rows reads "7:45 AM". Should the axes follow the locale's hour format?
4. **You root** (`you-root-no-centred-title.png`): it has no centred "YOU" title, unlike Nutrition and Plan. Add one, or keep it like Today's greeting?
5. **Recipe detail** (`plan-recipe-detail-no-title-after-scroll.png`): after the photo scrolls away the header shows only ‹. Should the centred caps title fade in?
6. **Appearance row** (`you-settings-data-sources-truncated-and-title-mismatch.png`): the row says "Appearance" but opens a screen titled "SETTINGS". Rename the row or the screen?
7. **Recipes at AX5** (`ax5-plan-recipes-tabs-wrap-search-field-tight.png`): the three text tabs wrap so that "My recipes" sits alone on one row. Make them a scrolling row, or stack them?
8. **Wording:**
   - "Add drink ›" on Today vs "Add a drink" in the Diary.
   - "Add to lunch" vs "Add dinner".
   - "Diary ›" opens a DIARY screen that is the Nutrition tab's content.
9. **Meal choice in Add:** Food shows "To dinner ⌄" at the top; Quick add shows an "Adding to Dinner ›" row at the bottom. Pick one pattern.
10. **From the earlier Today pass:**
    - The Fuel ring appears twice (small and hero), so VoiceOver reads it twice.
    - The Intake chart has no accessibility element of its own.
    - "1843" without a separator in one place vs "1 843" in another.
11. **Warning haptic:** MOTION.md reserved it for deletes. The brief asks for it on errors, so errors now play it too. Say if you'd rather errors played the system's error feedback.

## Not reproduced or not reached

- **You root scroll jump:** seen once. After going back from Notifications, the rows sat about 49 pt lower and a tap opened the wrong row. A second back didn't repeat it, and the session closed before a clean repeat.
- **Live camera:** in the demo the user isn't signed in, so Photo shows "Photo estimates need an account". The camera modes were covered on the phone in items 3 and 10.
- **Onboarding, B01–B04 and the paywall:** not visited in this visual pass. They were covered by the phone UI test run (472 of 482) and the item 2 captures.

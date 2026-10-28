# UMEVA bug-fix round (from Mark's phone recordings, 28 Oct)

Branch `redesign`. Make one commit per item, keep the tests green, and verify every fix on Mark's iPhone 17 Pro with a Release build. Don't change the server files (the backend side owns them). The references are Mark's recordings and photos. Times are local, and "f" means a frame in a recording.

## 1. AI Chef: "Something went wrong. Try again." (IMG_5268)
The server log shows `400` from `chef` at the time of the screenshot. The pantry was empty (fresh install) and nothing was picked under Must use, so the server answered `bad_pantry`.
- **Already fixed on the server** (chef v7): an empty pantry is allowed, and the AI writes a recipe from common ingredients. `bad_pantry` now only comes when **Only what I have** is on and there's nothing in the pantry or under Must use.
- **App:**
  - When Only what I have is on and the pantry and Must use are empty, disable Create recipe and show the hint "Add a few things to your pantry, or turn off Only what I have."
  - Map every known server code to its own message, so the generic text never appears for a known case: `bad_pantry`, `daily_limit`, `service_busy`, `model_unavailable`, `not_authenticated` and offline.
  - Add a unit test for the mapping.
- **"Diet and avoid" row.** It reads "Diet and avoid / everything … Always", which makes no sense. Show the real state: the title "Diet and avoid" and the value "Omnivore · nothing avoided" (or "Vegetarian · 2 avoided"), with a chevron.

## 2. Sheet headers: the close button is misaligned and content runs under it (IMG_5273, IMG_5268, Drinks recording)
In Create with AI, the ✕ sits low and overlaps the header's bottom edge, and "MUST USE" shows through behind the header. In Drinks, "Energy drink" scrolls under the "DRINKS" title with no background.
- Build one `SheetHeader` component:
  - 44 pt ✕ (or back chevron) on the leading side, the title centred, an optional trailing action;
  - everything vertically centred on one 52 pt row under the grabber;
  - a 16 pt side inset;
  - no background at rest; once the content scrolls under it, a system material background with a hairline (scroll edge effect).
- Use it in every sheet: Add, Drinks, Create with AI, Paywall (✕ + Restore), Free and UMEVA+, menu dish, pickers.
- Check that the ✕ and the title sit on the same centre line in screenshots at the default size and at AX5.

## 3. Paywall and "Free and UMEVA+" (recording 10:12)
- **Labels.** "ANNUAL" and "MONTHLY" are cut to "AN…" and "MON…" because the badge takes their width. The label never truncates: the badge goes on its own line above the price, or on the label's line only when both fit (`ViewThatFits`).
- **Period lines.** The annual card's period line wraps into 2–3 lines ("a year · 4,17 € / a month") while the monthly one is a single line, so the cards look different.
  - Use the same two-line structure in both: line 1 is the period ("per year" / "per month"), and line 2 is the secondary price ("4,17 € a month" / empty but reserved).
  - The prices sit on the same baseline.
- **Header.** The headline scrolls under ✕ and Restore with no background (f2). Use the item 2 header.
- **Tester account.**
  - It shows "You have UMEVA+" with the button disabled, although Mark has no subscription (he's `tester`).
  - For testers, show "Test account · 50 / 30 / 30 a day" and keep the purchase button enabled, so purchases can be tested.
  - Only `plan == plus` shows "You have UMEVA+".
- **Free and UMEVA+ table.** The rows use two layouts. Some put the values in columns ("3 a day | 15 a day"); others put them in a subtitle ("Free 1 a day · UMEVA+ 10 a day").
  - Make it a real 3-column grid: feature, Free, UMEVA+. Every row has the same layout, and the column headers are aligned over the values.
  - Values are short ("1 a day", "10 a day", "✓", "—").
  - The always-free row ("Logging, recipes, pantry, grocery, Apple Health") uses ✓ in both columns.

## 4. `entitlement` is called far too often
The server log shows 7 calls in 15 s at 23:01, and about 40 in an hour. Call it only:
- on launch, once;
- after a purchase;
- on `Transaction.updates`;
- after Restore;
- on returning to the foreground, only if the last answer is older than 15 minutes.

Merge concurrent calls into one in-flight request. Don't call it when a screen opens: screens read the cached answer, and Photo reads the remaining count that `food-photo` and `menu` already return. Add a unit test for the throttle.

## 5. Tab bar arrives late on every push and pop, swipe back included (recording 9:54)
Pushing Coach hides the tab bar. On the way back, Today appears without it, the "Log your first meal…" card sits in its place, and the bar pops in about 0.4 s later (f6–f9). A swipe back makes it worse: the bar arrives only after the swipe ends, and a half-finished swipe leaves a stray back button over Today.
- Find every place where tab-bar visibility is toggled in `onAppear`/`onDisappear` or by state. Replace them with `.toolbar(.hidden, for: .tabBar)` on the pushed view itself, so the system animates the bar with the push and pop, including an interactive swipe that's cancelled halfway.
- Apply this to every pushed screen: Coach, Diary, Steps, Activity, Statistics, History, Workout history, recipe details and the other pushed screens.
- Test each screen with push, pop, full swipe back and cancelled swipe back, 5 times each. The bar must never be missing or late on the root screen.
- **Empty Coach.** The greeting sits at the very bottom with 70% of the screen empty above it. Centre a calm empty state in that space: the monogram, "Ask about your food, sleep, steps or recovery." and the suggestion chips under it. Once a conversation exists, the layout stays as it is now.
## 6. Today rings: show real values, not percentages (recording 10:57, f6)
The rings show "10 Fuel, 8 Energy, 8 Protein, 16 Water, 4 Steps". These are percentages with no unit, while BMI shows "16,3", so they're unreadable. **Don't use percentages** (Mark's decision).
- Inside each ring, show the **actual value**, with the unit as a small second line or suffix:
  - Energy "180" kcal, Protein "4" g, Water "0,25" L, Steps "310", Sleep "7:20" h, HRV "48" ms, BMI "16,3", and so on.
  - Large numbers stay compact ("2 250", "8 k" only if it doesn't fit).
- The ring's stroke still shows progress toward the target. Fuel stays its 0–100 score.
- VoiceOver reads "Energy, 180 of 2 250 kilocalories".
- The ring editor's preview uses the same rule.
- Check that values with 4–5 characters fit in the ring at the default size and at AX5 (Large Content Viewer).
## 7. Nutrition day strip: haptic on selection
Mark only wants a haptic here. Play `.sensoryFeedback(.selection, trigger: selectedDay)` when the selected day changes. Play it once per change and not on the first appearance. Don't change anything else about the strip.
## 8. Steps › Statistics and Workout history jump back instead of opening (recording 10:57, f3–f6)
In Steps or Activity, tapping "Statistics" starts the push, then the stack snaps back to the beginning (f5 → f6 shows Today again) instead of staying on Statistics. "History" (workouts) does the same.
- Find the cause. The likely ones are:
  - a `NavigationPath` or stack reset when state changes;
  - a duplicate or conflicting `navigationDestination` for the same type;
  - a `NavigationLink` inside a view whose `id` changes when data refreshes (Health sync, "Last synced 10:57 PM");
  - a push on top of a sheet or a tab switch.
- Fix it at the cause, not with delays.
- Add a UI test for each path:
  - Today › Steps › Statistics;
  - Activity › Statistics;
  - Activity › Workouts › History;
  - Steps › See step history.

  Each test checks that the target screen is still shown 2 s after opening, while a Health refresh happens.
- The Day chart also rescales after it appears (f1–f2). Draw it once, at its final scale.
## 9. Content runs under the status bar (Today, f7 of recording 10:57; Drinks)
When scrolling Today and the Add or Drinks lists, the text slides under the status bar and the header with no background, so it overlaps the clock. Use the scroll edge effect or material under the status bar on every scrolling root screen and sheet (with item 2).

## 10. Camera: the hint pill collides with the flash button (screenshot 11:05)
"Fit the whole menu page in the frame" runs into the flash button.
- The flash button gets its own 44 pt corner (top-right inside the frame, 12 pt inset).
- The hint is centred, with a maximum width of the frame width − 2 × (44 + 12) pt. It wraps to 2 lines rather than overlapping, and is never under the button.
- Same for the Meal and Barcode hints. Check AX5.

## 11. Drinks list: icons repeat (recording 11:04)
Soft drink, Smoothie, Sports drink and Kombucha share one icon, and every alcohol row has the same glass. Give each drink its own SF Symbol or custom icon (use the existing icon set in Figma and `Redesign/docs/ICONS.md`). Add missing ones as template SVGs in the same 1.5 pt stroke style. If no icon fits, use a neutral drop, never a duplicate of a neighbour.

## 12. History says "Rest day" on days with thousands of steps (recording 10:57, f11)
"Rest day · Steps only" next to "3 222 steps" reads as a contradiction. Days without a workout should say "No workout", with the steps line kept. Keep "Rest day" only if the user marked it as one (if that exists), otherwise drop it.


## 13. Today › Diary opens with no transition
Tapping "Diary" in the Meals section of Today switches screens instantly, with no animation. Make it a normal push, using the same transition as every other "Name ›" link, with the tab bar handled as in item 5. Check the other "›" links on Today (Energy, Add drink, Break down my day, Statistics) for the same problem.

## 14. Full UX/UI consistency and motion sweep
Mark found several "no animation" and "not smooth" spots by hand. Go through the whole app systematically, so he doesn't have to.
- **Screens.** Visit every screen from every entry point: the 4 tabs, every push, sheet and full-screen cover, onboarding, B01–B04, the paywall, the camera modes, every picker and editor, empty states and error states.
- **For each screen, check:**
  1. Pushes, pops, sheets and covers use the system transition. Nothing appears instantly unless it's a tab switch.
  2. Content and state changes animate: list insert and delete, segmented tabs (Day/Week/Month), chips, toggles, counters with `.contentTransition(.numericText())`, rings and bars filling, expand and collapse.
  3. Haptics are consistent: selection for pickers, chips and day strips; success for a logged item; warning for errors; nothing on scroll.
  4. Headers, back and close buttons and the title are all the same component and size (item 2). The ✕ and ‹ are always 44 pt and in the same place.
  5. Spacing is on the 8 pt grid with 16 pt side margins. Cards use the same corner radius, row heights match, and section labels use the same style.
  6. Text is never cut or truncated where it doesn't need to be, and there's no layout jump when content loads (placeholders keep the final size).
  7. Scroll edge: content never runs under the status bar or a header without material (item 9).
  8. Loading never shows an empty frame or a lone spinner in a large empty area. Use skeletons or the final layout.
  9. Reduce Motion, Dynamic Type AX5, VoiceOver order and labels, and light and dark modes.
- Fix everything that's safe to fix. Make one commit per area (Today, Nutrition, Plan, You, Add, Coach, Camera, Onboarding and Paywall).
- Write a table in `Redesign/docs/UX-SWEEP.md`: screen, issue, fix, commit. Put anything you didn't change (it needs a design decision) in a separate list with a screenshot, for Mark.
## Report
- commits;
- before/after screenshots or short clips for items 2, 3, 5, 6, 8, 9, 10 and 13 (default size and AX5 where relevant);
- the UI test results for the navigation paths in item 8;
- `Redesign/docs/UX-SWEEP.md`: what was fixed, and the list of open decisions;
- the entitlement call count over 10 minutes of normal use (target: no more than 3);
- the AI Chef test with an empty pantry, with and without Only what I have;
- the tab-bar test results per screen (push, pop, full swipe and cancelled swipe, ×5);
- anything not reproduced or blocked.

# Motion and haptics

Motion should feel calm and confident. When **Reduce Motion** is on, every animation below becomes an instant state change, or a crossfade of 0.2 s or less.

| Where | What | Spec |
|---|---|---|
| ScoreRing, MetricStripItem | Arc sweeps from 0 to its value on first appear | `easeOut(0.8)`, starts at 12 o'clock |
| Hero numbers | Count up with the ring | `.contentTransition(.numericText())` + the same 0.8 s animation |
| MetricRow / StatusRow lists | Rows fade and rise 6 pt, staggered | 40 ms per row, `easeOut(0.35)` |
| InsightCard | Border brightens once, about 0.9 s after appear | `easeInOut(0.6)`, then stays |
| Charts | Line draws left to right; bars grow from the baseline | `easeOut(0.6)`, bars staggered 20 ms |
| Logging (add food, add drink, add workout, Cook & log) | Success haptic, toast slides up with **Undo** for 4 s (`VESSMotion.undoDuration`; deletes too) | `vessHaptic(.success)` (see Haptics); toast uses a spring (0.38, 0.86) |
| Sheets | Native detents, dimmed background | `.presentationDetents`, `.presentationCornerRadius(32)` |
| Segmented control / tab selection | Selected pill slides | `matchedGeometryEffect`, `snappy(0.25)` |
| Photo recognizing (I03) | Frame outline pulses slowly while estimating | opacity 0.4 → 1, 1.2 s, repeating; no spinner |
| Barcode detected (F02) | Frame snaps to the code; success haptic | `vessHaptic(.success)` |
| Skeleton (S2, D06) | Shimmer sweep across skeleton blocks | 1.4 s linear, repeating; static under Reduce Motion |

## Add sheet (21, 22)

| What | Spec | Reduce Motion |
|---|---|---|
| Carousel tiles | Every tile is 72 pt; the scale goes from 1 at the centre to 0.78 one slot (74 pt) away and beyond, and opacity from 1 to 0.85, continuously with the drag (`visualEffect` on the distance from the scroll view's centre) | No scaling animation: the centred tile is 1, the others 0.78, swapped instantly |
| Snapping | Whole 74 pt slots (a custom `ScrollTargetBehavior`), with (width − slot) / 2 margins on both sides so the first and last tiles can centre. Momentum is kept: a flick can cross several tiles, and the selection is wherever it settles. The landing tile is selected when the drag ends (set synchronously; a main-actor `Task` waited for the deceleration and came 0.8–1.7 s late) | Same: selection on drag end |
| Tap a tile | Scrolls it to the centre with `spring(response: 0.35, dampingFraction: 0.85)` (a one-shot `ScrollViewReader.scrollTo`; a bound `scrollPosition` re-applies itself and pulls against the finger) and selects it at once | Jumps there; selects at once |
| Type name under the carousel | The old name fades out (`easeIn(0.1)`), then the new one fades in with its colour (`easeOut(0.12)`, delayed 0.1 s): never two names at once | Same |
| Content swap | Paged: the old content moves out by the full width towards the swipe (or the tapped tile's side), the new content comes in from the other side, both opaque, side by side, clipped to the sheet. `spring(response: 0.32, dampingFraction: 0.9)`, about 0.3 s. Non-adjacent taps slide the same way | The old content fades out (0.075 s), then the new one fades in (0.075 s); no slide, no overlap |
| Haptic | Selection, once per settled change (not per tile passed) | Same |

Tokens: `VESSMotion.addTileScroll`, `addSwap`, `addSwapReduced`, `addFadeOut`, `addFadeIn`, `addLabelOut`, `addLabelIn`.

## Swipe actions (`VESSSwipeActions`)

Rows in hairline lists swipe left to show round buttons with a short label under each (iOS 26 Notes). The same on iOS 18, 26 and 27: no `.swipeActions`.

| What | Spec | Reduce Motion |
|---|---|---|
| Drag | The row follows the finger and its corners round to 12 pt over the first 24 pt. Each button scales 0.6 → 1 and fades in over one slot of travel, the trailing one first and each next half a slot later | The buttons only fade; no scaling |
| Release | Opens or closes by where the flick would end, `spring(response: 0.34, dampingFraction: 0.86)` (`VESSMotion.swipeSettle`) | Settles at once |
| Full swipe (Delete, Remove) | Past 55 % of the row (at least 56 pt past the buttons) the button stretches across the row, its symbol bounces and the Threshold haptic plays. Letting go slides the row out (`swipeExit`, 0.18 s), collapses it to no height (`swipeCollapse`, 0.24 s), then deletes; the Undo toast shows for 4 s. No confirmation | No stretch spring or bounce; the row fades out (0.2 s), then goes at once |
| Closing | A scroll, a tap on the row, or (in `vessSwipeActionsGroup()`) a tap anywhere else; one open row per screen | Same |

Tokens: `VESSSwipeLayout`, `VESSMotion.swipeSettle`, `swipeExit`, `swipeCollapse`, `undoDuration`; colours `criticalFill`, `actionFill`, `onActionFill`.

## Haptics

All haptics go through `VESSHaptic` (`VESS/Core/DesignSystem/Tokens/VESSHaptics.swift`). There are seven kinds and no others:

- **Add:** a soft impact.
- **Threshold:** a light impact, when a full swipe reaches the point where letting go deletes.
- **Selection:** played by chips, tabs, segments, cards and calendar days.
- **Success:** played when something is saved or added.
- **Warning:** played when something is deleted.
- **Error:** the system error feedback, played when an error alert appears.
- **Record:** a heavy impact, played instead of Success when a strength set is a new best.

A view plays a haptic on a state change with `vessHaptic(_:trigger:)`. An action whose view closes straight away (Save or Delete in a sheet) calls `haptics.play(_:)` on `\.vessHaptics`, and the app root plays it, so it isn't lost when the sheet closes. Haptics follow the system setting; UMEVA has no switch of its own.

| Where | Haptic | Trigger | Code |
|---|---|---|---|
| **+** (Add) in the tab bar | Add (soft impact) | Each tap | `RootTabView` |
| Tab bar | Selection | Tab changes | `RootTabView` |
| Chips, including cycle flow and symptoms | Selection | Chip selected or cleared | `VESSChip` |
| Segmented controls | Selection | Segment changes | `VESSSegmented` |
| Toggles | Selection | On or off | `VESSToggle` |
| Option rows | Selection | Option picked | `VESSOptionRow` |
| Cards: drink tiles and sizes, workout types, search filters | Selection | Card picked | `AddDrinkSheet`, `AddWorkoutView`, `FoodSearchSheet` |
| Drink amount and strength | Selection | Value steps | `AddDrinkSheet`, `EditDrinkSheet` |
| Favourite a food | Selection | Star toggled | `FoodDetailView` |
| Plan week strip and month grid | Selection | Selected day changes (tap, arrows, swipe, Today) | `PlanView` |
| Day strips (Diary, Move meal) | Selection | Selected day changes | `VESSDayStrip` |
| Cycle calendar | Selection | Day opened to edit | `CycleView` |
| Food, drink, workout or Cook & log logged | Success | Each log (with the Undo toast) | `AppRootView` via `FoodLogUndo.loggedCount` |
| Water added on Today | Success | Each add | `TodayView` |
| Habit ticked | Success | Becomes done (unticking is silent) | `VESSHabitRow` |
| Strength set checked (W01) | Success, or Record (heavy impact) when the set is a new best | Set becomes done (un-checking is silent; a set without reps or weight does nothing) | `StrengthSessionView` |
| Strength set row (W01) | — | The done tint fades in and out (0.25 s, `VESSMotion.selection`); with Reduce Motion it changes at once | `StrengthSetRow` |
| Habit saved or suggestion added | Success | Save | `AddHabitSheet` → `haptics.play` |
| Drink edited | Success | Save | `EditDrinkSheet` |
| Shopping stored in the pantry | Success | Done shopping | `GroceryViews` |
| Barcode recognised | Success | Code found | `BarcodeScannerView` |
| Food entry deleted (swipe or edit sheet) | Warning | Delete | `NutritionView`, `EditEntrySheet` |
| Drink deleted (swipe, Nutrition or drinks sheet) | Warning | Delete | `NutritionView`, `AddDrinkSheet` |
| Workout, habit, pantry item or supplement deleted | Warning | Delete | `ActivityDetailViews`, `AddHabitSheet`, `PantryItemView`, `SupplementsView` |
| Cycle data or all data deleted | Warning | Delete confirmed | `ProfileView`, `SettingsViews` |
| Swiped row passes the full-swipe point | Threshold (light impact) | Once per crossing | `VESSSwipeActions` |
| Error alert ("Something went wrong") | Error | Alert appears | `vessErrorAlert` |


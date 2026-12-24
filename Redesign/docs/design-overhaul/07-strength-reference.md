# 07 · Strength against the references

Pass on `design-overhaul` (from 6b82a64). References: `Redesign/References/strength/w01-session.png`, `summary.png`, `share-card.png` (1206 × 2622, 3x, dark, like the simulator captures, so they compare 1:1). `exercise-3d-guide-later.png` is out of scope.

We take structure, hierarchy and spacing from the pictures. Never their branding, colours, copy or third-party share targets.

## Captures

Fixtures (DEBUG, in-memory, `-uiTesting -seedSampleData -demoClock`):

| Screen | Launch argument |
|---|---|
| Session (W01), resting 1:12 | `-strengthDemo` |
| Summary | `-strengthSummaryDemo` ("Upper body", 52 min, 2 016 kg, 7 of 9 sets, bench press a new best) |
| Share | `-strengthShareDemo` |

Before: `Redesign/Captures/strength-reference/before/`. Compare: `compare/{session,summary,share}-before.png`. The reference is on the left; ours follow: Dark, Light, AX5.

## Differences

### Session (W01)

| # | Reference | Ours (before) | Action |
|---|---|---|---|
| S1 | Set table: every cell a large rounded outlined field (set number, weight, reps, check), about 44 pt high. | Open rows have small filled capsules for kg and reps; the set number is a small filled circle; done rows are a tinted band with plain numbers. | **Fix:** open rows get large rounded fields (≥ 44 pt, hairline outline, no fill), the set number in an outlined circle of the same height. Done rows stay as they are (the tint is the "done" state). |
| S2 | Duration and total weight as two tiles. No hero clock. | A 64 pt hero clock, then three tiles: Volume, Sets, Exercises. | **Fix:** two tiles, Duration (the live clock) and Volume, under the day and title line. Sets moves to a caption under Volume ("3 of 5 sets"); the Exercises count goes (the cards already show it). Our label stays "Volume" (our copy). |
| S3 | Finishing is a quiet outline button ("Finish the workout") with an icon. | Finish is the primary filled capsule in the header. | **Fix:** Finish stays in the header (UI tests and the Discard logic rely on it) but becomes a quiet outline capsule. Discard keeps the same quiet style. |
| S4 | A bottom panel holds the tiles, a muscle map and Finish. | A glass dock with the clock and Add exercise, or the rest timer. | Keep our dock: it carries the rest timer and its Live Activity link. |
| S5 | Muscle map (front and back body, six groups). | None. | **Decision for Mark:** needs new artwork and a muscle mapping per exercise. Not built. |
| S6 | Warm-up guidance card with a "read here" link. | None. | **Decision for Mark:** new feature and copy. Not built. |

### Summary

| # | Reference | Ours (before) | Action |
|---|---|---|---|
| M1 | Facts as tiles in one card: Duration, Start, Weight lifted, Sets. | Four equal tiles: Duration, Start, Volume, Sets. | **Fix:** keep tiles for the facts. |
| M2 | Every number the same size; no headline. (Mark asked for one clear headline number.) | Four equal numbers. | **Fix:** Duration becomes the headline number (large, under the title); Volume and Sets stay as two tiles. |
| M3 | Start time is a tile as loud as the others. (Mark: quieter.) | A Start tile, and the time again in the date line. | **Fix:** drop the Start tile; the start time stays only in the quiet date line ("Tuesday, 6 Oct · 5:48 PM"). |
| M4 | "Energy burned" header with "How we count ⓘ" on its right; Active and Basal cards; Workout total. | An "Energy" card: ≈ 340 kcal, "Estimate", an ⓘ button. | **Fix:** a section header "Energy" with a "How we count" link on the right (opens the existing explanation); the card keeps "≈ 340 kcal" and the "Estimate" label. **No active/basal split**: our estimate is one gross figure (MET × body weight × hours, `WorkoutEnergy`), so we don't have two numbers to show. |
| M5 | Save docked at the bottom. | Done docked at the bottom. | Already docked. The label stays **Done**: the session is saved when Finish is tapped, so "Save" would be untrue. |
| M6 | Pencils to edit duration and start. | No editing. | **Decision for Mark:** new feature. Not built. |
| M7 | An icon disc beside the title. | Title and date only. | Not adopted: decoration, no data. |

### Share

| # | Reference | Ours (before) | Action |
|---|---|---|---|
| H1 | The card centred on the screen. | The card at the top, options and buttons below it, all in one scroll. | **Fix:** the card centred in the space between the header and the docked actions. |
| H2 | Fill / Transparent as a segmented control above the card. | "With background" / "Transparent" chips below the card. | **Fix:** both already exist; they become a segmented control (`VESSSegmented`) above the card, with our labels. |
| H3 | A row of round share targets (Instagram, Threads, X, Save, Share). | Share (system sheet) and Save image buttons. | **Fix:** Share and Save image docked at the bottom. **No third-party logos or SDKs**: the system share sheet covers those apps. |
| H4 | Two card designs (page dots). | One card. | **Decision for Mark:** a second card design is new artwork. Not built. |
| H5 | The card lists each exercise ("3 × Incline Dumbbell Press") with a best-set column. | Minutes, then Volume, Sets and Exercises, and a new best. | **Decision for Mark:** an exercise-list card is new artwork. Not built. |
| H6 | "Great job!" and a share prompt. | The sheet header "Share workout". | Not adopted: their copy. |

## Decisions for Mark

1. Muscle map on W01 (S5): needs artwork and per-exercise muscle data.
2. Warm-up guidance (S6).
3. Editing duration and start time on the summary (M6).
4. Active / basal energy split (M4): it needs a second calculation (for example net MET, MET − 1), which changes the energy rule. We show one estimate until then.
5. A second share card design, or an exercise list on the card (H4, H5).

## After (to b8903d0)

After: `Redesign/Captures/strength-reference/after/`. Compare: `compare/{session,summary,share}-after.png` (reference left, then Dark, Light, AX5).

Done: S1 (44 pt outlined fields, set number and check), S2 (Duration and Volume tiles, "3 of 5 sets" caption), S3 (Finish and Discard as `.vessOutline`), M2/M3 (duration headline, capped at AX2; Start tile removed), M4 ("Energy" header with a "How we count" link; one estimate), H1–H3 (segmented control above a centred card, Share and Save image docked).

Still different, on purpose:
- W01 keeps its dock (clock or rest timer) instead of the reference's bottom panel; when not resting the time shows in the Duration tile and in the dock.
- The summary keeps Done (the session is saved at Finish) and lists exercises as a hairline list.
- The share card is scaled down on screen (to at least 75 %) so it fits between the options and the docked actions; the exported image is unchanged. At AX5 the page scrolls.
- No muscle map, warm-up card, editing pencils, active/basal split, second card design or per-exercise card: see Decisions for Mark.

Notes from the review:
- W01's stat tiles are capped at AX3 and the summary headline at AX2, like W01's other numbers (the old hero clock was capped at AX2).
- At AX1–AX3 the Duration tile may switch from one line to two once a session passes 1:00:00, because the inline layout is chosen by width.
- The Coach footer is one caption line that also carries the quota; the legal review suggests a separate AI line in secondary ink that stays visible at accessibility sizes while typing.

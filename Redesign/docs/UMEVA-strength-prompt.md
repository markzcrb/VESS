# UMEVA 1.1: Strength workouts (sets, rest timer, 1RM, statistics)

**For 1.1. Don't start until 1.0 is uploaded.** Branch from the 1.0 tag into `strength`, one commit per step, tests green, verified on Mark's iPhone 17 Pro (Release). Never push to `main`. The Today rings are not touched.

**Goal.** A strength logger as quick as Strong, with UMEVA's own twist: training and food in one place. After a session, today's protein and Coach know about it. Runs, rides and other cardio keep coming from Apple Health. Only strength sessions are logged in UMEVA.

## Design
Figma file `6V1ynZXb5VWWowRvUqMJ7j`, section "New · Strength (workouts)" (`274:7159`):

| Frame | Node |
|---|---|
| W01 Strength session | `274:7160` |
| W02 Rest timer with the Dynamic Island | `275:72` |
| W03 Exercise detail (e1RM chart) | `275:218` |
| W04 Strength statistics | `276:72` |

Build light mode from the tokens. Use only the existing components; the set table and the input boxes are new, small and token-based.

## 1. Model (local store, on the device)
- **`Exercise`**:
  - `id`, `name`;
  - `muscleGroup` (chest, back, legs, shoulders, arms, core, full body);
  - `equipment` (barbell, dumbbell, machine, cable, bodyweight, kettlebell, other);
  - `isBodyweight`, `isCustom`.
- **Bundled library:** about 120 common exercises in English, in a JSON file. Users can add their own.
- **`WorkoutSession`**: `id`, `title`, `start`, `end`, `note`, `templateId?`.
- **`WorkoutExercise`**: the session, the exercise, the order, and the rest seconds (default 120).
- **`SetEntry`**: `index`, `weightKg?`, `reps`, `isDone`, `isWarmup`, `rpe?`, `completedAt?`.
- **`WorkoutTemplate`**: a name and an ordered list of exercises with their target sets. "Save as template" and "Start from template".
- **Units:** kg by default, lb as a setting (store kg, convert on display with the shared formatter).
- **Migration:** existing "Strength" workout entries stay as they are and keep showing in Activity. New sessions sit next to them.
- **Privacy:** local only. Included in "Delete all data" and the export. Nothing goes to the server except the summary Coach gets with consent (step 6).

## 2. W01 Session
- **Start from:** Activity › Workouts › "Start strength workout", a template, or "Repeat last".
- **Set table** columns: Set, Previous, kg, Reps, ✓.
  - "Previous" is the same set in the last session of that exercise.
  - The kg and reps fields are prefilled from Previous, with a numeric keypad.
  - Tapping ✓ marks the set done: success haptic, the row tint animates and the rest timer starts.
- **Add set** copies the last set. Swipe a set to delete, long-press to mark it as a warm-up. Exercise menu (…): replace, reorder, rest time, notes, remove.
- **New best:** a set with a higher e1RM than ever before shows the "New best" chip and a stronger haptic. Warm-ups never count.
- **Header:** the rest pill (the remaining time, opens W02) and Finish.
- **Finish:**
  - a summary sheet with duration, sets, volume and new bests, plus "Save as template";
  - then it's saved;
  - a session with no done sets asks before discarding.
- **The session survives** the app being closed or killed, and resumes on launch.
- **Protein card** at the bottom: today's protein against the target, from the existing day totals. "Ideas from your pantry" opens AI Chef with a protein focus. Hide the card if the user has no protein target.

## 3. W02 Rest timer and Live Activity
- The timer starts when a set is checked. It uses the exercise's rest time: −15 s, +15 s, Skip.
- **Live Activity** (ActivityKit) on the Lock Screen and in the Dynamic Island: the time left, the exercise and the next set. It ends when the session ends.
- **At zero:** a haptic, plus a local notification only if the app is in the background. The notification text is neutral ("Rest is over").
- Respect Reduce Motion and silent mode.

## 4. W03 Exercise detail
- **Metrics:** estimated 1RM (Epley: `weight × (1 + reps/30)`, for sets of 1–12 reps, never warm-ups), heaviest weight, and session volume. Range: 1M, 3M, 6M, 1Y and All. Group by session for 1M and 3M, by week for 6M, by month for 1Y and All.
- **The chart** uses Swift Charts: a line, points, a dashed trend line (least squares) and the latest point highlighted. Dragging scrubs to show the value and date.
- **Records:** best e1RM, heaviest set, best set volume, each with its date and set.
- **History:** sessions with their sets; a row opens the session.
- **Footnote** from Figma (Epley, "an estimate, not a tested maximum").
- **Tests:** Epley, the rep range limit, warm-ups excluded, grouping and the trend line.

## 5. W04 Statistics
- Open it from Activity › Workouts › "Strength statistics".
- **Range chips.** Six cards with sparklines and a change against the previous period of the same length:
  - workouts per week;
  - average duration;
  - total volume;
  - sets;
  - reps;
  - reps per set.
- **The headline** is generated from the numbers with fixed phrases (no AI), and is neutral.
- **Sets by muscle group** as bars.
- **Not enough data** (fewer than 3 sessions): the existing "not enough data" state.

## 6. UMEVA integration
- **Activity:** strength sessions appear in the Workouts list with their duration and volume. Energy uses the existing estimate rule from duration and effort, marked as an estimate (Compendium of Physical Activities, already on the Sources page).
- **Coach:** with the existing consent, `CoachContext` gets this week's sessions (date, duration, muscle groups, total sets and volume, new bests). No notes. Update `CoachDisclosure` and its key test.
- **Apple Health:** stays read-only in 1.1. Writing workouts to Health needs a new permission and its own decision by Mark. List it as an open item.
- **Sources page:** Epley (1985), and the volume and e1RM definitions.

## 7. Tests and report
- **Unit tests:** the model, Previous lookup, e1RM and records, the timer state machine, session persistence across a relaunch, statistics against the previous period, Delete all data, and the Coach context with and without consent.
- **UI tests:** start a session, check sets, the rest timer appears, finish, it shows in Activity, and the exercise detail shows the new point.
- **On the phone:** the Live Activity on the Lock Screen and in the Dynamic Island, and the session surviving a force-quit.
- **Report:**
  - commits;
  - screenshots next to the Figma frames (dark, light, AX5);
  - the exercise library size;
  - open items for Mark: writing to Apple Health, lb default by region, templates shared between devices.

# Onboarding: reference pass

Pass at 71b2976 on `design-overhaul`. Every image in `Redesign/References/onboarding/` was viewed at full size; nothing here is from a README.

- **Before:** `Redesign/Captures/overhaul-onboarding/before/<step>-{light,dark,ax5}.png` (AX5 is dark). Number steps also have `<step>-filled-*` (`-captureDraft`: 29 / 178 / 72).
- **Compare:** `Redesign/Captures/overhaul-onboarding/compare/<pair>.png`, reference left, ours right, scaled to the same height. The Mobbin footer is cropped off the outsiders images. `all-set-target-ready.png` has no footer.

**Capture limit.** The simulator drew no software keyboard in this pass: no Simulator.app is installed, and with the sim headless the keyboard frame is reserved (Continue lifts, the Done chip shows) but the keys aren't in the screenshot. The name step showed no keyboard at all. Keyboard placement below comes from the code and the Phase 2 captures (`overhaul-phase2/after/*-filled-*.png`). Check it on the iPhone.

## What the references are

| Reference | Source | What it shows |
|---|---|---|
| `outsiders-1.png`, `outsiders-2.png` | External app, Mobbin | Name step, empty and filled. Bold sans title, one grey line under it, a large input on an underline (placeholder at input size), a clear (x) button once filled, and one wide arrow button docked right above the keyboard. Return on the keyboard is an arrow, so it advances too. No progress bar, no back button. |
| `outsiders-3.png` | External | Health connect. A title with the user's name, a two-line reason, a picture of the Health permission sheet, and a "Connect to Health" CTA. Under the CTA, a bold privacy line ("…never leave this device") and a grey not-medical-advice line. |
| `outsiders-4.png` | External | Sex as three equal chips in one row, then date of birth on a wheel, the two blocks split by hairlines, and one arrow CTA at the bottom. |
| `all-set-target-ready.png` | External | Result reveal. "Your target is ready, Mark!", a gauge card with one big kcal number, three macro tiles (g and %), an info card, and back + Next at the bottom. |
| `R04 · … Base metabolism` | **Ours**, 1x | Top bar: a plain back chevron, then 7 progress segments on one line. In the content: "STEP 5 OF 7" caps, a serif title, a big number with its unit, one explanatory line, a filled summary card without hairlines (Base metabolism, + Everyday movement, a divider, a bold "You burn about" total), a footnote with the inputs and the formula, a Continue capsule, and a secondary text link ("How is this worked out?"). |
| `R05 · … Pace` | **Ours**, 1x | The same top bar and caps step line. A serif question, then three **option cards**: filled, about 16 pt radius, a leading radio, the title, and a detail line with numbers. The selected card is outlined with a filled dot and a RECOMMENDED badge. Then a "Projected weight" chart card, a Continue capsule, and a centred caption. |
| `R06 · … Plan ready` | **Ours**, 1x | Top bar with every segment full. "ALL SET" caps, then a **centred** serif title, a macro ring around 1,710 kcal a day, a filled card with Protein / Carbs / Fat rows and bars, plain Water and Goal rows, a centred footnote ("A starting point, not a rule…"), and Continue. |

## Mapping

| Reference | Our screen(s) | Compare image |
|---|---|---|
| outsiders-1, outsiders-2 | NameStep (2). The same "big input over the keyboard" pattern covers AgeStep (3), HeightStep (5) and WeightStep (6) | `name-empty.png`, `name-filled.png` |
| outsiders-4 (sex chips) | SexStep (4) | `sex.png` |
| outsiders-4 (date wheel) | AgeStep (3): we ask age, not a birth date | `age.png` |
| outsiders-3 | AppleHealthStep (12) | `health.png` |
| R04 top bar, step line, CTA and link | Every question step's header and footer (OnboardingFlow `progressHeader` / `footer`) | `question-header-R04.png` |
| R04 body (number + breakdown card) | Nothing today. Closest: AllSetView's Daily energy hero | `all-set-R04.png` |
| R05 option cards | GoalStep (1), ActivityStep (7), the diet list in DietStep (8) | `goal-R05.png`, `activity-R05.png` |
| R05 pace and projection | Nothing today (no pace question) | none |
| R06 | AllSetView | `all-set-R06.png` |
| all-set-target-ready | AllSetView | `all-set-outsider.png` |
| none | WelcomeView, RestrictionsStep (9), FocusStep (10), ShopStep (11), NothingToRestoreView, QuickSetupView | They follow the R04 header and footer and the R05 option style where they have options |

## Shared: header, progress, CTA, motion

| # | Difference | Reference | Ours | Proposal |
|---|---|---|---|---|
| S1 | Progress indicator | R04–R06: one line of **segments** (7), filled segments in ink, the rest light. The back chevron is plain and inline at the left of the bar | One continuous `VESSVesselLine` under a 44 pt circular back button, a centred caps group title ("ABOUT YOU") and a "6/12" counter | **fix**: a segmented bar with the chevron inline, as in R04. Segment count is a decision for Mark (see below). Keep a 44 pt hit target on the chevron even though it's drawn plain |
| S2 | Step label | "STEP 5 OF 7" caps at the top of the content, left-aligned, above the title | Centred caps group title in the header, plus "n/12" at the trailing edge | **fix**: move the step to a caps line above the title ("STEP 6 OF 12"), and drop the centred header title and the trailing counter. VoiceOver keeps "Step n of N" |
| S3 | Header surface | Plain, no hairline | Opaque, with a hairline only while scrolled | **keep**: our reference has no scrolling content, and the opaque header with the scroll hairline is the AX5 title fix. It stays as it is; only its content changes |
| S4 | Title | Serif, about 30 pt, regular, left-aligned (R04, R05) | Serif 30/34 (`editorialL` through the deprecated `dayWord`) | **keep** for size. **fix**: replace `dayWord` with `editorialL` in `QuestionScaffold` (same output, removes a deprecated style) |
| S5 | Title → subtitle → content | R04: about 24 pt from the step line to the title, 12–16 pt from title to text, about 24 pt to the content | 8 pt title→subtitle, 24 pt to the content | **fix**: 12 pt title→subtitle (`VESSSpacing.sm`), so the subtitle stops reading as part of the title |
| S6 | CTA | A full-width ink capsule pinned at the bottom; a **text** link under it for the secondary action (R04 "How is this worked out?") | Full-width capsule pinned (good). ShopStep's Skip is a second filled capsule (`vessSecondary`) | **fix**: Skip as a text link (`.brandText`, as Welcome's "I already use UMEVA") |
| S7 | CTA over the keyboard | outsiders-1/2: the CTA rides right on top of the keyboard, and Return advances too | Continue is docked above the keyboard, plus a Done bar reserve on number steps. Name uses `.submitLabel(.done)` with no `onSubmit` | **fix** (name only): `.submitLabel(.next)` with `onSubmit` going to the next step. **keep** for number pads: the Done-bar reserve is the keyboard fix from 4402eb8 and must not change. The reference's arrow-only CTA: **keep "Continue"** (a word reads better with VoiceOver and Large Content Viewer) |
| S8 | Step transition | Static frames. The segments imply each one fills as you go | Incoming step moves in from the trailing edge and fades; outgoing fades. `VESSMotion.spring` (0.35 / 0.86); the progress line springs; the header hairline fades. Reduce Motion: opacity only | **keep** the push. **fix**: with segments, fill only the segment for the step you land on (the spring on the width), and nothing else in the bar moves. Reduce Motion: no fill animation |
| S9 | Option haptics | n/a | Chips and option rows both play `.vessHaptic(.selection)` | **keep**: the card variant keeps it |

## Per step

### Welcome (B02): no reference
No differences to fix from this set. **keep**: the wordmark handoff from launch is tuned (B01 → B02). Any future change follows S6: one primary, one text link.

### Goal (1): R05 option cards
- **Option control:** hairline rows with a trailing checkmark, against R05's filled cards with a leading radio, the selected card outlined. **fix**: option cards (see "Hairline rows" below). Recommended badge: **keep out**, because we don't rank goals.
- **Spacing:** seven rows of 43 pt each, against cards of about 56 pt with 8 pt between. **fix** together with the cards. Seven cards still fit above Continue at default size; at AX5 the list scrolls, as it does now.

### Name (2): outsiders-1, outsiders-2
- **Layout:** already the reference's shape: title, one line, a big input on an underline, the CTA at the bottom. **keep**.
- **Type:** the input is `displayM` (32 pt semibold) and the placeholder "Your name" is drawn at the same size. The reference is about 36 pt bold. **keep**: 32 pt fits long names on one line.
- **Clear button:** the reference shows (x) once filled; we have none. **fix**: a trailing clear button (44 pt target, labelled "Clear name") while the field has text.
- **Return:** see S7. **fix**.
- **Continue enabled while empty:** the reference greys it out. **keep**: our name is optional ("Optional. Used to greet you.").

### Age (3): outsiders-4 (date wheel)
- **Control:** a date wheel against our number pad. **keep** the number field. Age is all the estimate needs (minimal collection), the field and its keyboard behaviour were fixed in several rounds, and a wheel at AX5 is worse.
- **Empty state:** an empty field shows only the cursor and "years", with no hint (open since Phase 2). **fix**: a tertiary placeholder in the field ("Age"), drawn like Name's, so the empty state matches the reference's placeholder.
- **AX5:** the title scrolls under the opaque header while editing (by design since 39a5768; option A, hiding the subtitle at AX while editing, is still not chosen). **keep**, flagged for Mark.

### Sex (4): outsiders-4 (chips)
- **Control:** three hairline rows against three equal chips in one row. **fix**: one row of three equal segments (a `VESSChipRow`-style control with equal widths), stacked as full-width option cards at accessibility sizes so "Prefer not to say" never truncates.
- **Hierarchy:** the reference puts a small sentence-case label ("Sex") over the chips. Ours has the question as the title. **keep** the question title; no extra label.

### Height (5), Weight (6): outsiders-1/2 pattern
- Same as Name: big number on an underline, the unit after it, Continue above the keyboard. **keep**. **fix**: the empty-state placeholder, as for Age.
- No out-of-range hint (Phase 2 open item). **keep** for now; it's a product decision.

### Activity (7): R05 option cards
- **Option control:** hairline rows with a title and detail, against R05's card with a title and a detail line. **fix**: option cards with detail, leading radio, outlined when selected.
- **Detail type:** ours is `bodyS` secondary, close to R05. **keep**.

### Diet (8): R05 for the list; no reference for the chips
- **Diet list:** hairline rows. **fix**: option cards.
- **"ALSO PREFER · ANY" caps header** over chips. **fix**: sentence-case header ("Also prefer · any"), the same as Nutrition preferences in You.

### Avoid (9), Focus (10): no reference
- Chips only. **keep** the chips.
- Avoid's "OTHER" caps field label (`VESSTextField`). **fix**: sentence case, with the header style the rest of the page uses.

### Where you shop (11): no reference
- **Country row:** a lone `VESSListRow` in a hairline `VESSRowGroup`. **fix**: card row (the same row in You › Where you shop is already a card).
- **Skip:** S6. **fix**.

### Apple Health (12): outsiders-3
- **Hierarchy:** the reference leads with a personal title and a picture of the permission sheet. Ours: the title "Apple Health", a subtitle, and six reason rows with icons. **keep** the rows: they list exactly what the system sheet will ask (5.1.1), and that is more honest than a picture of a sheet. **keep** the plain title (no name in it: the name is optional and may be empty).
- **Rows:** hairline rows with icon, title and detail. **fix**: card rows, not tappable, with a sentence-case header if one is added ("What UMEVA reads").
- **Privacy line under the CTA:** the reference puts a bold privacy line right under the button. Ours has a tertiary caption above the button. **fix**: move the caption under Continue, centred, `caption` size, with its first sentence at medium weight. **The wording needs Mark (and legal):** "never leaves this device" is not true for UMEVA, because Coach can send a summary of recent data when the user asks. An honest version would be "Read on this iPhone. UMEVA never writes to Health." It must not suggest more than that.
- **CTA label:** "Continue" against "Connect to Health". **keep "Continue"** unless Mark decides otherwise. The comment in OnboardingFlow ties it to App Review 5.1.1(iv): the button always goes to the system sheet, and the user chooses there.

### All set (AllSetView): R06, all-set-target-ready
- **Alignment:** R06 centres the caps label and the title. Ours is left-aligned. **fix**: centre the caps and the title block as in R06. The rows below stay leading-aligned.
- **Hero:** R06 shows a macro ring around kcal; the outsider shows a gauge card. Ours is a left-aligned `display` 48 pt "2 400 kcal" with "Estimated target" under it. **fix**: the kcal number centred and larger, with "kcal a day" under it and the "Estimated target" label kept. A **macro ring: only if Mark wants it.** It's a new data visual (colour is data, so it needs metric hues for protein, carbs and fat), and the Today rings are locked, so it mustn't look like one of them.
- **Targets:** hairline rows (Protein, Water, Steps, Sleep). R06 has a filled card with Protein / Carbs / Fat bars. **fix**: the targets as card rows under a sentence-case header ("Your daily targets"). Bars: **keep out**, since a bar against what? Nothing is logged yet, so a bar would be a fake fill.
- **R06's "Goal: 74 kg around 9 Feb" and R05's projection:** **keep out**. We don't ask for a target weight or a pace, so any date would be invented.
- **Outsider's info card** ("These numbers update weekly…"): **keep out**. UMEVA never changes targets on its own. Our footnote ("Energy, protein and water are estimated…") already says the honest version; **fix**: centre it under the targets, as R06 does.
- **CTA:** Open Today + "Connect Apple Health first" text link. This matches R04's primary + text link pattern. **keep**.
- **Motion:** the title fades in; the hero fades and rises 8 pt after 40 ms; the rows rise 6 pt, 40 ms apart; Reduce Motion fades only. The references imply a reveal of the number. **keep** the stagger. **keep out** a count-up: its in-between values would be fake numbers. If a ring is added, it draws once with the spring; under Reduce Motion it appears complete.

### Restore (NothingToRestoreView, QuickSetupView): no reference
- QuickSetup's "Goal", "Activity", "Diet" and "Allergies · any" are caps labels over chips. **fix**: sentence-case headers.
- QuickSetup has no progress header (it's one page). **keep**.
- NothingToRestore: text and two actions. **keep**; it follows S6 already if its second action is a text link (check when converting).

## Hairline rows still in onboarding and All set

These move to card rows, with sentence-case headers on the same page (rows and headers together, per `04-rows.md`):

| File | Where | Today | Becomes |
|---|---|---|---|
| OnboardingSteps.swift | GoalStep: `VESSRowGroup` of `VESSOptionRow` | hairline selection rows | option cards |
| OnboardingSteps.swift | SexStep: `VESSRowGroup` of `VESSOptionRow` | hairline selection rows | segmented chips (cards at AX sizes) |
| OnboardingSteps.swift | ActivityStep: `VESSRowGroup` of `VESSOptionRow` with detail | hairline | option cards with detail |
| OnboardingSteps.swift | DietStep: diet `VESSRowGroup` + "Also prefer · any" caps header | hairline + caps | option cards + sentence-case header |
| OnboardingSteps.swift | RestrictionsStep: "Other" `VESSTextField` caps label | caps | sentence case |
| OnboardingSteps.swift | AppleHealthStep: six reason `VESSRow`s in a `VESSRowGroup` | hairline | card rows (not tappable) |
| ShoppingLocationView.swift | `ShoppingLocationFields` Country row (used by ShopStep) | hairline in onboarding (a card in You) | card row: `QuestionScaffold` sets `.vessRowStyle(.cards)` |
| AllSetView.swift | `targets`: Protein, Water, Steps, Sleep `VESSRow`s | hairline | card rows + "Your daily targets" header |
| RestoreViews.swift | QuickSetup `section(_:)` caps labels | caps | sentence case (no rows) |

The option rows need the card variant of `VESSOptionRow` (radio + outline when selected). That extends the design system; the gallery gets a preview.

## Fix list, in order

1. `design(onboarding): question steps take card rows` (Goal, Activity, Diet, Shop country, Health reasons; `QuestionScaffold` sets `.vessRowStyle(.cards)`; sentence-case headers on Diet, Avoid). One commit, or two if `VESSOptionRow`'s card variant goes first.
2. `design(onboarding): option cards with a radio` (the `VESSOptionRow` card variant: leading radio, outline when selected; the selection haptic stays). Goes before 1 if split.
3. `design(onboarding): sex as one row of three` (equal segments, stacked cards at AX sizes).
4. `design(onboarding): segmented progress with the step above the title` (S1, S2, S8). Needs Mark's segment-count choice first.
5. `fix(onboarding): title and subtitle 12 pt apart` (S4, S5).
6. `fix(onboarding): Skip is a text link` (S6).
7. `fix(onboarding): name advances on Return and clears` (S7, clear button).
8. `fix(onboarding): number fields show a placeholder when empty` (Age, Height, Weight).
9. `design(onboarding): Apple Health privacy line under Continue` (wording from Mark first).
10. `design(onboarding): All set centred, targets as card rows` (title, hero, footnote, rows, header).
11. `design(onboarding): Quick setup headers in sentence case`.

About **11–13 commits**, plus captures and a doc update. Steps 4 and 9 wait on decisions; the rest can go in any order after 1–2.

## Decisions for Mark

1. **Segment count (S1/S2):** 12 segments, one per screen ("STEP 6 OF 12"), or 8 grouped by header (Goal, About you ×5, Activity, Diet, Avoid, Focus, Where you shop, Apple Health), with About you filling its segment in fifths?
2. **Apple Health privacy line wording.** It must stay true with Coach (no "never leaves this device"). Legal check.
3. **Apple Health CTA:** keep "Continue" (current 5.1.1 reasoning) or "Connect Apple Health"?
4. **All set macro ring:** add it (new data visual, metric hues, must not look like the locked Today rings) or keep the single kcal hero?
5. **AX5 number steps:** option A (hide the subtitle while editing at AX sizes) is still open from Phase 2.
6. **Number-step range hints and the under-18 deficit:** still open from Phase 2; not part of this visual pass.

## Status after the fixes (to b966327)

Decisions from Mark (2026-12-23):
- One segment per screen, with "STEP n OF N" using the real count.
- Apple Health wording and button stay; only the line's position changes.
- No ring on All set.
- The AX5 subtitle option stays open.

After captures are in `Redesign/Captures/overhaul-onboarding/after/` (light, dark, ax5; `-filled` for name, age, height, weight). Compare images, reference left, after right, are in `Redesign/Captures/overhaul-onboarding/compare/*-after.png`.

| Step | Changed | Still differs | Status | Compare |
|---|---|---|---|---|
| Header (all questions) | Plain back chevron inline with 12 segments, filled up to this screen; fill springs, none under Reduce Motion. "STEP n OF N" caps above the title (existing "Step %lld of %lld" key). Centred group title and n/12 counter removed. VoiceOver: Back, then the bar as "Step n of N"; the caps line is hidden from VoiceOver | Opaque header with a scroll hairline (R04 has none). At AX sizes the caps line shows in sentence case, as every `labelCaps` does there | done; hairline **kept** (AX5 title fix) | `question-header-R04-after.png` |
| Title block | 12 pt title→subtitle | none | done | same |
| Goal | Option cards: leading radio, outline when selected, semibold titles | R05's corner radius looks smaller than our 26 pt card radius | done; radius **kept** (one card radius app-wide) | `goal-after.png` |
| Name | Return is Next and takes Continue's path, once (guarded to Name); clear button while filled ("Clear name"), which refocuses the field | Our CTA says Continue (reference: arrow); bold sans title (ours serif) | done; label and type **kept** (VoiceOver, brand type). Return → Age needs the iPhone (keyboard reserve fix 3789249) | `name-after.png` |
| Age | Empty field shows "years" as a quiet placeholder | Number pad, not a date wheel | done; wheel **kept out** (minimal data, keyboard fixes) | `age-after.png` |
| Sex | One row of three equal option cards, one VoiceOver group labelled "Sex"; stacked option cards at AX sizes | "Prefer not to say" wraps to two lines in its third, and the other two cards match its height. No sentence-case "Sex" label over the chips (our question is the title) | done | `sex-after.png` |
| Height, Weight | Empty field shows "cm" / "kg" as the placeholder | No range hint | done; range hint is a product decision (Phase 2) | in after/ only |
| Activity | Option cards with detail | none | done | `activity-after.png` |
| Diet | Option cards; "Also prefer · any" sentence case, flush over chips | none | done | `diet-after.png` |
| Avoid | "Other" field title sentence case | none | done | in after/ only (no reference) |
| Where you shop | Country row is a card; Skip is a text link | none | done | `shop-after.png` |
| Apple Health | Reasons are card rows under the sentence-case header "Read from Health" (existing key); icons drop at AX sizes; the privacy line sits under Continue, centred, same words | At AX sizes the line stays in the scroll content after the reasons (docked, it covered the screen). At default size the last card (State of Mind) sits under the docked footer until you scroll. No permission-sheet picture, no personalised title | done; picture and title **kept out** (the rows match the system sheet; the name is optional) | `health-after.png` |
| All set | Centred "ALL SET" kicker, title and line. Hero: "DAILY ENERGY" caps, then the number with "kcal" inline (`VESSNumberWithUnit`), then "Estimated target". Targets are card rows under the sentence-case header "Daily targets" (existing key); each card reveals with its row; the starting-point note is centred under them | R06 puts "kcal a day" under the number and has no header. We keep "Daily energy" + inline kcal + "Estimated target": existing strings, and the estimate label must stay. No ring, macro bars, goal date or info card; our CTA is Open Today plus the Connect Apple Health link | done; the omissions are **honesty** (no invented or unlogged numbers, the estimate stays labelled) | `all-set-R06-after.png`, `all-set-outsider-after.png` |
| Quick setup | Section and field titles sentence case (`VESSTextField sentenceCaseTitle`); DEBUG `-captureQuickSetup` | "Almost there" kicker stays caps (kickers stay small caps) | done | in after/ only |
| Option radio | Capped at 1.3× (`radioMaxScale`), centred on the title's cap line | none | done | `goal-ax5`, `sex-ax5` in after/ |

Not changed (no keyboard in sim screenshots): the keyboard's own keys. Continue above the Done bar on number steps and the AX5 title under the opaque header were checked after each commit and are as before. Check the keyboard on the iPhone.

New strings: "Clear name".

Follow-ups from review (to d4ad94c):
- The progress bar is one VoiceOver element (`accessibilityRepresentation`, "Step n of N").
- Option selection changes at once under Reduce Motion.
- The number field placeholder takes part in layout and the tap area.
- A late keyboard hide from Name no longer clears Age's Done-bar reserve (`NumberPadFocus.editsNumberField`). Verify Name → Return → Age on the iPhone: the sim can't send Return without Simulator.app.

To check on the phone:
- Unselected option and segment cards in Dark are `card` on the canvas, a small step in tone. Check that they read as tappable in sunlight.
- At default size, Apple Health's last card sits under the docked Continue and privacy line until you scroll.

**For Mark (legal):** "Read as stress signals" (State of Mind and mindful minutes) is existing copy, unchanged in this pass. It reads close to a health inference; it's flagged for the legal and healthcare check, not changed here.


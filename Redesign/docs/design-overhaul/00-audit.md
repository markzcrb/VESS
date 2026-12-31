# Design overhaul: Phase 0 audit

Branch `design-overhaul` (from `strength`). Captures: `Redesign/Captures/overhaul-before/` (iPhone 17 Pro (marketing) simulator, Debug build, 9:41 status bar, dark and light, 46 PNGs). No Swift file, token or asset was changed; the uncommitted `VESS.xcscheme` and old capture edits were already in the working tree and stay out of these commits.

Scope: Onboarding, You/Profile, Coach chat, Strength (W01, Add exercise, Summary), Paywall. Rest (W02) and the Share sheet were not captured (see "Not captured").

Method: screenshots read against the brief's anti-slop checklist, plus a grep of the in-scope views for literal fonts, radii, spacing and animations. File paths are under `VESS/`.

## What is already good (keep)

- Real data in all captures; estimates are labelled ("≈ 209 kcal · Estimate", "e1RM").
- Greyscale chrome, hairline lists in Daily goals and the summary's exercise list, a clear left edge on all screens in scope.
- Tokens are almost fully respected: in the audited views there are no `Color.white/black` literals, no `cornerRadius:` literals and only 11 `.font(.…)` calls (mostly `.body`).
- One decorative gradient (insight border) and one glass use (`VESSDockedBar`, `glassEffect`). The `atmos*` top tint on You and Coach is a second, soft gradient (see cross-cutting 3). *Superseded by Wave 9 section gradients (2026-12-31), see CLAUDE.md rule 2 / design-overhaul/01-language.md.*

## Cross-cutting findings

1. **Number and unit hierarchy is flat.** Units are set at nearly the same weight as numbers: "2 016 kg", "3 of 5", "32 min", "78,4 kg", "58 bpm" (`.statValue` 22 heavy; `.statCardUnit` 17 semibold). The brief wants the unit lighter, smaller and muted. Only the You cards come close.
2. **Cards inside cards, borders on everything.** You is 8 bordered cards; the summary has 4 bordered tiles plus a bordered Energy card; the W01 exercise card contains row bands that contain pills.
3. **Colour roles blur.** The accent is periwinkle (RESTORE, SHARE, START A WORKOUT, Add set, paywall plan outline) and the Protein bars in Coach and the Sleep hue are the same lavender family. A link colour and data hues look alike, so "colour is data" cannot be read. Asset values (dark / light): accent `#9AA5FF` / `#4B57CF`, Sleep `#9A9CF0` / `#4F52B8`, Protein `#A897D8` / `#6F5CA6`. Sleep is within a few steps of the accent in both modes and Protein is the same family; the Coach protein chart uses a real data hue, so this is a palette issue, not a Coach bug.
4. **Too many type roles.** `VESSTextStyle` has 21 current cases and 13 legacy aliases (34 in all), with 16 distinct sizes (10.5 to 76). The brief says max 5 sizes.
5. **Radii overlap.** `VESSRadius` has 6 names but `control` and `large` are both 16.
6. **Motion is tokenised but not unified.** `VESSMotion` has 25 `Animation` constants (about 50 members counting durations and helpers); the default spring is spread over response 0.32/0.35/0.38 and damping 0.85/0.86/0.9. Literals remain in `Features/Onboarding/OnboardingFlow.swift:70,243` (`.snappy(duration: 0.35)`, gated by Reduce Motion), `Features/Coach/CoachView.swift:421` (`.easeOut(0.35)`), `:506` (`.easeInOut(0.5)`). The rest ring's `.linear(1)` in `StrengthRestSheet.swift:79,198` is a timer and is fine.
7. **No card to detail transition.** `matchedGeometryEffect` is used only in `VESSSegmented.swift`.
8. **Number formats mix** in the captures ("1,6 L", "78,4 kg" next to "6 420", "2 016 kg"). Probably the simulator region (Slovakia), not a bug, but 1.0 ships English-only: check on the iPhone before treating it as a finding.

## Screen by screen

### Onboarding
Files: `Features/Onboarding/WelcomeView.swift`, `OnboardingFlow.swift`, `OnboardingSteps.swift`, `AllSetView.swift`. Captures: `onboarding-1…9`.

Reads as generic or AI-made:
- Welcome: a thin wordmark in a large empty field, then a serif tagline "Your body, in balance." and a filler subtitle ("Food, drinks, sleep and recovery in one calm place."). Brand card, no product shown. (`WelcomeView.swift:59-64`)
- Eight steps share one layout: tracked-caps header, thin progress bar, serif title, grey subtitle. The caps header (GOAL, ABOUT YOU, ACTIVITY …) repeats the title. No step differs in rhythm.
- "A little about you" asks five things on one screen (name, age, sex, height, weight); the brief's pattern is one question per screen with a big input.
- "All set" (`AllSetView.swift`) is a plain list (Energy, Protein, Water, Steps, Sleep). No reveal, no count-up, no gauge. "Welcome, Mark." is the only personalisation; earlier steps don't use the name.
- Back is a bare chevron, not the circular control used on Coach and Profile.

Motion: step change `.snappy(0.35)`; stage changes `.opacity`; no number motion on All set. Reduce Motion is respected in code.

### You / Profile
Files: `Features/Profile/ProfileView.swift`, `YouStatistics.swift`, `PersonalProfileView.swift`. Captures: `you-1…4`.

- 7 bordered stat cards plus a bordered header card; all look alike. A chevron on every card repeats the affordance.
- Mini charts have no scale or meaning on their own: Steps and Water are six near-identical bars, Nutrition a line with a dashed baseline.
- Header card is a grey "M" circle, name, "My profile": an empty-avatar placeholder at the top of the most personal screen.
- Daily goals icons are thin line SF Symbols; card icons are heavier filled ones: two weights on one screen.
- Strength card's empty state is the accent link "START A WORKOUT" in tracked caps; the other cards show values.
- Profile: the name field is a filled box while every other row is a hairline row (two systems on one screen). The "Sign in" subtitle truncates ("…AI Ch…"). ADD PHOTO is an accent tracked-caps link under a grey avatar.

Motion: no card to detail transition; `vessRowAppear` is not applied to the cards (not verified frame by frame).

### Coach chat
Files: `Features/Coach/CoachView.swift`, `CoachChart.swift`. Captures: `coach-1…3b`.

- User bubble: grey fill, 16 pt radius, no tail. Coach has **no bubble**: plain text under a tracked "COACH" label with an ECG glyph. Two systems for two sides of a conversation (`CoachView.swift:158-170`, `CoachLabel` `:598`).
- Greeting "Good evening, Mark. What's on your mind?" is low-contrast grey and stays pinned under the nav bar once the thread scrolls.
- Inline protein chart and sleep ring card are Today/You cards dropped into text; the sleep card is clipped by the chip row in the capture.
- Suggestion chips scroll off the right edge ("How's my protein this w…") and remain after an answer.
- Input: pill field with an arrow in a grey circle; the disabled circle looks nearly the same as the enabled one. No "+".
- Footer "17 questions left today · Resets at 2:00 AM. Coach can make mistakes." is centred 12 pt tertiary text, two sentences run together.
- Thinking: three dots under the label (`CoachTypingIndicator`, `:495`), no elapsed time.

Motion: literals `.easeOut(0.35)` and `.easeInOut(0.5)`; the answer replaces the dots without a shared frame (inferred from code, not recorded).

### Strength: W01
Files: `Features/Activity/Strength/StrengthSessionView.swift`, `StrengthExerciseBlock.swift`, `Core/DesignSystem/Components/VESSDockedBar.swift` (`VESSStatTile`). Captures: `strength-w01-*`.

- The 64 pt rounded clock is strong. Under it, three equal tiles (VOLUME, SETS, EXERCISES): "3 of 5" and "2 016 kg" carry units as loud as values.
- Exercise card (dark capture re-taken after the first one showed Today): title, e1RM chip, `…`, a caps table header, 36 pt pills, check circles. Done rows are a full green band with a green check, and the "New best" strip under row 2 is a second green bar: two greens stacked.
- "+ Add set" is centred in accent inside a left-aligned card.
- The rest dock overlaps the next exercise header, and glass over the green row looks muddy.
- Finish is the brightest element in the header, heavier than the title; dismiss is a bordered circle.

Motion: `cardInsert` and `dockSwap` springs are consistent and respect Reduce Motion (code only).

### Strength: Add exercise
File: `StrengthExercisePicker.swift`. Captures: `strength-2-add-*`. A clean hairline list; the per-row history glyph (`chart.line.uptrend.xyaxis`) is lighter than the row text and its purpose is not visible; no recents or muscle-group grouping in the capture.

### Strength: Summary
File: `StrengthSummarySheet.swift`. Captures: `strength-3-summary-*`.

- Four equal bordered tiles (DURATION, START, VOLUME, SETS): START "6:07 PM" has the same weight as VOLUME, the least useful number as loud as the most useful. No headline number.
- No finished-workout moment: no count-up, only the existing success haptic.
- Best set per exercise is right-aligned in secondary grey, lighter than the "NEW BEST" tag beside it.
- Energy is a bordered card with a bordered `i` circle ("How we count" behind it). Honest, but heavy.
- Trash (top-left, bordered circle) has the same weight as SHARE.

### Paywall
File: `Features/Profile/VESSPlusView.swift`. Captures: `paywall-*`.

- Headline "Coach, Chef and photo estimates, every day." (serif 30) is a feature list, not a value statement.
- Benefits: four icons of different visual weight (camera, bubble.left, fork.knife, chart.bar); the limit sits in the same weight as the feature name ("Photo and menu estimates · Up to 30 a day"). Limits are real (good).
- Plan cards: Annual is outlined with a check and "SAVE 52 %" in accent caps; Monthly is plain with a shorter caption. Prices come from StoreKit (good).
- "Compare Free and UMEVA+" is a small centred grey link between a hairline and the CTA, so it reads as a footnote.
- Billing paragraph and Terms/Privacy are centred 12 pt tertiary text; AX5 not checked. The trial timeline exists in code (`step(…)` around lines 225-230) but does not show in the capture: check which state shows it before Phase 6.

Motion: plan selection uses `VESSMotion.selection`; no appearance motion.

## Not captured

- Rest (W02) and the Share workout sheet (`-strengthRestDemo`, `-strengthShareDemo` exist): capture in Phase 5.
- Today, Nutrition, Plan and the food Add sheet: outside the five areas of this run.
- AX5 and truncation at large sizes: not taken in Phase 0 (a checklist item; Phases 2-6 capture it). The Coach enabled-send state was not captured, so "nearly the same" for the disabled circle is inferred from the disabled state alone.
- Subagent notes, simulator-only so far: ordinary swipes did not scroll W01 (a slow drag did); one first tap on Coach right after launch opened Hydration. Check on the iPhone.
- Coach suggestion chips differ between the dark and light runs, so those two are not pixel-comparable.

## Top 10 by user impact

| # | Issue | Impact | Where |
|---|---|---|---|
| 1 | Flat number/unit hierarchy: units as loud as numbers | Every stat on screen | `VESSTypography.swift` (`statValue`, `statCardUnit`), `VESSDockedBar.swift` `VESSStatTile`, `StrengthSummarySheet.swift:186-197` |
| 2 | Coach: user bubble and Coach text are two systems; no tail, no grouping; thinking to answer jumps | Most-used conversation screen | `CoachView.swift:158-185,495,598` |
| 3 | Onboarding is eight same-looking form screens; "About you" asks five things | First impression, drop-off | `OnboardingSteps.swift`, `OnboardingFlow.swift` |
| 4 | "All set" has no reveal: the first result is a plain list | The first value moment | `AllSetView.swift` |
| 5 | Paywall headline and benefits read as a feature list; legal and Compare link are small, centred, grey | Revenue and trust | `VESSPlusView.swift:156-186,288-345` |
| 6 | Bordered cards inside cards; every You card has the same weight | Scan-ability of You and Summary | `YouStatistics.swift`, `StrengthSummarySheet.swift`, `StrengthExerciseBlock.swift` |
| 7 | Accent lavender sits next to Sleep/Protein hues | "Colour is data" unreadable | `VESSColor.swift` (`accent`, `sleep`, `protein`) |
| 8 | Summary has no finished-workout moment; Start time weighs as much as Volume | Payoff of Strength | `StrengthSummarySheet.swift` |
| 9 | 21 live type cases + 13 legacy aliases, 16 sizes | Inconsistency, slow changes | `VESSTypography.swift` |
| 10 | No card to detail transition; scattered motion literals; three near-identical springs | Feel of the whole app | `VESSLayout.swift` (`VESSMotion`), `OnboardingFlow.swift:70,243`, `CoachView.swift:421,506` |

Paywall legal text at AX5 is a compliance path and moves up once checked: capture it first in Phase 6 (and the trial timeline, which sits below the fold of the capture).

Runners-up: truncated "Sign in" subtitle; centred Coach footer; Coach disabled send state; icon weight mix in Daily goals; W01 dock over the green row; clipped sleep card in Coach.

## Honesty notes for later phases

- Keep "Estimate" on kcal and "Coach can make mistakes"; paywall limits come from `PlusLimitCopy` and prices from StoreKit, never hard-coded.
- The All set reveal keeps "a starting point, not a rule" and the Goals note; no medical wording.

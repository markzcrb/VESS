# UMEVA design references

Take structure, hierarchy, spacing and motion from these. Never copy branding, logos, colours, copy or illustrations. UMEVA keeps its own fonts, colours and voice (see Redesign/docs/design-overhaul/01-language.md).

## components/
- settings-rows.png — each row its own card (no hairlines, 8 pt apart), under sentence-case bold section headers: filled grey icon, title and value semibold, value in secondary grey, a subtitle on two-line rows, thin chevron. Take: card rhythm, row heights (56 / 72), icon size and fill, header style. Settings, navigation, value, toggle and selection rows only; data tables and Today stay hairline.
- data-cards-colour.jpg — small metric cards: label, big number, tiny progress bar, colour as data. Take: number vs unit vs label hierarchy, one hue per metric. Not: saturated full-card gradients.
- dense-data-boardui.jpg — data-rich dark UI. Take: tabular numbers, quiet chrome around dense data.

## motion/
- micro-interactions-bencho.jpg — timer ring, segmented speed control, small playful controls. Take: tactile states, pressed/selected feedback.
- transitions-dev.jpg — smooth transitions between UI states. Take: card to detail continuity, nothing teleports.

## onboarding/ (Phase 2)
- outsiders-1..4.png — one question per screen, big title, big input, one primary arrow button at the bottom; name input; Health connect screen with honest privacy line; sex as three chips and date as a wheel. Take: one question per screen, the size of the input, the progress feel. Not: their pink/red accent.
- all-set-target-ready.png — "Your target is ready, Mark!": a gauge with the calorie number, three macro tiles, an honest "these numbers update" note. Take: a reveal moment with the result, personalised by name. Keep UMEVA's "a starting point, not a rule".

## profile/ (Phase 3)
- my-statistics.png — "My statistics" list of metric cards with mini charts and a profile row on top. Take: card order and density, mini charts with a reference line.
- glass-data-cards.jpg — translucent cards over a photo. Take only: label/number/caption hierarchy. Not: glass over photos.

## coach/ (Phase 4)
- chat-bubbles.jpg — iMessage-like bubbles on both sides, grouped, with a timestamp. Take: one bubble system for both sides, tails/grouping, quiet timestamp.

## strength/ (Phase 5)
- w01-session.png — live session: warm-up hint, set table, duration and total weight tiles, body-map muscles, "Finish the workout" as a quiet outline button.
- summary.png — workout summary: duration/start/weight/sets tiles, energy card with "How we count", Save button. Take: honest energy split. Improve: one headline number, Start time quieter.
- share-card.png — share card with Fill/Transparent toggle and share targets row.
- exercise-3d-guide-later.png — 3D exercise guide with highlighted muscles. Later (1.2+), not in this overhaul.

## paywall/ (Phase 6)
- trial-timeline.webp — "Start your free trial": a three-step timeline (Today: full access / In N days: reminder before it ends / Day N: charged, cancel any time before), two plan cards with the selected one outlined and a check, "No payment now", one big CTA, the full price line under it. Take: the honest timeline, the plan cards, price per period spelled out under the CTA. Not: the dramatic photo, "SAVE 78%", "Help" text link, title-case CTA. Trial lengths and the reminder day must come from StoreKit and our real reminder, never hard-coded.
- plan-cards.webp — light paywall: title + one-line subtitle, plan cards side by side (price big, "/mo" small, billing line under), "Everything in Free, plus" checklist, one CTA. Take: number/unit hierarchy on prices, the checklist of what you get. Not: the rainbow gradient border and gradient button (anti-slop rule).

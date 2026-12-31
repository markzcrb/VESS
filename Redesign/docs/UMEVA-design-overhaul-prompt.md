# UMEVA design overhaul — agent brief

Goal: UMEVA should read as the work of a senior product designer with 20 years in iOS, not as AI-generated UI. Restraint, hierarchy, real data, motion with a reason.

Work on branch `design-overhaul` created from `strength`. `strength` (1.1) must not change.
References are attached in the chat (BoardUI, Bencho, Transitions.dev, iMessage bubbles, Oura-style glass cards, Apple widgets, The Outsiders onboarding, Onlyfits target / share card / settings / workout / summary). Take patterns, never branding, illustrations or copy. Keep UMEVA's colours, fonts and tokens unless Phase 0 changes them on purpose.

Hard rules (unchanged from the project)
- Don't touch the Today rings.
- Don't change prices, products or trial lengths. Paywall copy must match the real limits in code.
- Real data only. No invented scores, no fake numbers in empty states, estimates are labelled as estimates. No medical or performance promises.
- Dynamic Type up to AX5, VoiceOver, Reduce Motion, light and dark on every screen you touch.
- One commit per fix, don't push, xcscheme stays out. If any step takes longer than 15 minutes, stop and report.

## Phase 0 — Audit and design language (one chat, no screen changes)
1. Capture every main screen (Today, Nutrition, Plan, You, Coach, Add, W01, Rest, Summary, Paywall, Onboarding) on iPhone 17 Pro (marketing) simulator, dark + light → Redesign/Captures/overhaul-before/.
2. mark-reviewer writes `Redesign/docs/DESIGN-AUDIT.md`: per screen, the 3–5 things that make it look generated (see anti-slop list) and what a senior designer would change. Rank by impact.
3. Write `Redesign/docs/DESIGN-LANGUAGE.md` and update tokens to match it:
   - Surfaces: 3 levels of near-black / near-white, no pure #000 cards on #000.
   - Type scale: max 5 sizes. Display numbers SF Pro Rounded heavy, tabular digits, tight tracking; unit after the number in a lighter, smaller, muted weight ("72 BPM", "1,963 kcal"). Small caps labels with tracking for section headers only.
   - Colour: one accent; category colours (food, water, sleep, strength, heart) used only for data, never for chrome. No purple-to-blue gradients. (Top-of-screen gradients: superseded by Wave 9 section gradients (2026-12-31), see CLAUDE.md rule 2 / design-overhaul/01-language.md.)
   - Radius / spacing: 8-pt grid, 3 radii (chips, cards, sheets), consistent card padding.
   - Iconography: one SF Symbol weight and size per context; custom glyphs only where SF has none.
   - Motion tokens: spring(response 0.35, damping 0.86) default, 0.25 s ease for fades, stagger ≤ 40 ms, numericText transitions for every changing number, matchedGeometry for card → detail, haptic pairs (light on select, success on complete). All interruptible. Reduce Motion → fades.
   - Copy voice: short, specific, calm. No "Unlock your potential", no exclamation marks except one earned moment (end of onboarding, finished workout).
4. Report and stop. Mark approves the language before Phase 1.

## Phase 1 — Components (one chat)
Rebuild shared components on the new tokens, each with a preview in DesignSystemGallery:
- StatCard (label + big number + muted unit + one context line + tiny chart; sizes S/M/L).
- MiniChart: bars, line, tick ring (Bencho dial), hypnogram-style bars; non-interactive, VoiceOver one-line summary.
- SegmentedPill (BoardUI Weekly/Monthly/Yearly), ChipRow (Bencho playback speed), PrimaryButton / SecondaryButton / IconButton (circular glass), SheetHeader, SettingsRow (icon + title + value + chevron, grouped card).
- Bottom glass bar (W01 dock) and confirm sheet (Outsiders style) moved onto the new tokens.
swiftui-ios-builder builds, ecc:swift-reviewer on view performance, mark-reviewer on look. Capture the gallery.

## Phase 2 — Onboarding (one chat)
Pattern: The Outsiders + Onlyfits "target is ready".
- One question per screen, large left-aligned title, one line of why, big input, primary arrow button pinned above the keyboard, thin progress at top, back as circular glass button.
- Personalise from the name onward ("Nice to meet you, Mark").
- Apple Health screen: what we read and why, honest privacy line ("Stays on your iPhone. UMEVA only reads."), Connect / Not now.
- Result reveal: "Your targets are ready, Mark" with an arc gauge for kcal and three macro tiles; the numbers count up (numericText), the arc draws once; a note that targets adjust as you log. Not medical advice line kept.
- Ends at Today, no paywall interruption before the user has seen value (paywall offer comes after the first log, see Phase 6).
ecc:healthcare-reviewer on copy.

## Phase 3 — You / profile (one chat)
Use the existing You-redesign brief if not done: profile header + "My statistics" StatCards (Sleep, Heart, Steps, Nutrition, Water, Strength, Weight) with real data and designed empty states, then grouped settings rows with icons (Onlyfits settings pattern). Card → detail uses matchedGeometry.

## Phase 4 — Coach chat (one chat)
- iMessage-quality bubbles: user right in the dark grey bubble with tail, Coach left in a light bubble; consistent 18-pt radius, max width 78 %, timestamps grouped, not per message.
- Thinking state: dot-wave indicator (BoardUI) with elapsed seconds, replaced in place by the answer (no jump).
- Inline charts inside the answer use the Phase 1 MiniChart in a card, not raw images.
- Input bar: rounded field, + for context, send as filled circle; disabled state obvious. Suggested questions as ChipRow on an empty chat.
- Limit reached: one calm line with reset time + "Get more with UMEVA+" (already built), restyled.

## Phase 5 — Strength workout (one chat)
- W01: keep the current structure; restyle hero clock, stat tiles and exercise cards with the new components. Optional muscle-group strip (front/back silhouette, lit by groups trained this session) only if it can be drawn cleanly with our own vector — no copied art.
- Rest: full view uses a tick-ring dial (Bencho) instead of a plain circle; −15 / +15 / Skip as ChipRow; preset durations as a ChipRow.
- Summary: Onlyfits pattern already in place; restyle tiles, energy card with "How we count", exercises with best set right-aligned; finished-workout moment with one restrained haptic + subtle confetti-free animation (number count-up).
- Share card: Fill / Transparent toggle, page dots for layouts, bottom row of circular share targets (Instagram, Threads, X, Save, Share) — system share sheet underneath, no third-party SDKs.

## Phase 6 — Paywall (one chat)
- Value first: three real benefits with the real limits ("Up to 30 photo estimates a day", "30 Coach answers", "10 AI Chef recipes"), one short line each, icon from the design language.
- Plans as two (or three) selectable cards, annual pre-selected with the saving shown from StoreKit prices, never hard-coded.
- Trial timeline (Today → reminder → billing day) if a trial exists.
- Restore, Terms, Privacy always visible; legal text fully readable at AX5.
- Triggered after first value moment (first meal log or first finished workout) and from limits, never as a blocking wall on launch.
legal-compliance-checker and app-store-optimizer on copy.

## Phase 7 — Motion and polish pass (one chat)
- Tab switches, sheet presentations, card → detail transitions, number changes, list insertions across the app use the motion tokens; nothing animates without a reason.
- Haptics audit.
- Performance: no full-screen re-render on timers; Instruments Hitches before/after on Today, Plan, W01, Coach.
- Capture everything → Redesign/Captures/overhaul-after/, side by side with overhaul-before.

## Anti-slop checklist (mark-reviewer uses it on every phase)
- Everything centred; no clear left edge.
- Gradients or glass used as decoration rather than to separate layers.
- Purple/blue "AI" palette, glowing borders, neon shadows.
- Emoji or generic sparkles as icons; mixed icon weights.
- Same-size text everywhere; numbers not larger than their labels; units as loud as numbers.
- Cards inside cards inside cards; borders on everything.
- Vague copy ("Your journey", "Unlock", "Elevate", "Seamless"), exclamation marks, filler subtitles.
- Placeholder or fake data, zeros posing as data, empty states with no action.
- Inconsistent spacing / radii; elements not on the 8-pt grid.
- Animations that bounce for no reason, staggered everything, long durations.
- Inaccessible contrast in secondary text; truncation at AX sizes.

## Each phase ends with
- Captures before/after (dark, light, AX5) in Redesign/Captures/overhaul-*/.
- Filtered test command for touched features.
- Phone checklist for Mark.
- Short list of anything left for the next phase.

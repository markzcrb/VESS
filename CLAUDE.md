# UMEVA: instructions for Claude Code

This repo is the UMEVA iOS app (formerly VESS): SwiftUI, SwiftData, **minimum iOS 18**, iPhone only, bundle `app.umeva.ios`. Code identifiers stay `VESS*` (types, folders, targets); user-facing name is UMEVA. Read `VESS_ARCHITECTURE.md` for technical rules: they still apply in full.

## Current phase: 1.0 in TestFlight

- Version **1.0** is in TestFlight (groups Team and Friends). The build number rises on every upload (`scripts/bump-build.sh`); `MARKETING_VERSION` stays 1.0 until Mark says otherwise.
- Work now = fixing tester feedback and Mark's notes, then the App Store submission.
- `Redesign/docs/RELEASE-CHECKLIST.md` is the source of truth for release status. Keep it current; steps that need Mark are marked **[Mark]** with exact clicks.
- `scripts/check-release.py` must pass before every archive (no DEBUG screens, demo data or test launch arguments in Release).
- **1.0 ships in English only.** Languages come in 1.1+ per `Redesign/docs/UMEVA-localization-prompt.md` and the approved glossary in `LOCALIZATION.md`. Until then: every user-visible string in the string catalog, no sentences built from fragments, every number + noun as a plural variant.
- Mark archives and uploads himself (Xcode › Product › Archive). Never archive, upload, push to `main` or force-push unless he asks.

## Design system (the dark redesign, done)

The WHOOP/Oura-style dark-first redesign is implemented. `Redesign/` stays the reference:

| Path | What it is |
|---|---|
| `Redesign/Design/screens/` | Reference PNGs, @2x (804 px = 402 pt). Source of truth for layout. |
| `Redesign/Design/components/` | Component sheets and `Tokens.png`. |
| `Redesign/docs/SCREENS.md` · `ICONS.md` · `MOTION.md` | Screens, Figma icon → SF Symbol, animation and haptics. |
| `Redesign/docs/DATA.md` | Demo data and **mandatory overrides** (pescatarian + nut-free). |
| `Redesign/docs/PRODUCT-LOGIC.md` | Behaviour the design does not define. Ask before inventing it. |
| `Redesign/Brand/` | UMEVA brand assets and custom icons (e.g. `icons/milk-carton.svg`). |

Tokens and components live in `VESS/Core/DesignSystem/`; previews in `DesignSystemGallery`. Extend the system rather than styling a view ad hoc; new components use the `VESS` prefix.

### Precedence
1. **Visuals:** `Redesign/` supersedes the visual sections of `VESS_DESIGN_SPEC.md`.
2. **Copy tone and honesty** from `VESS_DESIGN_SPEC.md` still apply: calm, never judgmental, "25 kcal above your target" (never red), patterns not causes, estimates always labelled, nothing that reads as medical advice.
3. **Architecture** (`VESS_ARCHITECTURE.md`) applies in full: local-first (the log stays on the iPhone; only AI requests go to the server), deterministic domain rules, views only render state, MainActor default, no third-party packages.

## Ground rules

1. **Tokens only.** No hex values, font sizes or spacing literals in feature views.
2. **Colour is data.** Metric hues only on rings, bars, deltas and metric icons, and body diagrams (W01's muscle map: trained groups in the activity hue; Wave 11, Mark). Everything else greyscale. Links and CTAs use the link accent. Approved palette addition (Wave 9, 2026-12-31, Mark; replaces any earlier gradient or atmosphere rule): every `vessScreenBackground` screen has a top gradient that fades into the canvas: 11 section hues (`VESSSectionGradient`: sleep, heart, stress, steps, workout, hydration, caffeine, alcohol, sober, cycle, energy; `Redesign/References/gradients/`) on their sections' screens, the brand band (`VESSBrandGradient`) everywhere else, Today and the tab roots included; never on rings, bars or charts. Wave 10 (2027-01-01, Mark): Light bands are as strong as Dark; AA comes from what sits on them: mark a screen's header and hero block `vessOnBand()`, which in Light draws secondary, tertiary and accent ink as `text`, darker warning/optimal/alcohol shades and the section's darker hero-ring arc (contrast table in `VESSSectionGradient.peakOpacity` and `01-language.md`). Grey text scrolling through the band keeps its ink (accepted).
3. **Lists.** Hairline lists for data tables, timelines, status/metric rows, sheets and the rest of Today. Exception in Today: the Energy, Protein, Fibre and Hydration rows, the Meals list, the Water block, the Habits row and the Cycle row are separate cards via `.vessRowStyle(.cards)` (no hairlines; their section headers stay tracked caps). Settings-style pages (settings, navigation, value, toggle and selection rows outside Today) use one card per row via `.vessRowStyle(.cards)`, converting a page's rows and headers together or not at all (`Redesign/References/components/settings-rows.png`, `Redesign/docs/design-overhaul/04-rows.md`). Also cards (2026-12-24, Mark), with the diary's hierarchy (name, portion, kcal with a small unit): the diary's logged foods and drinks with the Caffeine row; the Add sheet's food search results and Recent / Favourites / My foods; Nutrition › Favourites and My foods; the Drinks list and Today's drinks; supplements (Add sheet and You › Supplements); Add ingredient; Plan's Add to slot; the Habits page's today list; the workout summary's exercises; and the Add exercise and Add a habit suggestion lists. Their pages' headers go sentence case with them. Wave 6 (2026-12-30, Mark; `Redesign/References/polish-round/wave6/settings-rows.png`): every list screen and sheet outside Today uses card rows with bold sentence-case section titles, including recipe lists, Plan slots and the Caffeine, Hydration and Alcohol logs. Card rows are solid (never glass), radius `VESSRadius.rowCard`, with filled leading icons outside Today; Today keeps its own look (outlined icons, `rowCardToday`). Pantry rows have no leading icon and Pantry sections no counts. Other allowed cards: the warm-up panel nested inside a W01 exercise card (Wave 11, Mark); InsightCard, ImpactRow, embedded Coach card, featured recipe, sheets.
4. **No emoji, sparkles, gradient text or glassmorphism.** Exceptions: the tab bar material; inputs (search fields, single-line text fields, composer) are a Liquid Glass capsule with a thin light edge and round buttons inside (`Redesign/References/polish-round/wave6/chat-composer.jpg`), solid fallback on iOS 18 and with Reduce Transparency; and the earlier approved glass controls (floating sheets, the Today chat button, the Add menu tiles' glass edge). Wave 8 (2026-12-31, Mark): segmented choices are the native segmented `Picker` (via `VESSSegmented`) and switches the native `Toggle`, so iOS 26 draws them in its own material; the Plan week header's Today and arrows are system glass buttons (`.systemGlass`). Rows and cards stay solid.
5. **Dark-first.** Keep the Appearance setting (System / Light / Dark). Every token has a Light value.
6. **Typography:** system serif (New York) for at most one editorial line per screen; SF Pro elsewhere, monospaced digits for numbers. Never bundle Newsreader.
7. **Icons:** SF Symbols, plus the custom template assets in `Redesign/Brand/icons/`.
8. **Accessibility:** Dynamic Type to AX5, 44 pt targets, VoiceOver labels on rings and rows, Large Content Viewer on the tab bar, respect Reduce Motion.
9. **Don't change business logic while fixing UI.** Reuse the domain rules (`NutritionTargetCalculator`, `DaySummary`, `HydrationLog`, `ExpirationStatus`, `OpenFoodFactsClient`, `FoodSearch`, entitlement/quota logic).
10. **Money paths:** the paywall only ever shows the App Store's price; entitlements are checked in one place; restore purchases always available. Don't touch StoreKit or the Supabase Edge Functions without saying so in the summary.
11. Keep all unit and UI tests green (`VESSTests`, UI tests). Mark tests on his iPhone 17 Pro; list anything you could only check in the simulator.

## Subagents

Use these without being asked. Name them explicitly when delegating, because similar ECC agents exist.

| When | Agent |
|---|---|
| Building or restyling SwiftUI views, components, StoreKit, HealthKit | `swiftui-ios-builder` |
| Build fails | `ecc:swift-build-resolver` |
| After each fix batch, before committing | `ecc:swift-reviewer` (Swift level), then `mark-reviewer` (project risks: UMEVA+, health data, tokens) |
| Before each TestFlight build and before App Store submission | `mark-reviewer`, `ecc:security-reviewer`, `ecc:healthcare-reviewer` |
| App Store listing, screenshots, review notes | `app-store-optimizer` |
| Privacy labels, consent texts, terms, subscriptions disclosure | `legal-compliance-checker` |
| Accessibility pass (AX5, VoiceOver, Reduce Motion) | `ecc:a11y-architect` |

- Small edits (copy, one token, one-line fixes): do them directly, no subagents.
- Reviewers only report. Fix what they find in the main session, then re-run the reviewer on the fix.

## Workflow for each batch of fixes

1. List what you'll change and anything ambiguous. Ask only if a choice changes product behaviour.
2. Fix, one commit per logical change.
3. Build and run on the simulator; for UI changes capture with `xcrun simctl io booted screenshot /tmp/<name>.png` and compare with the reference (simulator @3x vs reference @2x: scale the reference by 1.5), Dark and Light, AX5 where text grows.
4. Run the tests and the reviewers.
5. Summary: commits, what changed, review findings, what Mark must check on the phone, open questions. Update `RELEASE-CHECKLIST.md` if release status changed.

## Design facts that are easy to get wrong

- Width 402 pt, 20 pt side margins, section gap 32–36 pt. Detail screens have a centred TRACKED CAPS nav title and no tab bar.
- **Ring stroke ≈ 9.5 % of the radius** (11.8 pt on the 248 pt hero ring), flat caps, starting at 12 o'clock. `Tokens.png` says "of diameter"; that is a typo. The Today rings' layout is locked: don't change it unless asked.
- The Fuel ring is neutral white; other rings use their metric hue.
- MacroBar: grey = already logged today; hue = what this item adds.
- ImpactRow: centre-zero bar; HURTS left in amber, HELPS right in green; scale ±26 %.
- Sheets: 32 pt top radius, elevated background, 36×5 grabber, background dimmed 60 %.
- Demo and reference data: Mark is pescatarian and nut-free. Never show chicken or nut items; use `docs/DATA.md`.

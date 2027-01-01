# Design overhaul: the design language (proposal)

Status: **proposal for Mark's approval. No tokens were changed in Phase 0.** Every "today" entry below is a name in `VESS/Core/DesignSystem/Tokens/` as of commit 01e816a. Values I did not read (asset-catalog colours) are marked "check".

Principles, from the brief and the audit: restraint, hierarchy, real data, motion with a reason. Keep UMEVA's fonts and colours unless stated. Today rings stay as they are.

## 1. Type scale

Rule: five UI sizes (22, 16, 14, 12, plus the 12 pt caps label), display numbers (48, 28) and one editorial size (30); today there are 16 sizes. SF Pro; SF Pro Rounded heavy for display numbers; New York serif for one editorial line per screen (existing rule).

| Role | Size / weight | Use | Maps to today | Action |
|---|---|---|---|---|
| Display | 48 rounded heavy, tabular, tracking −2 % | Hero numbers: summary headline, All set kcal | `displayL` (48 bold), `timerHero` (64 heavy rounded), `statCardValue` (28) | Add `display` (48 rounded heavy) and `displayS` (28 rounded bold) for stat and summary numbers. **`displayL`, `displayHero` and every style Today uses stay as they are** (Today's hero is SF Pro bold, locked); migrate only `statValue`/`statCardValue` |
| Title | 22 semibold | Sheet and screen titles | `titleL` | Keep |
| Body | 16 regular / semibold | Rows, paragraphs | `bodyM`, `bodyMStrong` | Keep |
| Secondary | 14 regular | Subtitles, captions to numbers | `bodyS` | Keep |
| Caption | 12 regular | Footnotes, legal | `caption` | Keep |
| Label | 12 semibold caps, tracking 9 % | **Section headers only** | `labelCaps`, `labelCapsS`, `labelCapsLink` | Keep `labelCaps`; drop `labelCapsS` (10.5) and `labelCapsLink`: links use the existing `VESSTextLink` (accent, `bodyM` with arrow) |
| Unit | 60 % of the number's size, medium, secondary colour | Unit after a number ("1 963 kcal", "72 bpm") | `statCardUnit` (17 semibold) | Replace by a `VESSNumberWithUnit` view (Phase 1): ratio 60 % with a **floor of 12 pt**, wraps under the number at AX sizes, and localises as one string or plural variant (no number + literal unit fragments, per CLAUDE.md) |
| Editorial | 30 serif | One line per screen | `editorialL`, `editorialM` | Keep `editorialL`; remove `editorialM` once unused |

Remove (13 legacy aliases, migrate call sites): `dayWord`, `heroTitle`, `detailTitle`, `sectionTitle`, `rowTitle`, `body`, `secondary`, `label`, `badge`, `metricHero`, `metricLarge`, `metric`, `metricInline`; plus `displayTimer`, `timerBar`, `displayM`, `numberRow`, `numberS`, `statValue` once their uses move to `display`/`displayS`/Body with `monospacedDigit`. Phase 1's first task is a grep of call counts: **nothing with callers outside the five areas is deleted** (Today's ring styles stay).

Result: from 34 cases to about 10 (cases, not sizes). Tracking, line heights and the AX behaviour (caps become sentence case at AX sizes) in `VESSTextStyleModifier` stay.

Stat card values on You (reference pass): about 25 pt at the default size (scaled with Dynamic Type), units close to the number's size and clearly paler instead of 60 %; the 60 % rule stays for `display` numbers elsewhere.

## 2. Spacing (8-pt grid)

Today `VESSSpacing`: 4, 8, 12, 16, 20, 24, 32, 40, 48; `screenInset` 20; `section` 32.

Proposal: keep 4, 8, 16, 24, 32, 48; the 20 pt screen inset stays (Today's layout is locked at 20). Retire 12 and 20 as spacing for new work; existing uses migrate screen by screen in Phases 2-6, not in a sweep. Card padding: 16 everywhere (today `md` for most cards, `sm` inside set rows).

**You stat cards (reference pass, 2026-12-22, `03-you-reference.md`):** 12 pt padding (`sm`) and 8 pt (`xs`) between cards and between tiles, per `References/profile/my-statistics.png`. This overrides the 16 pt rule for the My statistics cards only.

Action: keep names; add a note in the file; no deletions in Phase 1.

## 3. Radii (three)

| Role | Value | Maps to today | Action |
|---|---|---|---|
| Chip | 8 (pills and chips use `Capsule`) | `small` 8, `tag` 5, `thumbnail` 12 | Collapse `tag`, `thumbnail` into `chip` for new work |
| Card | 16 | `control` 16, `large` 16 | Rename both to `card` (duplicates today) |
| Sheet | 32 | `sheet` 32 | Keep |

Continuous corners always (already so). Concentric rule: inner radius = outer radius − padding.

## 4. Surfaces and materials

Three levels, as in the brief; no pure black card on black.

| Level | Role | Today | Action |
|---|---|---|---|
| 0 | Canvas | `VESSColor.background` | Keep; check the dark value is not #000 |
| 1 | Card, sheet | `card` | Keep |
| 2 | Raised control, input, chip, selected row | `fill` | Keep |
| recess | Legend chip | `sunken` | Fold into level 0 or 2; remove if unused outside the scope |

Chevrons (reference pass): full-width You stat cards carry a small grey chevron top right; tiles don't. This reverses the Phase 3 "drop the chevron" step.

Borders: **none by default, to be proven first.** Light card `#FFFFFF` on canvas `#F6F6F3` is a thin step, so Phase 1 contrast-checks borderless cards in both modes and keeps `vessElevation()` or a hairline where they fail. Dark canvas `#0B0C0D`, card `#16181A`, fill `#1E2123` (not pure black) already give three levels. Today almost every card has a 1 pt `divider` stroke; new components separate by tone (level 1 on 0). Rows: settings, navigation, value, toggle and selection rows outside Today are one card per row (`settings-rows.png`): no hairlines, 8 pt between cards, radius 26; data tables, timelines and Today stay hairline lists (see `04-rows.md`). `borderStrong` stays for selected states. Light mode keeps the soft `vessElevation()`; dark none.

Glass: only the tab bar, the W01 dock (`VESSDockedBar`, `glassEffect`) and circular icon buttons that float over scrolling content. No gradient other than `insightBorder` (existing), the brand mesh and the Wave 9 section gradients (below).

Note: the `atmos*` tints (7 colours) put a blue-grey top gradient behind You and Coach in the captures. Decision for Mark: keep for metric detail screens only. *Superseded by Wave 9 below; `atmos*` removed.*

**Section gradients (approved palette addition, Wave 9, 2026-12-31, Mark).** Every screen on `vessScreenBackground` draws a top band (480 pt from the top of the screen, faded out into `background` at the bottom, soft but not zero at the sides, no edge, no layout change), replacing the `atmos*` tints and any earlier gradient rule:

| Section | Token | Light | Dark (55 %) | Peak α Light / Dark | Screens |
|---|---|---|---|---|---|
| sleep | `sectionSleep` | #7617F1 | #410D85 | 0.45 / 0.85 | Sleep |
| heart | `sectionHeart` | #D11A1A | #730E0E | 0.45 / 0.85 | Heart |
| stress | `sectionStress` | #192BD0 | #0E1872 | 0.45 / 0.85 | Stress |
| steps | `sectionSteps` | #1FB028 | #116116 | 0.6 / 0.56 | Steps |
| workout | `sectionWorkout` | #324F1C | #1C2B0F | 0.45 / 0.85 | Activity, workout detail, history, statistics, Add workout, strength stats and exercise detail |
| hydration | `sectionHydration` | #03A6FF | #025B8C | 0.6 / 0.54 | Hydration, Hydration history |
| caffeine | `sectionCaffeine` | #FFDB05 | #8C7803 | 0.85 / 0.37 | Caffeine |
| alcohol | `sectionAlcohol` | #7E032E | #450219 | 0.45 / 0.85 | Alcohol |
| sober | `sectionSober` | #B9FF85 | #668C49 | 0.85 / 0.34 | Sober |
| cycle | `sectionCycle` | #FF226A | #8C133A | 0.6 / 0.70 | Cycle |
| energy | `sectionEnergy` | #FF9605 | #8C5203 | 0.6 / 0.48 | Energy |

Shape (`VESSSectionGradient`, drawn in code, not the PNGs): one round radial blob centred at 58 % across and 38 % down the band, with fine static grain (a seeded noise tile of canvas-coloured specks at about 20 % in Light and 16 % in Dark, so it only raises contrast). Every other screen, Today and the tab roots included, gets the brand mesh in the top-band layout (`VESSBrandGradient(.screenTop)`), faded out the same way, at 40 % (Light) and 45 % (Dark); a recipe with a hero photo keeps the plain canvas (`.plain`). The product check sheet has the brand band too. Welcome, All set, the paywall hero and sign-in keep their own brand placements. Ring, bar and chart colours do not change off the band: section hues are never data colours.

**Contrast on the band (Wave 10, 2027-01-01, Mark).** Dark keeps the Wave 9 rule: the highest peak α (capped at 0.85) at which `text` and `secondaryText` keep 4.5:1 and the hero ring 3:1 at the blob's centre. Light uses Mark's stronger values (table above) and keeps AA by changing what sits on the band, not by fading it. A screen marks its header and hero block with `vessOnBand()` (`VESSOnBand.swift`; the nav bar title has it built in). Inside it, in Light only: `secondaryText`, `tertiaryText` and `accent` draw as `text`; `warningText` and `statusOptimalText` take darker shades (`warningTextOnBand` #804B0E, `statusOptimalTextOnBand` #176440, 4.6:1 or more on coral and cyan at 40 %) so HURTS / HELPS keep their meaning; the alcohol day circles take `alcoholOnBand` #6B3851 (3.14:1 on the alcohol band, was 2.19); and `VESSScoreRing` takes its section's darker arc (`ringArc…`). Coach's message times use `text` in Light wherever they sit. The flag covers blocks, not pixel positions, so at accessibility sizes it moves down with its block. Grey text that scrolls up through the band later keeps its grey ink: accepted (Mark), so the grey hierarchy stays.

Light, at the blob's centre: text / secondary / tertiary / accent; the depth from the screen top below which secondary / tertiary / accent pass 4.5:1 again (what decides which blocks are flagged); the metric hue and the Light arc against the band (3:1):

| Section | α | Contrast at centre | Depth (pt) | Ring hue | Light arc |
|---|---|---|---|---|---|
| sleep | 0.45 | 7.43 / 2.60 / 2.22 / 2.39 | 322 / 380 / 350 | #4F52B8 2.64 | `ringArcSleep` #4648A2 3.15 |
| heart | 0.45 | 7.78 / 2.72 / 2.33 / 2.51 | 319 / 378 / 347 | #B34A3C 2.25 | `ringArcHeart` #8F3B30 3.14 |
| stress | 0.45 | 6.98 / 2.44 / 2.09 / 2.25 | 326 / 382 / 354 | #3574AA 1.89 | `ringArcStress` #265279 3.11 |
| workout | 0.45 | 7.57 / 2.64 / 2.27 / 2.44 | 318 / 377 / 346 | #47884A 1.78 | `ringArcWorkout` #315E33 3.13 |
| alcohol | 0.45 | 6.34 / 2.21 / 1.90 / 2.04 | 334 / 387 / 360 | no ring | |
| steps | 0.6 | 9.30 / 3.25 / 2.79 / 2.99 | 298 / 365 / 330 | no ring | |
| hydration | 0.6 | 9.59 / 3.35 / 2.87 / 3.09 | 294 / 364 / 328 | #3574AA 2.60 | `ringArcHydration` #2F6797 3.13 |
| cycle | 0.6 | 7.20 / 2.52 / 2.16 / 2.32 | 332 / 386 / 359 | #A94E64 2.09 | `ringArcCycle` #803B4C 3.10 |
| energy | 0.6 | 10.9 / 3.82 / 3.27 / 3.52 | 266 / 345 / 304 | #B5762A 2.24 | `ringArcEnergy` #946122 3.14 |
| caffeine | 0.85 | 13.8 / 4.81 / 4.12 / 4.43 | 0 / 287 / 194 | #9E8228 2.78 | `ringArcCaffeine` #957A26 3.10 |
| sober | 0.85 | 15.6 / 5.44 / 4.66 / 5.01 | 0 / 0 / 0 | #23965F 3.19 | the hue |
| brand | 0.4 | coral 11.8 / 4.12 / 3.53 / 3.80; cyan 12.3 / 4.30 / 3.69 / 3.96 | 220 / 314 / 265 | | |

The arc tokens keep the metric hue in Dark. Computed without grain (which only raises contrast); depths at the blob's column.

## 5. Colour roles

One accent. Category colours are data only. Light and dark values live in `Assets.xcassets/Colors` (check; not read in Phase 0).

| Role | Today | Rule |
|---|---|---|
| Text | `text`, `secondaryText`, `tertiaryText` | Tertiary ≥ 4.5:1 (already documented) |
| Accent | `accent`, `accentFill`, `onAccent`, `accentSoft`, `accentPale` | Links and selection; primary CTA fill is `accentFill` (near-white in dark, near-black in light, as captured) |
| Data: food | `calories`, `protein`, `carbs`, `fat` | Rings, bars, deltas, metric icons only |
| Data: water, sleep, heart, activity, cycle, alcohol | same names | Same |
| Status | `statusOptimal/Sufficient/Poor`, `warning*`, `critical*` | Calm: never red for "above target" (existing copy rule) |
| Brand | `brand*` | Launch and welcome only |

Proposed changes:
1. **Palette kept by decision, 18 Dec.** Accent, Sleep and Protein keep their current hues.
2. **Done and records.** `activity` green marks completed sets and "NEW BEST" at once. Completed sets become neutral with a check; a new best keeps one green mark, an exception Mark must accept because CLAUDE.md limits metric hues to rings, bars, deltas and icons.
3. No purple-to-blue gradients, glowing borders or neon shadows (none exist today).

Remove after migration: `tintLink` (alias of `accentSoft`). (`atmos*` removed in Wave 9.)

Wave 11 (Mark): W01's muscle map, a body diagram, may use the activity hue for trained groups; the warm-up panel inside a W01 exercise card is an allowed nested card. The workout summary keeps its 2×2 tiles; edited times that overlap another session are accepted.

## 6. Iconography

- SF Symbols only; custom template assets only where SF has none (`UmevaMark`, `milk-carton`).
- One weight per context: regular in rows and chips, semibold in nav and circular buttons, filled for state (selected tab, completed set) and for the leading icon of a card row (`settings-rows.png`, secondary grey). Symbols without a `.fill` variant (`fork.knife`, `figure.walk`, `figure.stand`, `calendar`, `checklist`) stay outline in card rows; don't swap them for another symbol just to get a fill. Hairline rows and cards keep outline-regular.
- Size by context: row 20 (`VESSSize.rowIcon`), icon button 17 in a 40 pt circle (`iconButton`), tab bar system size.
- Monochrome, colour from role; metric icons take their data hue.
- No emoji or sparkles (existing rule).

## 7. Motion tokens

Brief defaults: spring(response 0.35, damping 0.86), 0.25 s ease fades, stagger ≤ 40 ms, numeric text for changing numbers, matched geometry for card to detail, interruptible, Reduce Motion to fades.

| Token (proposed) | Value | Replaces today | Action |
|---|---|---|---|
| `spring` | response 0.35, damping 0.86 | `toast` (0.38/0.86), `cardInsert` and `dockSwap` (0.35/0.9), `addSwap` (0.32/0.9), `addTileScroll` (0.35/0.85) | Point these at one value; keep `ringChange` (0.5/0.85) separate, the ring layout is locked |
| `fade` | easeInOut 0.25 | `selection` (snappy 0.25), `reducedCrossfade` and `sheetContentSwap` (0.2), Coach literals | Merge; Reduce Motion always maps to `fade` |
| `stagger` | 0.04 s, at most 8 items | `rowStagger` 0.04, `barStagger` 0.02 | Keep, cap the count |
| `ringSweep`, `chart` | 0.8 / 0.6 ease-out | same | Keep (rings and charts only) |
| Number change | `vessNumericText` | exists | Apply to every changing number in scope |
| Card to detail | `matchedTransitionSource` + `navigationTransition(.zoom)` (iOS 18) | none (`matchedGeometryEffect` only in `VESSSegmented`) | Add in Phase 3 for You cards; not for the Today rings |
| Swipe, splash | existing `swipe*`, `splash*` | | Untouched |

Review for removal: `insightBrighten` (0.9 s delay), `addFadeOut/addFadeIn/addSwapReduced` once Add is rebuilt.

Reduce Motion: movement and scale become `fade`; counting numbers change instantly; the ring sweep is instant (as today). Interruptibility: springs (retargetable) and no `.delay` chains on gesture-driven state.

## 8. Haptics

Today (`VESSHaptic`): `add`, `threshold`, `selection`, `success`, `warning`, `error`, `record`. The brief's pair maps to `selection` (on select) and `success` (on complete). Rules: one haptic per user action; none on scroll or automatic changes; `record` only for a new best; one `success` at a finished workout, none on the count-up. Nothing to add.

## 9. Components implied (Phase 1, listed not built)

| Brief component | Exists | Phase 1 work |
|---|---|---|
| StatCard S/M/L | `VESSStatCard` | Rebuild on the new type and radius; add `VESSNumberWithUnit` |
| MiniChart (bars, line, tick ring, hypnogram) | `VESSSparkline`, pieces in `CoachChart` | One `VESSMiniChart` with four styles and a one-line VoiceOver summary |
| SegmentedPill, ChipRow | `VESSSegmented`, `VESSChip` | Restyle; ChipRow is new (wraps at AX) |
| Primary/Secondary/IconButton | `VESSButtonStyle` (primary, secondary, quiet, quick, destructive); `VESSIconButton` (40 pt circle, 44 pt target) exists | Restyle on the new tokens; add a glass variant for floating use |
| SheetHeader, SettingsRow | `VESSSheetHeader`, `VESSRow` | Restyle; one card per row (`settings-rows.png`): filled grey icon, title and value semibold, optional subtitle, thin chevron; sentence-case bold section headers |
| Dock, confirm sheet | `VESSDockedBar`, `VESSConfirmSheet` | Move to the new tokens |
| Chat bubble | inline in `CoachView` | Phase 4, not Phase 1 |

## 10. Copy voice

Short, specific, calm; no "Unlock", "Elevate", "Journey", "Seamless"; exclamation marks only at the end of onboarding and a finished workout. Estimates say "estimate"; limits and prices come from code and StoreKit. To fix: Welcome subtitle, paywall headline, Coach footer (split into two lines).

## Decisions needed from Mark

1. Palette kept by decision, 18 Dec.
2. Remove the 13 legacy type aliases now (Phase 1) or only as each screen is rebuilt.
3. Cards without borders by default (recommended).
4. Atmosphere tints for metric detail screens only. (Superseded: section gradients, Wave 9.)
5. Stat values in SF Pro Rounded heavy (Today's hero stays SF Pro bold, per the locked ring layout).

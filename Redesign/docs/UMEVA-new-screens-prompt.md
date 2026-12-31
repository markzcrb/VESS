# UMEVA new screens: Hydration, Fuel, Alcohol and Sober

Start this only after the bug-fix round (`UMEVA-bugfix-prompt.md`) is fully committed. Branch `redesign`, one commit per screen, tests green, verify on Mark's iPhone 17 Pro (Release). Never push to `main`.

**Hard rules for the whole round**
- Don't touch the Today rings: not their values, the ring editor or the ring list. Mark's decision. The new screens are reached from the entry points below, not from new rings.
- Use the existing components and tokens: NavBar, ScoreRing, SectionHeader, ListRow, StatusRow, InsightCard, Chip, Button, the item 2 sheet header and `vessHidesTabBar()`. Don't add new one-off styles.
- Real data only. If a number or pattern can't be computed from the user's data yet, hide that block or show the existing "not enough data" state. Never show the sample numbers from Figma.
- Light and dark modes, Dynamic Type through AX5, VoiceOver labels, Reduce Motion, haptics and push animations as in item 14 of the bug-fix round.

**Design source:** Figma file `6V1ynZXb5VWWowRvUqMJ7j`, section "New · Hydration, Fuel and Alcohol" (`247:5573`).

| Screen | Dark | Light |
|---|---|---|
| W01 Hydration | `247:5574` | `253:5863` |
| F01 Fuel | `247:5636` | `253:6089` |
| A01 Alcohol | `247:5698` | `253:6261` |
| S01 Sober | `256:6157` | `257:7043` |
| S02 New tracker (sheet) | `257:6398` | `257:7321` |

**New tokens:**

| Token | Dark | Light | Use |
|---|---|---|---|
| `metric/alcohol` | #C68DA7 | #8D4A6A | |
| `atmos/alcohol` | #261C22 | #F2E8ED | |
| `status/optimal` | | | Sober (existing token) |

`atmos/alcohol`: *Superseded by Wave 9 section gradients (2026-12-31), see CLAUDE.md rule 2 / design-overhaul/01-language.md.*

## 1. W01 Hydration (pushed detail page)
**Entry points**
- Today › the Hydration section header ("Hydration ›");
- Today › the water bar;
- Nutrition › Drinks section header.

The existing hydration/drink sheet stays the way to add a drink, and this page opens it.

**Blocks**
- **Header:**
  - ring: today's water against the target, with the last drink time;
  - headline: from the existing hydration copy rules, e.g. on track / behind / done, plus the usual-evening note only if the data shows that pattern.
- **Quick add · water:** 250 / 330 / 500 / custom. Adding animates the ring and the list, with a success haptic. "All drinks" opens the drink sheet.
- **What counted:**
  - a stacked bar, then rows per drink group;
  - the percentages must come from the **existing hydration rules** in code, not from Figma;
  - "Alcohol · Doesn't count" pushes A01.
- **Caffeine today** row: pushes the existing Caffeine screen.
- **Through the day:** timeline and today's drink log. Swipe to delete, with undo.
- **Last 7 days:** bars with the target line, plus History.
- **Pattern card:** only from the existing Insights pattern engine, with enough data.
- **Footnote:** generated from the same rules as "What counted".

## 2. F01 Fuel (pushed detail page)
**Entry points**
- Today › tapping the big Fuel ring or the Fuel headline;
- Insights › Fuel.

Tapping the ring doesn't change the ring.

**Before building, read the existing Fuel score code** and render the page from it.
- If the real score is made of parts with points, show exactly those parts, weights and values.
- The Figma version (energy 30, protein 30, fibre 20, hydration 20) is a proposal. If the code differs, follow the code, and tell Mark in the report what the real parts are.
- The sum of the parts shown must equal the score. Add a unit test for that.

**Blocks**
- **"What makes {score}":** StatusRows with points and levels, plus the legend.
- **"Today against your targets":** rows that push the existing Energy, Macros (protein, fibre) and W01 screens.
- **"How Fuel works":** card text generated from the real rules.
- **Last 7 days:** score bars, average, History.
- **Pattern card:** only from the Insights engine.

## 3. A01 Alcohol (pushed detail page)
**Entry points**
- W01 › Alcohol row;
- the drink sheet's Alcohol category: a small "See alcohol ›" link;
- Insights.

Never put it on Today. If the user has `pregnant: true`, keep the page neutral and add no tips.

**Calculations** (one tested `AlcoholRules`):
- grams of alcohol = ml × ABV × 0.789;
- one standard drink = 10 g;
- kcal come from the existing drink data.

**Blocks**
- **Hero:** last 7 days total, then drinking days and alcohol-free days. Under it, the 7-day strip: filled circles show standard drinks on that day, empty circles are alcohol-free days. **No ring and no target.** Alcohol is never a goal.
- **Headline:** neutral and factual. Never praise or blame, never suggest drinking.
- **What you logged:** this week's alcohol entries, each with its drinks and kcal. "Log a drink" is a **Secondary** button that opens the drink sheet on Alcohol.
- **Last 30 days:** average drinks per week, alcohol-free days, energy from alcohol, most logged.
- **Drinks per week:** last 7 weeks, with week numbers.
- **Pattern card:** for example HRV or sleep after drinking days, only from the Insights engine, with "Patterns, not causes". Hide it without enough data.
- **"One standard drink" card and the neutral footnote,** as in Figma.
- **"Start an alcohol-free streak" row:** opens S02 with Alcohol preselected.

## 4. S01 Sober and S02 New tracker
This tracks any habit the user wants to stop, not just alcohol.

**Entry points**
- You › a new row "Sober" (in the section with Habits and Cycle);
- the Habits screen header link;
- A01's streak row.

If no tracker exists, You › Sober opens S02.

**Model** (local only, in the existing local store):
- `SoberTracker`:
  - `id`, `kind` (alcohol, smoking, vaping, cannabis, caffeine, sugar, gambling, other) and `customName` for other;
  - `startDate`;
  - `goalDays`, optional (7, 14, 30, 60, 90, 180, 365, or none);
  - `costPerUnit` and `unitName` (a drink, a pack, a cup, a bet…), both optional;
  - `baselinePerWeek`, optional;
  - `reason`, optional private text;
  - `checkInTime`, optional;
  - `createdAt`.
- `SoberEvent`: `trackerId`, `date`, `type` (checkIn(easy / okay / hard), craving(note?), slip(note?)).

**Rules** (`SoberRules`, unit-tested):
- the streak in days since the start or the last slip;
- milestones at 1, 7, 14, 30, 60, 90, 180 and 365 days;
- the next milestone;
- the calendar states for each day (before start, slip, sober, today, future).

**Money kept and units not used**
- Formula: `baselinePerWeek × weeks sober (× cost)`.
- For alcohol, the baseline can come from the 4 weeks of alcohol log before the start date. Otherwise it's asked in S02 (add a row "How much before, per week", optional).
- With no baseline, hide the block.

**Sleep and recovery block**
- Only for alcohol, smoking, vaping, cannabis and caffeine, and only with at least 14 days of Health data both before and after the start.
- It compares sleep, overnight HRV and resting heart rate with the 4 weeks before the start, labelled "Patterns, not causes".
- For sugar, gambling and other, hide it.

**S01 blocks**
- The tracker chips: switch between trackers, and "+ Add" opens S02.
- Ring: days against the goal, or only the days count when there's no goal.
- Milestones.
- **How's today?:**
  - Easy / Okay / Hard, one per day and editable;
  - "Log a craving", with an optional note.
- Calendar.
- "Since {date}".
- Sleep and recovery.
- Pattern card: from the user's own check-ins only. For example "You marked 3 of 4 Fridays as hard". Use it only when there are enough check-ins.
- Support card. "Find support near you" opens a sheet:
  - "Talk to a doctor";
  - "In an emergency call your local emergency number";
  - a link to `https://findahelpline.com`.
- "Log a slip" (Quiet button) asks for a confirmation, with a no-judgement text. It restarts the streak and keeps the history.
- Footnote.

**S02 sheet**
- Kind tiles; Other asks for a name.
- Then: Sober since (date picker, can't be in the future), goal, cost, before per week, why it matters, daily check-in time.
- "Start tracking". Several trackers are allowed. Long-press a chip in S01 to edit, pause or delete a tracker; delete asks for a confirmation.

**Icons**
- Use SF Symbols where they fit: wineglass for alcohol, smoke for smoking, cup for caffeine, leaf for cannabis, dice for gambling, ellipsis for other.
- For vaping and sugar, pick the closest symbol and list it in the report, so Mark can have custom icons drawn.

**Privacy (required)**
- Sober data never leaves the iPhone: no server and no analytics.
- It's included in "Delete all data" and account deletion.
- **Coach:** off by default. There's a separate toggle "Share Sober with Coach" in You › Privacy, with its own consent text and consent version. When it's on, `CoachContext` gets only kind, streak days, goal and this week's check-ins, never the reason or the craving notes. Update `CoachDisclosure` and its key test.
- **Daily check-in reminder:** a local notification with **neutral text** that never names the habit ("How did today go?"), so nothing sensitive shows on the lock screen.
- **Optional "Lock Sober with Face ID"** in You › Privacy, off by default. It locks S01 and S02 with LocalAuthentication; fallback is the device passcode.
- Update `Redesign/docs/APP-STORE-PRIVACY.md`, the privacy manifest if needed, and the review notes. Sober data stays on the device, and it reaches the AI processor only when the user turns on Coach sharing.

## 5. Tests and report
- Unit tests:
  - `AlcoholRules`;
  - `SoberRules`: streak, milestones, calendar, money kept, the sleep block's 14-day rule;
  - Fuel parts sum to the score;
  - the hydration counted amounts come from the existing rules;
  - the Coach context includes Sober only with consent;
  - delete-all wipes Sober.
- UI tests:
  - every entry point opens its screen, and the tab bar behaves (`vessHidesTabBar`);
  - S02 creates a tracker, and it appears in S01;
  - a slip restarts the streak.
- **Report:**
  - commits;
  - screenshots of each screen in light, dark and AX5 next to the Figma frame;
  - the real Fuel parts, if they differ from Figma;
  - the icons needing custom art;
  - anything hidden because there wasn't enough data;
  - anything blocked.

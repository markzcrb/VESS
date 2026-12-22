# Phase 3 reference pass: You vs `References/profile/my-statistics.png`

Compared before any edit: the reference phone screen (cropped, scaled to the same height) next to our `you-top-light.png` (iPhone 17 Pro simulator, sample data, default text size, at adb785f). Both come out at about 2.27 px per pt, so the numbers below are points. The reference wins on structure, spacing, sizes and charts; colours, fonts and copy voice stay UMEVA's (`Redesign/References/README.md`). `glass-data-cards.jpg` only confirms the label / number / caption order inside a card.

## Differences found

| # | Area | Reference | Ours (adb785f) | Fix |
|---|---|---|---|---|
| 1 | Nav title | none at rest | "YOU" centred caps title | Hidden at rest, appears once the profile row scrolls under the bar |
| 2 | Profile row position | avatar top ~70 pt from the screen top | ~147 pt (under the title) | Row sits near the top |
| 3 | Avatar | ~72 pt | ~55 pt | ~70 pt, scales with Dynamic Type |
| 4 | Section header | "MY STATISTICS" primary ink, heavier, little tracking | secondary grey, tracked caps | Primary ink, heavier |
| 5 | Header to first card | ~22 pt | ~15 pt | Small; follows the section header style |
| 6 | Card padding | ~10–12 pt | ~16 pt | 12 pt (`VESSSpacing.sm`) |
| 7 | Gap between cards | ~9 pt vertical, ~11 pt between tiles | ~13 pt / ~12 pt | 8 pt (`xs`) both ways |
| 8 | Value size | ~25 pt | ~32 pt | ~25 pt role, scaled with Dynamic Type |
| 9 | Unit | about the number's size, clearly paler | 60 % size, secondary | Paler than the value, still readable (≥ 4.5:1) |
| 10 | Chevron | small grey chevron top right on full-width cards, none on tiles | none (removed in Phase 3) | Back on full-width cards only |
| 11 | Goal line | tight under the value: "7 000 steps goal", "1 800 kcal goal" | "Goal 8 000 steps", "of 2 400 kcal · 108 g protein", normal gap | "8 000 steps goal", "2 400 kcal goal", tight under the value |
| 12 | Chart position (wide) | small (~57×44 pt), bottom right | ~92×40 pt, centred, caption under | Small, bottom right, no caption |
| 13 | Steps chart | thin grey bars, last in the hue, dashed goal line | wider bars, no goal line | Thinner bars, dashed line at the real step goal |
| 14 | Nutrition chart | hollow markers on a thin line, dashed goal line, latest highlighted | line with a filled end dot | Hollow markers, latest highlighted (see 20), dashed line at the real calorie target |
| 15 | Weight chart | (their body measurements) hollow markers, dashed line | line, end dot | Same marker style; dashed line only when `goalWeightKilograms` is set |
| 16 | Sleep tile | full-height segmented strip of stage blocks, "10 PM … 6 AM" axis labels, footer line | four-row hypnogram, caption "Last night", times as the detail line | One full-height segmented strip, bedtime and wake as axis labels, footer "Last night". No score, no heart rate in the strip |
| 17 | Heart tile | range bars with a thin line and end dot, hour labels 0 6 12 18, footer "80-116 today's range" with the numbers bold | hourly range bars, caption "Today", "Range 49–142" | Hourly range bars, a thin line at today's resting rate, hour labels 0 6 12 18, footer "49–142 today's range" with the numbers emphasised |
| 18 | Period captions | none | "7 days", "30 days", "Last night", "Today" under charts, and under the value at AX | Drop the visible period captions; Sleep's "Last night" is its footer. At AX sizes no caption that could describe the value. VoiceOver keeps the period |
| 19 | Card label | small caps grey, monochrome icon | tracked caps, icon in the metric hue | Keep ours (colour is data) |
| 20 | Highlight colour | green (their brand) | metric hue | "Latest marker in the accent" read as the metric's own hue at full strength, earlier markers muted; the link accent stays for links |

## Not taken (and why)

- Sleep score, "Perfect" verdict, "75 BPM" inside the sleep strip: we have no sleep score and won't invent one.
- Dense heart bars: we only have hourly ranges (`heartRateToday: [HourlyRange]`), so at most 24 bars.
- Body measurements card: we have no chest/waist/hips data; Weight keeps its own card.
- Profile photo: the initial avatar stays unless the user adds a photo.
- Their colours, type and marketing frame.

## Still different after the polish pass (at a5fb5b7)

Polish done: series over 7 points draw a plain line with only the latest marker (Weight); the heart resting line is a 0.5 pt muted rule behind the bars; goal dashes use `chartGoal` at 0.5 pt (2.68:1 Light, 2.87:1 Dark), quieter than the data line `chartLine` (3.25:1 / 3.50:1); units 23 pt against the 25 pt value in `statUnitText` (4.70:1 / 4.66:1), 20 pt fallback only where the tile would wrap; the Strength empty card has the wide-card height with the link on the goal line's row; the Heart tile reads "Resting heart" when it shows a resting value.

- Profile row top ~80 pt vs ~68 pt: the reference frame has no real status bar; ours keeps the system inset.
- Units are a little smaller than in the reference (23 vs ~25 pt) so contrast and tile width hold.
- Heart resting line has no end dot; it sits low when resting is near the day's minimum (real data).
- Sleep strip shows as many blocks as recorded stage segments (4 in the sample night vs ~10 in the reference).
- Guide lines are drawn only when the target lies within the data range ±50 %, so a far-off goal never flattens the trend.
- Strength empty card leaves the value row empty above the link, so the card keeps the wide-card height.

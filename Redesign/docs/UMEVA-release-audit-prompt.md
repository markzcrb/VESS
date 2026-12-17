# UMEVA 1.0: release-readiness audit (motion, UI, security, App Store)

Branch `redesign`. Read your progress note, `Redesign/docs/RELEASE-CHECKLIST.md` and `Redesign/docs/UX-SWEEP.md` first. One commit per area, tests green, verified on Mark's iPhone 17 Pro (Release) where a step says so. Never push. Don't edit `supabase/` (the backend side owns it; the server audit is already done, see the end).

**Hard rules:** the Today rings are not touched (code, values, UI). Real data only. Fix what is safe to fix; anything needing a design or product decision goes to the open list for Mark with a screenshot.

The output is `Redesign/docs/RELEASE-AUDIT.md`: one table per area with item, status (pass / fixed / open), evidence (test name, screenshot path or file:line) and commit. At the top: **Blockers for 1.0** (must fix before upload), **Should fix**, **Mark's steps**.

## 0. Fix first: Mark's screenshots (31 Oct, Release build on his phone)
These are confirmed on the phone. Fix them before the sweep and add before/after captures.

**W01 Hydration: the ring centre**
- The caption "of 1,6 L · last drink 5:23 PM" still runs into the ring track. It is on one line, and its right end touches the blue arc. The earlier fix limited it to the inner *diameter* minus 16 pt, but the caption sits well below the centre, where the inner circle is much narrower. Limit the width to the circle's chord at the caption's y position, minus 16 pt (`2·√(r² − d²) − 16`, where d is the distance from the centre). Better still, always use two short lines: "of 1,6 L" / "last 5:23 PM".
- Remove the "HYDRATION" label inside the ring, because the screen title already says it. Then centre the value and caption group vertically in the ring. Right now the value sits high and the caption sits low.
- Apply the same rule to the shared ScoreRing everywhere it has a caption: W01, F01, S01, Energy, Sleep. Check at the default size and AX5. **The Today rings are not touched.**

**W01 Hydration: the drink log and the day timeline**
- The log rows have their own near-black full-width background, so they look like a different component from the rest of the page. Use the standard ListRow on the page background with hairline separators and 16 pt margins.
- One layout for every row. The amount is always right-aligned ("30 ml", "250 ml"). The "counts as 24 ml" part is the subtitle, and only appears when the counted amount differs. Today, coffee rows have no right-hand amount while water rows do.
- The timeline shows 3 dots for 6 drinks because drinks at the same minute overlap. Merge drinks within ~15 minutes into one dot that shows their count (or grows slightly), so the number of drinks in the header matches what you can see.

**Paywall**
- "UMEVA+" appears twice: once as the title in the bar and again as the purple eyebrow under it. Keep the title in the bar and remove the eyebrow.
- "Restore" uses a bigger font than the bar title and isn't vertically centred with ✕. Use the SheetHeader trailing-action style.
- What's included must be on the paywall itself (App Store 3.1.2), not only behind "Compare". Add three short rows above the plans, with the plan's real limits from the shared plan table, not hard-coded: "Photo and menu estimates · 15 a day", "Coach · 10 a day" and "AI Chef · 5 a day". The numbers must match what `entitlement` returns.
- The divider above the CTA spans the full width while the cards are inset. Inset it to the 16 pt margins, or remove it.
- The CTA and the terms text must follow the selected plan. Annual says "Start 7-day free trial" plus the trial terms. Monthly has no trial, so it must say "Subscribe for 7,99 € a month" with the monthly renewal text. Check that switching cards updates both, with an animated text change.
- The links at the bottom are spread out with large gaps ("Compare Free and UMEVA+", "Terms of Use", "Privacy Policy"). Put "Compare Free and UMEVA+" as a single link under the cards. Put "Terms of Use · Privacy Policy" on one small line at the bottom, with a 44 pt tap target each.
- Show "Test account · 50 / 30 / 30 a day" only to testers, as it is now. Make it a small caption under the CTA so it doesn't read as part of the legal text.
- Check the "−48 %" badge maths against the StoreKit prices (12 × monthly vs annual), and compute it, never hard-code it.

## 1. Sources and methods page (if not built yet)
Add You › About › "Sources and methods", in the app's own style (NavBar, SectionHeader, ListRow). **List only sources the code actually uses; read the code first.**
- Energy needs: the exact BMR/TDEE formula and activity factors in the code, with the original paper.
- Food data: USDA FoodData Central SR Legacy, Open Food Facts (ODbL attribution), our recipe calculations.
- Vitamins and minerals: EU Regulation 1169/2011, Annex XIII (NRVs).
- Hydration, alcohol (10 g standard drink), sleep, heart: the real source for each rule the code uses. A rule with no published source says "UMEVA's own rule" and explains it. Never invent a citation.
- Prices: Open Food Facts Open Prices, and AI estimates when there's no data.
- AI: Coach, photo and menu estimates and AI Chef use Anthropic's Claude; estimates can be wrong and everything is editable.
- Footer: "UMEVA is not a medical device and doesn't diagnose or treat. Talk to a doctor."
- A small "How it's calculated" link on Fuel, Energy, Nutrients, Hydration and Alcohol opens the matching section.
- Also write the list to `Redesign/docs/SOURCES.md` for the review notes and the website. Test: every URL is https and each link opens its section.

## 2. Motion and UI sweep, round 2
The first sweep (UX-SWEEP.md) predates these screens, so audit them with the same nine checks as before (transitions, animated state changes, haptics, header/back/close component, 8 pt grid and 16 pt margins, no truncation or layout jump, scroll edge, no empty loading frames, Reduce Motion, AX5, VoiceOver, light and dark):
- W01 Hydration, F01 Fuel, A01 Alcohol, S01 Sober, S02 New tracker;
- Nutrition › Nutrients, food detail Nutrition facts (collapsing sections), recipe Nutrition facts;
- prices on product, recipe, AI Chef draft and grocery list, including "Sign in to see prices", "+ N items without a price" and loading (no jump when the price arrives: reserve the line);
- You › Where you shop, the country picker, the onboarding step;
- pantry "Pick a date…" and the date sheet;
- USDA results in the Add search (short name and subtitle, no jump while results load);
- the Sources page.

Then one quick pass over the whole app for regressions from the last rounds: every push and pop with the tab bar (`.toolbar(.hidden, for: .tabBar)` on the pushed view), swipe back and cancelled swipe back on 5 random screens, and the camera hints at AX5.

Capture before/after for every fix into `Redesign/Captures/audit/` (gitignored).

## 3. App security and privacy
Check each item and record the evidence:
1. **Secrets:** the app bundle contains only the Supabase URL and publishable key. No service-role key, no Anthropic key, no other secret anywhere in the repo or its history (`git log -p` search for `sk-`, `service_role`, `eyJ`, `ANTHROPIC`). Report what you searched for.
2. **Tokens:** the Supabase session is stored in the Keychain (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly` or stricter), never in UserDefaults or files. Sign-out and account deletion remove it.
3. **Local data at rest:** the local store, the prices cache, photos in flight and any exports use file protection `.completeUntilFirstUserAuthentication` or stricter. Temporary meal photos are deleted after the estimate, including on failure and cancel (test it).
4. **Network:** App Transport Security with no exceptions; every URL is https. Only these hosts are contacted: our Supabase project, Open Food Facts (world.openfoodfacts.org) and Apple. List every host found in code. No third-party analytics or ads SDKs.
5. **Logging:** no personal or health data in logs in Release (meal names, notes, Sober reasons, Health values, emails, tokens). `os_log`/`Logger` interpolations use `.private` for anything user-related. Search and fix.
6. **Server responses:** decoding never crashes on unexpected JSON from any function (missing fields, wrong types, huge arrays). Add a fuzz-style unit test per response type.
7. **Entitlements and trust:** UMEVA+ is decided only by the server's `entitlement` answer and StoreKit verification; nothing in UserDefaults can unlock it. Debug-only screens, flags and launch arguments (`-aiMock` etc.) are compiled out of Release (the existing test must still pass).
8. **Sober privacy:** Sober never leaves the iPhone unless "Share Sober with Coach" is on; the reminder text is neutral; with "Lock Sober with Face ID" on, the screen is covered in the app switcher snapshot and after returning from background.
9. **Delete all data and Delete account:** wipe the local store, prices cache, shopping country, Sober, Keychain session, iCloud key-value copy and any cached images; the next launch starts at onboarding. Test both.
10. **Health:** HealthKit is read-only; the usage strings match what is read; Health data reaches the server only inside the consented Coach context.
11. **Privacy manifest and label:** `PrivacyInfo.xcprivacy` lists every required-reason API used (UserDefaults, file timestamps, disk space, system boot time…) with the right reason codes, and it matches APP-STORE-PRIVACY.md (including Coarse Location for the shopping country).
12. **Links and input:** any URL scheme or universal link handler validates input; pasted or typed text (food names, notes, pantry) is length-limited before it is sent anywhere.

## 4. App Store compliance
- 1.4.1: the Sources page exists; no diagnosis or treatment claims anywhere (copy search for "cure", "treat", "diagnose", "medical", "doctor-approved").
- 3.1.2: the paywall shows the price and period from StoreKit, what is included, that it renews automatically and how to cancel, plus working Terms (EULA) and Privacy links; Restore is visible.
- 5.1.1(v): account deletion is in the app and works.
- Sign in with Apple works and is offered next to email sign-in.
- The listing (`Redesign/docs/appstore/en.md`), screenshots and age-rating answers match the build. Nothing in the screenshots shows sample numbers the app can't produce.
- Mark the Release checklist steps that are still open, with their status.

## 5. Stability and performance on the phone
- Full test suite on the phone (Do Not Disturb on). 0 failures, or each explained.
- Cold launch to first frame under 400 ms, warm under 200 ms; no hitches scrolling Today, Diary, Nutrients and Discover (Instruments, Release).
- Memory after 10 minutes of normal use; no leaks in Instruments' Leaks on Coach, the camera and AI Chef.
- Airplane mode: launch, log a meal, open recipes with cached prices; AI features show the offline message.
- App size (download and install) before and after this round.

## Report
- commits;
- RELEASE-AUDIT.md with the three lists at the top;
- the security evidence (what was searched, the host list, the Keychain and file-protection settings);
- test and performance numbers;
- before/after captures for every UI fix;
- anything blocked.

## Server audit (done by the backend side, for the record)
Every public table has RLS; clients can only read their own `ai_usage` and `subscriptions` rows; all other tables (testers, global counters, prices) are closed to clients. Quota and price functions run only as the service role and use an empty `search_path`. All AI functions require a signed-in, non-anonymous user and check quotas; `appstore-notifications` verifies Apple's signature. Account deletion cascades to `ai_usage`, `subscriptions` and `ai_testers`. Open: enable leaked-password protection in Supabase Auth (Mark), and the `APP_APPLE_ID` secret once the App Store record exists.

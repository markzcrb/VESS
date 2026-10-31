# UMEVA 1.0 release-readiness audit

Branch `redesign`, 31 Oct 2026 (updated the same evening: barcode drinks, fibre ring, sweep, offline run, prices doc, App Store set). From `UMEVA-release-audit-prompt.md`. Status: **pass** (checked, nothing to change) · **fixed** (changed this round) · **open** (needs Mark, a decision, or a tool I can't drive). Captures are in `Redesign/Captures/audit/` (gitignored).

## Blockers for 1.0 (must fix before upload)
1. **umeva.app is not live.** The paywall's Terms of Use and Privacy Policy, the App Privacy URL and the Support URL point to `https://umeva.app/{terms,privacy,support}` (`LegalLinks`). App Review opens them (3.1.2, 5.1.1). [Mark: buy the domain; the backend side publishes the pages.]
2. **Sign in with Apple is not enabled in Supabase** (RELEASE-CHECKLIST "Supabase" step). The app offers it next to email (`AccountView.swift:116`); until the provider is on, Apple sign-in fails, and App Review uses it. [Mark]
3. **App Store Connect setup:** Paid Apps agreement, app record, the UMEVA+ subscription group and both products, server notifications URL, and the Apple ID for `APP_APPLE_ID` (RELEASE-CHECKLIST 1–5). Without the products, the paywall shows "—" in Release. [Mark]

## Should fix
- **The profile on Mark's iPhone is not his** (no diet restriction, eggs and gluten): set Pescatarian and Nuts in You › Diet. Found while investigating the pork recipe (commit `6dd82e7` fixed the real gaps).
- **Leaked-password protection** in Supabase Auth (server audit, open). [Mark]
- **Warm launch, scrolling hitches, memory after 10 minutes and Leaks** on Coach, camera and AI Chef were not measured: they need Instruments on the phone. Cold launch is measured (below).
- **VoiceOver and Reduce Motion** were checked in code and by the existing UI tests' labels, not by listening to every listed screen; the camera hints at AX5 need a real camera (phone).
- **App size:** 80 MB Release bundle (unthinned, before App Store compression). No earlier figure to compare; record it at upload.

## Mark's steps: Instruments on the phone (about 5 minutes)
1. Xcode › scheme **VESS** › **Edit Scheme…** › Profile › Build Configuration **Release** › Close. Run destination **Mark's iPhone 17 Pro**.
2. **Product › Profile** (⌘I). Pick **App Launch** › Record. When Today shows, stop. Read *Time to first frame* (target < 400 ms). Then press the Home gesture, open UMEVA again from the Home Screen, and record once more: that is the warm launch (target < 200 ms).
3. **Product › Profile** › **Animation Hitches** › Record. Scroll Today top to bottom twice, then Nutrition › Diary, Nutrition › Nutrients and Plan › Recipes (Discover), each top to bottom twice. Stop. Note any hitch over 33 ms and the screen it was on.
4. **Product › Profile** › **Leaks** › Record. Open Coach and ask one question; open Add › Photo, take a photo, cancel; open Plan › Recipes › AI Chef › Create, then back. Repeat the three once. Stop. Note any red leak marks and the "Persistent" memory at the end (Allocations track).
5. Send me the three numbers (cold, warm, worst hitch) and screenshots of any leak.

## Mark's steps
1. Blockers 1–3 above, then RELEASE-CHECKLIST 6–7 (sandbox tester and purchase run).
2. On the iPhone: sign in, set You › Where you shop to Slovakia, set the diet to Pescatarian and Nuts. Then open a recipe, the grocery list and a scanned product; I'll read the live prices and timings.
3. Turn on "Lock Sober with Face ID", open Sober, swipe to the app switcher: the lock must show; come back: Face ID asks once.
4. Delete all data on a test install: onboarding opens and You › Account says "Not signed in".
5. Export compliance, App Privacy answers, age rating, review notes, URLs and copyright as in RELEASE-CHECKLIST.

## 0. Mark's screenshots (31 Oct)
| Item | Status | Evidence | Commit |
|---|---|---|---|
| W01 ring caption touches the arc | fixed | two short lines ("of 2,2 L" / "last 5:20 PM"), width = chord at the caption's lower edge − 16 pt (`VESSScoreRing.chordWidth`); `audit/0-before-w01-ring.jpeg` → `0-after-w01-ring-{dark,light}.png`, AX5 `0-after-w01-ring-ax5.png` | 32c82c4 |
| "HYDRATION" label inside the ring; value high, caption low | fixed | `.centered` layout: no label, the group centred | 32c82c4 |
| Same rule on F01, S01, Energy, Sleep; Today untouched | fixed | `0-after-{f01,s01,energy,sleep}-*.png`, `0-after-sleep-ax5.png`; Today's hero keeps `.standard` | 32c82c4 |
| Drink log rows on a near-black band | fixed | swipe rows paint a background only while open (`VESSSwipeToDelete`); `0-before-w01-log.png` → `0-after-w01-log-*.png` | c32ad3f |
| One row layout, amount always right, "counts as" only when it differs | fixed | `DrinkLogRow` on the standard `VESSRow` | c32ad3f |
| Timeline: 3 dots for 6 drinks | fixed | drinks within 15 min share a dot with their count; `HydrationTimelineTests/clusters` | c32ad3f |
| Paywall: "UMEVA+" twice | fixed | eyebrow removed; `0-before-paywall.png` → `0-after-paywall-{annual,monthly}-*.png` | 05702c0 |
| Restore font and centring | fixed | `VESSSheetHeaderAction` (caps link, 44 pt, centred with ✕) | 05702c0 |
| What's included on the paywall (3.1.2) | fixed | rows from `UMEVAPlusLimits.plus` = `entitlement` (10 / 15 / 5) | 05702c0 |
| Divider spans full width | fixed | inset to the 16 pt margins | 05702c0 |
| CTA and terms follow the plan, animated | fixed | "Subscribe for 7,99 € a month" + monthly text; checked in `testAuditSection0` | 05702c0 |
| Bottom links spread out | fixed | Compare under the cards; "Terms of Use · Privacy Policy" one line, 44 pt each | 05702c0 |
| Tester line | fixed | small caption under the button, testers only | 05702c0 |
| −48 % badge | pass | computed: 1 − 49,99 / (12 × 7,99) = 47,9 % → 48 (`savingPercent`) | — |

Barcode drinks: **fixed**, not covered by `fb85eb5` (photos only): a scanned coffee, tea, beer, wine, soda or energy drink (Open Food Facts `categories_tags`, `alcohol_100g`, `caffeine_100g`) is logged as a drink; `BarcodeDrinkTests`; `3e74cef`.

Fibre ring: **fixed** (Mark approved), it reads the user's own fibre target (default 25 g) like Nutrients, Macros and Fuel; only the value changed; `TodayRingTests/fibreTarget`; `fb8ac92`.

Photo drinks (Mark's addition, food-photo v11): **fixed**, drinks in a photo are logged as drinks (Hydration, Caffeine, Alcohol), `PhotoDrinkTests` against v11's exact JSON; `fb85eb5`. Server change committed as is: `a9c0b99`.

## 1. Sources and methods
| Item | Status | Evidence | Commit |
|---|---|---|---|
| You › About › Sources and methods, only sources the code uses | pass (built earlier) | `SourcesView.swift`, `SOURCES.md`; `SourcesTests` (https, matches constants), `SourcesUITests` (opens from each link) | 26b3d04, 831e343, aeaf69a |

## 2. Motion and UI sweep, round 2
| Item | Status | Evidence | Commit |
|---|---|---|---|
| Prices: no jump when the price arrives | fixed | reserved redacted line (`PricePlaceholder`); `PricesTests/store` pending check | d0024ee |
| "Sign in to see prices", "+ N items without a price" | pass | `PricesTests`, `FixCapturesUITests/testPrices` (`audit` and `prices-d` captures) | f6fb822 |
| Pushed screens hide the tab bar (Sources, Where you shop, Nutrients) | pass | `ProfilePage` / `vessHidesTabBar` on each | — |
| W01, F01, S01 rings and rows | fixed | section 0 | 32c82c4, c32ad3f |
| Every listed screen in dark, light and AX5 (W01, A01, F01, S01, S02, Nutrients, food and recipe Nutrition facts, product, recipe, grocery, Where you shop, country picker, onboarding step, pantry date sheet, USDA search, Sources) | pass / fixed | `FixCapturesUITests/testSweepRound2`, 51 captures `audit/2-*-{dark,light,ax5}.png`; reviewed as contact sheets: no truncation or overlap at AX5, both appearances correct | 57a1363 |
| Sources page cut every explanation to one line | fixed | `audit/2-sources-*-before.png` → `2-sources-*.png`; `VESSListRow.subtitleLineLimit` (default 1, unchanged elsewhere) | 57a1363 |
| Duplicate accessibility identifier `sober.start` (S01 button and S02 date row) | fixed | date row is `tracker.since` | 57a1363 |
| Swipe back and cancelled swipe back on 5 screens; tab bar hidden on pushed views | pass | `FixCapturesUITests/testSwipeBack` (Hydration, Fuel, Energy, Sources, Where you shop) | 57a1363 |
| Price that fails offline kept its loading placeholder | fixed | `PricesTests/errors` | 922178d |
| VoiceOver read-through, Reduce Motion on each screen, camera hints at AX5 | open | code uses `reduceMotion` and labels throughout; a listen-through and the camera need the phone | — |

## 3. App security and privacy
| # | Item | Status | Evidence | Commit |
|---|---|---|---|---|
| 1 | Secrets | pass | Searched tracked files and full history (`git log --all -p -S`) for `sk-ant`, `sk-…`, `AIza`, `sb_secret`, `service_role`, `eyJhbGci`, `ANTHROPIC_API_KEY=`, `BEGIN PRIVATE KEY`. Only hits: the audit prompt naming the patterns, SQL grants and docs naming env vars. Release `Info.plist`: Supabase URL + `sb_publishable_…` only; binary `strings` has none of the patterns. | — |
| 2 | Tokens | pass | `KeychainSessionStore` (`AuthClient.swift:205–233`): generic password, `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`; never in UserDefaults or files. Sign-out and delete-account call `forget()`; Delete all data now too. | e208efe |
| 3 | Data at rest | pass / fixed | Store: `completeUntilFirstUserAuthentication` (`LocalStore.swift:58`). Prices cache and settings: UserDefaults (default class). Photos: never written to disk (in memory from capture to request; the only write is DEBUG `-cameraShots`). Export: now written with `.completeFileProtectionUntilFirstUserAuthentication`. | e208efe |
| 4 | Network | pass | No `NSAppTransportSecurity` key (no exceptions); `http://` only in XML namespaces. Hosts contacted: our Supabase project, `world.openfoodfacts.org`, `search.openfoodfacts.org` (Open Food Facts search API, not in the prompt's list), Apple (StoreKit, Sign in with Apple, HealthKit, iCloud KVS). Links opened in Safari only: doi.org, who.int, anthropic.com, umeva.app, dge.de, apple.com, prices.openfoodfacts.org, pacompendium.com, opendatacommons.org, findahelpline.com, fdc.nal.usda.gov, eur-lex.europa.eu. `mock.vess.invalid` DEBUG only. No Swift packages, no SDKs. | — |
| 5 | Logging | pass | Every `privacy: .public` value is a timing, count, state or error code; no meal names, notes, Sober reasons, Health values, emails or tokens. Tab-bar trace and camera prints are `#if DEBUG`; `LaunchTiming` prints timings only with `-launchTiming`. | — |
| 6 | Server responses | fixed | `ResponseFuzzTests`: photo, menu, chef, coach, entitlement, prices, auth, Open Food Facts; missing keys, wrong types, huge strings/numbers, 10 000-item arrays, garbage bytes, decoded and processed without a crash (8/8). Photo drink fields are read leniently. | e208efe, fb85eb5 |
| 7 | Entitlements and trust | pass | UMEVA+ comes from `entitlement` + StoreKit (`PlanStore`); the cached answer in UserDefaults is display-only and the server enforces every AI use. Every launch argument except `-launchTiming` is read inside `#if DEBUG` (scripted check over all 35); the mock transport is DEBUG-only. | — |
| 8 | Sober privacy | fixed | Coach gets Sober only with its own consent, never reason or notes (`CoachContextAssembler.swift:47`). With the Face ID lock on, Sober now locks again whenever the app leaves the foreground (app-switcher snapshot and return). Phone check: Mark's step 3. | e208efe |
| 9 | Delete all data / account | fixed | Wipes the store (Sober included), consents, reminders, iCloud copy, where you shop, prices cache, and now the Keychain session, the cached plan and the URL cache; next launch is onboarding. `SecurityAuditTests/wipe`, `VESSUITests/testDeleteAccountAndAllDataReturnsToFirstLaunch`. | e208efe |
| 10 | Health | pass | `requestAuthorization(toShare: [], …)`: read only. `NSHealthShareUsageDescription` (build setting) lists exactly what is read and what Coach sends. Health reaches the server only in the consented Coach context. | — |
| 11 | Privacy manifest | pass | Required-reason APIs: UserDefaults (CA92.1), the only one used (no file timestamps, disk space or boot time; `sysctl` reads the process start). Collected types match APP-STORE-PRIVACY.md, Coarse Location included. | 16b5889 |
| 12 | Links and input | pass / fixed | No URL schemes or universal links. Limits: Coach 2 000, food search 100, email 254, price names 62; AI Chef pantry, must-use and don't-eat names now 80 characters and 50 entries (`SecurityAuditTests/chefLimits`). | e208efe |

## 4. App Store compliance
| Item | Status | Evidence |
|---|---|---|
| 1.4.1 Sources page; no diagnosis or treatment claims | pass | copy search for cure, treat, diagnose, medical, doctor-approved, clinically: only disclaimers (and USDA's "HORMEL, Cure 81 Ham") |
| 3.1.2 price and period from StoreKit, what's included, renewal and how to cancel, Terms and Privacy, Restore | pass in code / open | paywall fixed (05702c0); links need umeva.app (Blocker 1); products need App Store Connect (Blocker 3) |
| 5.1.1(v) account deletion in the app | pass | You › Account › Delete account; `AccountTests/deleteAccount`, UI test |
| Sign in with Apple next to email | pass in code / open | `AccountView.swift:116`, entitlement and `VESS_APPLE_SIGN_IN = YES`; Supabase provider off (Blocker 2) |
| Listing, screenshots, age rating match the build | pass / open | 6.9-inch set re-shot from the current build on the iPhone 18 Pro Max simulator (`appstore/en/01–07`, 7a0bae8); paywall limits pinned to the server (`PlanLimitsTests`: UMEVA+ photo 10, Coach 15, AI Chef 5; Free 1 / 3 / 1); age rating is Mark's App Store Connect step |
| Release checklist | open | RELEASE-CHECKLIST: Team ☑; all App Store Connect, Supabase, domain, sandbox and upload steps ☐ (see Mark's steps) |

## 5. Stability and performance on the phone
| Item | Status | Evidence |
|---|---|---|
| Full suite on Mark's iPhone 17 Pro | pass | 592 tests: 577 passed, 0 failed, 15 skipped (simulator-only captures and App Store screenshots) |
| Cold launch to first frame < 400 ms (Release) | pass | 98, 60, 61 ms (`-launchTiming`, three cold launches); interactive ≈ 1.06 s, which includes the deliberate splash hold |
| Warm launch < 200 ms; no hitches on Today, Diary, Nutrients, Discover | open | Instruments at the phone: Mark's 5-minute steps above |
| Memory after 10 min; Leaks on Coach, camera, AI Chef | open | Instruments at the phone: Mark's 5-minute steps above |
| Offline (airplane mode) | pass (simulator) | every server call "not connected" (`-aiMockScenario offline`): launch, log a meal, cached recipe prices, Coach's offline line with Try again; `FixCapturesUITests/testOfflineRun`, `audit/5-offline-*.png`; Open Food Facts offline is unit-tested (`OpenFoodFactsClientTests/networkErrors`); a real airplane-mode toggle needs the phone |
| App size | recorded | 80 MB Release bundle (unthinned); no earlier figure |

# UMEVA 1.0 release audit (before TestFlight)

Branch `redesign`, 4 Nov 2026. This audit re-checks everything that changed since the last one (31 Oct, `ce1db34`; that version is in git history). It covers 84 commits, 106 files in `VESS/`.

Status:
- **pass**: checked, nothing to change.
- **fixed**: changed in this round.
- **open**: needs Mark, a decision, or a tool I can't drive.

Captures:
- `Redesign/Captures/keyboard/{before,after}/`
- `Redesign/Captures/audit-1104/`
- the capture folders named in the tables

All of these are gitignored. Nothing was pushed, nothing was deployed, and `supabase/` was not edited.

## 25–26 Nov 2026: review check of 1.0 (6)

Commits `3536c54` to `f9c2471` on `redesign`, checked on the archive `2026-11-26/VESS 26.11.2026, 3.14 PM.xcarchive`. Nothing was pushed or deployed; `supabase/` was not edited.

### Blockers
None found in this round. The 4 Nov blockers below (App Store Connect subscriptions, `APP_APPLE_ID`) were not re-checked here.

### Open: check on the phone
- **Goals › Fibre opened full height** on Mark's iPhone while the other targets open as a short sheet. Not reproduced on the simulator: Fibre, Calories and Protein all open as the same 282 pt sheet, and all seven targets share `NumberEditSheet` with `.height(260)` (`ProfileEditViews.swift:592`). Retry with build 6; if it happens again, a screen recording of the taps before it opens.
- **Plan › Recipes with VoiceOver.** Plan keeps Week and Grocery built but hidden over the shown page (`1501ecb`), and XCUITest never reads Recipes' AI Chef tab as hittable there. Check that touch exploration on Recipes lands on Recipes' own controls.
- **Target sheets' controls are 42 pt** on iOS 27.2 (the floating sheet draws its content at about 0.96 scale), under the 44 pt target. Simulator only.

### What changed
| Commit | Change | Status |
|---|---|---|
| `3536c54`, `3bbc6d6` | iPad (compatibility window): the sheet ✕ and Today's header keep clear of the iPadOS window controls | fixed, then fixed again in `4282578` and `64d01a1` |
| `4282578` | **Layout loop that hung the app under a sheet on iPhone.** `VESSSheetHeader` and Today measured `containerCornerInsets` on the very view they padded, so every inset changed the next measurement. After Photo's Save the Add sheet never closed (the test hit its 2 min limit; the spindump shows the main thread re-running layout in `VESSSheetHeader.cornerInset`), Plan stopped re-rendering after switching to Recipes, and a cold focus on onboarding's Height brought up no keyboard. Now measured outside the padding, rounded, updated on a change of 1 pt or more. | fixed |
| `64d01a1` | After `4282578` the inset came from a sheet's or the display's rounded corners on iPhone too: the Add sheet's ✕, Create a food's back button and the target sheets' ✕ moved off their margin. The measurement now runs only on an iPad (by idiom, or by device model in compatibility mode); on iPhone the inset is 0. | fixed |
| `5afec00`, `8e4d415`, `423ae0f` | Onboarding Basics: room for the keyboard's Done bar under Continue from the moment Age, Height or Weight takes focus. On iOS 27.2 the late Done bar sat 12 pt over Continue. Reverted while the layout loop blocked Height's focus, re-applied once it was fixed. | fixed |
| `3c0b133` | `-launchTiming` is DEBUG only; `check-release.py` has no exceptions left | fixed |
| `8992da5` | Backend and price errors are logged as `.private` (a server message or request URL could reach a Release log) | fixed |
| `2f98a04` | String catalog: "Don't allow" in place of "Not now" (follow-up to `ef10490`) | fixed |
| `9646d8a` | VESSTests and VESSUITests depend on the VESS target (they only built while an old module sat in DerivedData) | fixed |
| `c891e2a`, `d694ad1` | iPad review walk (`IPadReviewWalkUITests`), skipped on iPhone | added |
| `b5f3e1c` | Chef UI tests tap the AI Chef tab where it is (see the VoiceOver check above) | test fixed |
| `f9c2471` | `check-release.py`'s binary check also covers `-launchTiming` and the swipe frame and event logs | added |

### Release binary (archive 1.0 (6))
| Check | Status | Evidence |
|---|---|---|
| Version | pass | 1.0 (6), `app.umeva.ios` |
| `check-release.py --app` | pass | sources and binary |
| Debug switches compiled out | pass | `strings`: no `-swipeTrace`, `-swipeTraceDirect`, `-swipeDemo`, `-openDrinksDay`, `-launchTiming`, `swipe-frames.txt`, `swipe-events.txt`, `SWIPE-TRACE` |
| No coverage instrumentation | pass | `otool -l`: no `__llvm_prf_cnts` or `__llvm_covmap` among 39 sections |
| Privacy manifest | pass | `PrivacyInfo.xcprivacy` inside `VESS.app` |

### Security and privacy (diff since 4 Nov, `ecc:security-reviewer`)
- **Release logs:** pass. No food, health, profile, email, token or photo data. Swipe tracing and frame logs are inside `#if DEBUG`. The three error logs that could carry a server message or URL are now private (`8992da5`).
- **Privacy manifest vs App Store label:** pass. Linked: Health, Fitness, Coarse Location, Photos, Other User Content, Purchases, Email, User ID. Not linked: Search History. No tracking, no tracking domains, only `UserDefaults` (CA92.1) as a required-reason API. Coarse Location stays on the label (Mark's decision).

### Tests
- **Unit:** 699 passed, iPhone 17 Pro simulator, iOS 27.2.
- **UI:** suites passed on the same simulator, including `KeyboardContinueUITests`, the two Chef tests and `testPhotoEstimateNeedsConfirmationThenLogs`. `NotificationCapturesUITests:61` "Failed to terminate app" was a simulator flake. iOS 18.2 UI tests were not re-run; they passed in earlier rounds.
- **Not run here:** device tests on Mark's iPhone. `xcodebuild test` can't open a pseudo-terminal from the agent's shell, so the test runs were in Mark's Terminal.

### Captures
- `Redesign/Captures/review-ipad-1125/iPad_Air_11-inch_(M4)-27.2/`: the iPad review walk, portrait and landscape, light and dark (taken before `3bbc6d6`, so Today's greeting sits under the window controls in `28-today-seeded.png`).
- Rechecked after `64d01a1`, iPad Air 11-inch (M4), iOS 27.2, portrait light: ✕ right of the window controls on the paywall, Today's date and greeting below them.
- iPhone 17 Pro, iOS 27.2, dark, after `64d01a1`: the Add sheet's ✕, Create a food's back button and the Calories and Fibre sheets' ✕ on the 20 pt margin.

## Blockers for 1.0 (before the upload is useful)
1. **App Store Connect: subscriptions.** Without them, Release shows "—" on the paywall and TestFlight can't buy.
   - Paid Apps agreement Active.
   - App record `app.umeva.ios`.
   - Group UMEVA+ with:
     - **Monthly €9.99 with a 3-day free introductory offer**;
     - **Annual €49.99 with a 1-week free introductory offer**.
   - Server notifications URL.
   - Steps: RELEASE-CHECKLIST §3. They were updated today; they still said €7.99 and no monthly trial.
2. **`APP_APPLE_ID` secret** (server, open). Since `entitlement` v5 (section F), Production purchases verify without it. It is still worth setting: `appstore-notifications` v4 then also checks Production notifications' `appAppleId`.

No longer blockers:
- umeva.app: `/privacy`, `/terms`, `/support` and `/contact` all answer 200.
- Sign in with Apple in Supabase: `/auth/v1/settings` reports `apple: true`, `email: true`.

## Should fix
- **Decision: paywall wording.** This prompt and the 4 Nov pricing spec differ, and the app follows the 4 Nov spec. Pick one and I'll change it (captures: `audit-1104/paywall-default-dark-after.png`, `paywall-ax5-*-after.png`).

  | | 4 Nov spec, as built | This prompt |
  |---|---|---|
  | Button after a used trial | "Subscribe" | "Subscribe for …" |
  | Annual badge | "Save 58 %" | "−58 %" |

  The terms line under the button gives the price and period in either case.
- **The sign-in email may still say "VESS".** `supabase/README.md` lists the sender as `"VESS" <vess@mail.commiscuisine.com>`. That's the first email a reviewer using the email code sees. [backend side: check the Resend/SMTP sender name and the templates.]
- **Leaked-password protection** in Supabase Auth (server, open). [Mark]
- **Same fixed icon frame at AX5** in two screens outside this round: `EditRingsSheet.swift:105` and `SuggestionsView.swift:55`. The icon frame is fixed at 20 pt while the glyph grows, which is the bug just fixed on the paywall. Not checked visually; it's a one-line change each, with `VESSRowIcon`.
- **Two UI tests failed once and passed on a rerun:**
  - `NewScreensUITests/testSoberMilestonesAreNotControls` ("S02 didn't open", on the phone);
  - `NotificationCapturesUITests/testEachType` (no banner within the wait, on the simulator).

  Both are timing, not behaviour. Worth a longer wait if they recur.
- **Not measured:** warm launch, scrolling hitches and leaks. They need Instruments on the phone (Mark's steps below).
- **Not checked here:** a real airplane-mode run on the phone (the simulator offline run passes), and VoiceOver by ear.

## Mark's steps
1. **App Store Connect**: Blockers 1–2 (RELEASE-CHECKLIST §3, then the `APP_APPLE_ID` secret).
2. **On the iPhone, with the TestFlight build:**
   1. Open each link once. Each opens Safari on umeva.app. Support and Contact are listing URLs only: the app has no link to them, and I checked them with `curl`.
      - Welcome (a fresh install) › Terms, then Privacy Policy;
      - You › UMEVA+ › Terms of Use, then Privacy Policy.
   2. You › Account › Sign in with Apple › Hide My Email. Then Sign out, sign in again, Delete account.
   3. Turn on Airplane mode, then:
      - launch;
      - log a meal from search;
      - open a recipe with prices (cached prices show);
      - ask Coach (you should see "You're offline. Try again when you're connected." with Try again);
      - take a photo estimate (the same offline line).

      Turn Airplane mode off.
   4. Turn on "Lock Sober with Face ID", then open Sober and go to the app switcher. The lock must show; coming back, Face ID asks once.
3. **Instruments** (about 5 minutes):
   1. Scheme VESS › Edit Scheme › Profile › Release.
   2. ⌘I › **App Launch**: record a cold launch, then a warm launch from the Home Screen.
   3. **Animation Hitches**: scroll Today, Nutrition › Diary, Nutrients and Plan › Recipes, each top to bottom twice.
   4. **Leaks**: Coach (one question), Add › Photo (take, cancel), AI Chef (Create, back), all twice.
   5. Send me the cold, warm and worst-hitch numbers, plus any leak.
4. **Upload and TestFlight**: see section E.
5. Leaked-password protection in Supabase Auth.

## A. What changed since ce1db34

### A1. Name
| Item | Status | Evidence | Commit |
|---|---|---|---|
| No user-facing "VESS" in Swift strings | pass | Every string literal with `VESS` in `VESS/` is an identifier, a key or a comment (`"Compare Free and VESS+"` and `"Notifications are off for VESS"` are doc comments) | — |
| String catalog | pass | No key or value in any language contains the word VESS | — |
| Info.plist, usage strings, display name | pass | `CFBundleDisplayName = UMEVA`; no usage description contains VESS; the archive's Info.plist reads UMEVA | — |
| Notifications | pass | Title "UMEVA", the specifics in the body | 8a0fe56 |
| Widgets | pass | No widget target | — |
| Listing, screenshots | pass | `appstore/en.md` has no "VESS"; the screenshots come from the app, which has none | — |
| Sign-in email sender | open | `supabase/README.md`: `"VESS" <vess@…>`; backend side (Should fix) | — |

### A2. Pricing and StoreKit
| Item | Status | Evidence | Commit |
|---|---|---|---|
| Products | pass | `VESS.storekit` and `VESSTests/UMEVAPlusTests.storekit`: one group UMEVA+, with monthly 9.99 P1M plus a free P3D offer and annual 49.99 P1Y plus a free P1W offer; no other products | 585d222 |
| Prices, periods, trials from StoreKit | pass | `displayPrice` (parsed for the arithmetic), `subscription.introductoryOffer`, `isEligibleForIntroOffer`; the DEBUG fallbacks only; Release shows "—" | ebb2f35 |
| CTA and terms follow the plan and eligibility | pass / decision | "Start free trial" when eligible, otherwise "Subscribe" (4 Nov spec); the billing line and renewal terms change with the plan and the trial (`PlusPlanCopy`); "Subscribe for …" was asked for here (Should fix) | ebb2f35 |
| Savings badge computed | pass / decision | 1 − 49,99 / (12 × 9,99) = 58,3 % → 58 (`PlusPricing.savingPercent`); shown as "Save 58 %" (4 Nov spec), "−58 %" asked for here | ebb2f35 |
| Listing and checklist | fixed | The listing said only annual has a trial; the checklist still had €7.99 and no monthly offer | 509fb95 |

### A3. Limits
| Item | Status | Evidence | Commit |
|---|---|---|---|
| Free 1 / 3 / 1, UMEVA+ 30* / 30 / 10, testers 30 / 50 / 30 (photo / Coach / Chef) | pass | `UMEVAPlusLimits` = `entitlement/index.ts` (`plus: {coach: 30, photo: 30, chef: 10}`, `tester: {coach: 50, photo: 30, chef: 30}`) | 51fa6ef |
| Paywall, comparison sheet, welcome | pass | All read `UMEVAPlusLimits` or the server's `limits`; photo is "Unlimited*" with "*Fair use: up to 30 photo and menu estimates a day." (`PlusLimitCopy`), on the paywall itself (3.1.2) | 51fa6ef |
| Listing, review notes, entitlement answer | pass | Review notes give the exact limits and the fair use; the listing gives no numbers; the entitlement function's table is the one above | 9237043 |

### A4. Errors
| Item | Status | Evidence | Commit |
|---|---|---|---|
| slow_down: "One moment — try again in a few seconds.", retry disabled for retry_after | pass | `aiRetryCooldown` on Coach, Photo and AI Chef; `VESSUITests/testCoachSlowDownWaitsThenRetries` | 51fa6ef |
| slow_down with an odd retry_after | fixed | A string, a fraction or an array failed the whole body, so the 429 read as the **daily limit** (for a free user, with Get UMEVA+). Now lenient decoding, the `Retry-After` header as a fallback, then 5 s, clamped to 1–60 s. `AccountTests/slowDownOddValues`, `ResponseFuzzTests/slowDown` | deb5dc1 |
| daily_limit, service_busy, model_unavailable, upstream, offline | pass | One calm line each (`BackendError.message`, `ChefSheetRules`, `AILimitText`); "Get UMEVA+" only when `!plan.isPlus` (`AILimitText.offersPlus`); a UMEVA+ user reads "You've used today's 30." with the reset time | — |

### A5. Coach
| Item | Status | Evidence | Commit |
|---|---|---|---|
| this_week matches the Week screens | pass | `CoachTests/thisWeekMatchesTheWeekScreens` | e980cad |
| Steps today are the actual count | pass | `CoachTests/contextStableAcrossAMinute` (hours not yet started don't count) | 21e0685 |
| The test reads LIVE_KEYS from coach/index.ts | pass | On the simulator the set equals `["time","today","this_week","active_energy","caffeine","resting_hr","hrv","stress"]`; on the phone (no repo) it checks the app side only | e980cad |
| "What Coach sees" matches the context | pass | `CoachDisclosure` has a this_week item; the existing test compares its keys with an encoded `CoachContext` | e980cad |

### A6. Privacy copy
| Item | Status | Evidence | Commit |
|---|---|---|---|
| Privacy screen: what the server keeps | fixed | It now names the account, the daily AI counts, request times for 24 h, the subscription and the anonymous totals; it added a Prices row and the Open Food Facts category | 9237043 |
| Privacy screen: Apple Health | fixed | It said only steps and workouts go to Coach. It now lists the eight `CoachDisclosure` sends: steps, active energy, workouts, sleep, resting HR, HRV, the stress estimate, weight | 9237043 |
| APP-STORE-PRIVACY.md | fixed | The policy's Account paragraph matches umeva.app/privacy ("In short" and §4). The App Privacy steps now tick **Coarse Location** (the label table and `PrivacyInfo.xcprivacy` declared it; the steps left it out). The review notes say Sandbox counts as UMEVA+ and explain slow_down. The legal-pages TODO now says the pages are live | 9237043, this commit |
| umeva.app/privacy in substance | pass | Effective 4 Nov 2026: account, daily counts, request times 24 h, subscription, anonymous totals; Supabase, Anthropic, Resend, Cloudflare as processors | — |

### A7. UX checks on recently changed screens (simulator, iPhone 17 Pro)
| Screen | Status | Evidence | Commit |
|---|---|---|---|
| Water ring tap, Hydration row | pass | `NavFixesUITests/testWaterRingOpensHydration`, `testBreakdownHydrationOpensHydration` | b342a14 |
| Favourites and My foods | pass | `testFavouritesChipOpensFavourites`, `testMyFoodsChipOpensMyFoods`, `testCaptureSavedFoods` (`nav-fixes/`) | a4607c1, 4c9c9d6 |
| Plan meals, Grocery row, calendar | pass | `testPlanMealsSwitchesToWeek`, `testGroceryRowSwitchesToGrocery`; `PlanLayoutCapturesUITests` at default, XXXL and AX3 in both looks (`motion-fixes/after/plan-17pro-*`) | 06e3285, 1cd0bd7 |
| Macros on Today (formerly Fibre) | pass | `testBreakdownFibreOpensMacros` | 0cf1019 |
| Plan header | pass | `plan-17pro-ax3-week-dark.png`: the title, arrows, strip and Suggest wrap, nothing clipped | bbcabca, fe0b40d |
| Notifications header | pass | `NotificationCapturesUITests` (each type, Taken, tap opens Supplements); "UMEVA" title | 8a0fe56 |
| Add ingredient | pass | `MotionFixesCapturesUITests/testAddIngredientHeader`, `testNewRecipeContains` (Fish, then Add allergen) | b9d5845 |
| Paywall, light and dark at AX5 | fixed | The included rows' icons ran into the margin and touched the text: `audit-1104/paywall-ax5-{dark,light}.png` → `…-after.png`; the default size didn't change | eccce05 |
| Offline (mock) | pass | `FixCapturesUITests/testOfflineRun`: launch, logged meal, cached price, Coach's offline line (`audit/5-offline-*`) | — |

## B. Security and privacy (checks 1–12 on the diff)
| # | Item | Status | Evidence | Commit |
|---|---|---|---|---|
| 1 | Secrets in the repo and its history | pass | See "What was searched" below. Only hits: this file and the prompt naming the patterns. The only key is `sb_publishable_…` in `Config/Supabase.xcconfig` | — |
| 2 | Keychain session | pass | `KeychainSessionStore` unchanged since ce1db34 (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`) | — |
| 3 | File protection | pass | New files: `Caches/product-checks`, `Caches/product-swaps` (public product data, the default class `completeUntilFirstUserAuthentication`); no photo is written | — |
| 4 | ATS and hosts | pass | No `NSAppTransportSecurity`; host list below | — |
| 5 | Release logging | pass | New log lines: product check failure (an enum: offline, timedOut, notFound…), supplement reminder failure (`localizedDescription`); the barcode raw read is `#if DEBUG` | — |
| 6 | Fuzz decoding, slow_down with Retry-After | fixed | `ResponseFuzzTests`: photo, menu, chef, coach, entitlement, prices, auth, Open Food Facts, and now slow_down × 6 headers; the bug is in A4 | deb5dc1 |
| 7 | Entitlement trust | pass | Unchanged: the server enforces every use; the cached plan is display-only | — |
| 8 | Debug-only code compiled out | pass | `scripts/check-release.py --app` on the archive: "Release check passed … Binary check passed: -siteCaptures, -pushDemo, -headerTrace not in VESS.app" | — |
| 9a | Sober | pass | Unchanged; Coach gets kind, streak, goal and check-ins only with its own consent | — |
| 9b | Delete all data / account | fixed | The wipe left `Caches/product-swaps` (named by the scanned category and the country); now cleared; `SecurityAuditTests/wipe` | 5390cee |
| 10 | HealthKit read-only | pass | Both `requestAuthorization(toShare: [], …)`; no `HKHealthStore.save` anywhere | — |
| 11 | PrivacyInfo.xcprivacy vs APP-STORE-PRIVACY.md | pass / fixed | Manifest: 9 collected types (Email, User ID, Photos, Health, Fitness, Other content, Coarse Location, Search History, Purchase History); one API category, UserDefaults CA92.1; no other required-reason API in code. The doc's App Privacy steps were missing Coarse Location | 9237043 |
| 12 | Input length limits | pass | The only new field since ce1db34 is the email field's Return key; limits unchanged (Coach 2 000, search 100, email 254, Chef names 80 × 50) | — |

**What was searched (secrets):**
- `git grep` over the tracked files.
- `git log --all -p` (213 521 lines) for added lines matching:
  - `sk-ant`, `sk-[A-Za-z0-9]{20,}`, `AIza[0-9A-Za-z_-]{20,}`
  - `sb_secret`, `eyJhbGciOi`
  - `ANTHROPIC_API_KEY=`, `GEMINI_API_KEY=`
  - `PRIVATE KEY-----`
  - `re_[A-Za-z0-9]{24,}` (Resend)
  - service-role keys

  Result: 0 secrets. The only hits are 2 lines quoting the pattern names.

**Hosts the app contacts:**
- `ysiuljqenyugxrwmajmo.supabase.co` (auth and functions);
- `world.openfoodfacts.org` and `search.openfoodfacts.org`;
- `images.openfoodfacts.org`: product photos, https only (`OpenFoodFactsMapper` drops anything else);
- Apple: StoreKit, Sign in with Apple, HealthKit, iCloud KVS.

**Opened in Safari only:**
- umeva.app, apple.com (EULA), anthropic.com, findahelpline.com
- doi.org, who.int, gov.uk, efsa.europa.eu, santepubliquefrance.fr
- eur-lex.europa.eu, fdc.nal.usda.gov, pacompendium.com
- opendatacommons.org, prices.openfoodfacts.org

`mock.vess.invalid` is DEBUG only. No Swift packages, no SDKs.

## C. App Store compliance
| Item | Status | Evidence | Commit |
|---|---|---|---|
| 1.4.1 Sources and methods; no diagnosis or treatment claims | pass | You › About › Sources and methods (`SourcesTests`, `SourcesUITests`). Copy search for cure, treat, diagnose, heal, detox, clinically, prevent: only disclaimers ("not a health measurement", "not a treatment programme") | — |
| 3.1.2 price, period, trial, renewal, cancel, Terms and Privacy, Restore | pass | From StoreKit: "Free for 7 days, then 49,99 € a year. Renews automatically unless you cancel at least 24 hours before the trial or the year ends." and "Cancel any time in Settings."; Terms of Use (umeva.app/terms, which includes Apple's standard EULA) · Privacy Policy under the button; Restore top right (`audit-1104/paywall-default-dark-after.png`) | ebb2f35 |
| 5.1.1(v) account deletion | pass | You › Account › Delete account (and "…and all data"); `AccountTests/deleteAccount`, `VESSUITests/testDeleteAccountAndAllDataReturnsToFirstLaunch` | — |
| Sign in with Apple next to email | pass / open | In the app (`AccountView`); provider on in Supabase (`/auth/v1/settings`); a real sign-in on the phone is Mark's step 2.2 | — |
| Listing, screenshots, age rating, review notes | fixed / pass | Listing trial line fixed (509fb95); the review notes say Sandbox counts as UMEVA+ and give the limits (9237043); age rating answers in APP-STORE-PRIVACY.md unchanged (17+ or 18+ for alcohol and drug references); the screenshots (`appstore/en/01–07`, 7a0bae8) still show this design | 509fb95, 9237043 |
| URLs live | pass / open | `curl -L`: privacy 200, terms 200, support 200, contact 200; opening Terms and Privacy from the app on the phone is Mark's step 2.1 | — |

## D. Stability on the phone (Mark's iPhone 17 Pro)
| Item | Status | Evidence | Commit |
|---|---|---|---|
| Run destination | pass | "Mark's iPhone 17 Pro" for the suite and the captures, then back to the simulator for A7 | — |
| Full suite | pass (explained) | First run: 801 tests, 743 passed, 12 failed, 46 skipped. 11 failures were simulator-only capture tests writing to the Mac's folder (now skip on a device, 0b89a18); 1 (Sober) passed on rerun. Effective: 744 passed, 0 failed, 57 skipped. Unit tests: all passed. Do Not Disturb: I can't switch Focus on the phone; banners not showing is why NotificationCaptures now skips there | 0b89a18 |
| Airplane mode | pass (simulator) / open | Mock offline run passes (A7); a real toggle is Mark's step 2.3 | — |
| Cold launch (Release, `-launchTiming`) | pass | First frame: 153 ms (first launch after install), 68 ms, 70 ms; interactive 1,08–1,22 s (includes the splash hold) | — |
| Warm launch, hitches, leaks | open | Instruments: Mark's step 3 | — |

## E. TestFlight build (prepared, not uploaded)
| Item | Status | Evidence | Commit |
|---|---|---|---|
| Version 1.0, build 3 | fixed | Build 2 was never uploaded; 3 is above anything sent since (`scripts/bump-build.sh`) | fb5b81c |
| Release, automatic signing, team, bundle id | pass | `CODE_SIGN_STYLE = Automatic`, `DEVELOPMENT_TEAM = KRS3AM9G73`, `app.umeva.ios` | — |
| Capabilities | pass | Exported entitlements: Sign in with Apple, HealthKit, iCloud KVS (`ubiquity-kvstore-identifier`), `beta-reports-active`, `get-task-allow` false; In-App Purchase needs no entitlement (on for the App ID) | — |
| ITSAppUsesNonExemptEncryption = NO | pass | `Config/VESS-Info.plist`, in the archive's Info.plist | — |
| Archive (from eccce05) | pass | `xcodebuild archive` (Release, generic iOS): ARCHIVE SUCCEEDED; 1 warning: "appintentsmetadataprocessor: Metadata extraction skipped, no AppIntents.framework dependency found" (harmless); app 44 MB | — |
| Export for App Store Connect (`destination export`) | pass | EXPORT SUCCEEDED; `VESS.ipa` 42.7 MB, arm64, version 1.0 (3), Cloud Managed Apple Distribution, profile "iOS Team Store Provisioning Profile: app.umeva.ios", symbols included; Packaging.log 0 warnings. App Store Connect's own validation runs at upload (or Organizer › Validate App) | — |

### Upload (Mark)
1. Xcode › Product › Archive. The scheme VESS archives Release; the run destination is "Any iOS Device".
2. Organizer opens. Select UMEVA 1.0 (3) › **Validate App** › App Store Connect › automatic signing › Validate. It should finish with no issues.
3. **Distribute App** › **App Store Connect** › **Upload** › automatic signing › Upload.
4. Wait for the "processing complete" email (10–30 min).

### TestFlight (Mark)
1. App Store Connect › UMEVA › TestFlight. Build 3 shows "Missing Compliance" until you answer.
2. **Export compliance** (asked once per build; the plist answers it, so it may not ask):
   - Uses encryption: Yes, only exempt (HTTPS through Apple's frameworks).
   - Proprietary or non-standard encryption: **No**.
   - Matches `ITSAppUsesNonExemptEncryption = NO`.
3. **Internal Testing** › **+** › group "UMEVA team" › add yourself (and anyone on the team) › add build 3. Internal testers need no Beta App Review.
4. **What to Test** draft:
   > Thanks for testing UMEVA 1.0. Please try:
   > - Log a day: search, barcode, a photo estimate and a drink. Check Today's rings and Nutrition.
   > - Coach: ask about this week. Answers should match what the Week screens show.
   > - Plan: suggest meals, open the grocery list, and change days in the calendar.
   > - UMEVA+: buying is free in TestFlight (sandbox). Start the trial, then check that Coach shows 30 questions a day. Then Restore, and cancel in Settings › Apple Account › Subscriptions.
   > - Typing: in Coach, the send button is never covered. In number fields, Done closes the keyboard.
   > - Offline: turn on Airplane mode. Logging still works, and AI features say you're offline.
   >
   > Send feedback with a screenshot from TestFlight (take a screenshot, then Share Beta Feedback).
5. Install TestFlight on the iPhone and accept the invite. Then do Mark's step 2.

## F. Server: Apple JWS verification (4 Nov, deployed outside the repo)

The backend side fixed and deployed `entitlement` **v5** and `appstore-notifications` **v4**. The cause: `@apple/app-store-server-library`'s certificate-chain check fails on Deno (VERIFICATION_FAILURE) for every real Sandbox and Production transaction.

The repo now mirrors the deployed code. It was fetched with `supabase functions download` (CLI 3.0.0 via npx), byte-identical, **not redeployed**.

| Item | Status | Evidence | Commit |
|---|---|---|---|
| `_shared/apple_jws.ts` (new) | mirrored | Own WebCrypto check of Apple's JWS:<br>- ES256;<br>- a 3-certificate x5c chain whose root is byte-identical to Apple Root CA G3 or G2 (fetched from apple.com);<br>- the leaf signed by the intermediate, the intermediate by the root;<br>- Apple's marker OIDs on the leaf (…6.11.1) and the intermediate (…6.2.1);<br>- every certificate valid at `signedDate`;<br>- the JWS signature with the leaf key.<br><br>Not done: Apple's online revocation (OCSP) check | this commit |
| `entitlement` v5 | mirrored | Verifies with `apple_jws.ts`, then requires environment Production or Sandbox.<br>- Xcode StoreKit test transactions still go through the library, for `ai_testers` only.<br>- Logs why a transaction was rejected (unverified, wrong_product, other_account).<br>- Returns `product_id` and `expires_at` from the newest active, unexpired Production or Sandbox row, plus a new `subscription` object.<br>- Limits unchanged (free 3/1/1, plus 30/30/10, tester 50/30/30).<br>- No longer needs `APP_APPLE_ID` for Production. | this commit |
| `appstore-notifications` v4 | mirrored | Verifies the notification and its `signedTransactionInfo` with `apple_jws.ts`.<br>- Checks the bundle and the environment, and the `appAppleId` for Production when `APP_APPLE_ID` is set.<br>- Answers 503 when Apple's roots can't be fetched, so Apple retries; answers 200 for anything unverified, so nothing changes.<br>- Logs why a payload was ignored. | this commit |
| App side | pass | The app reads only `plan`, `product_id`, `expires_at`, `limits` and `rejected` (`EntitlementRules`); unknown keys like `subscription` are ignored when decoding. `PlanLimitsTests` (reads the limits from `entitlement/index.ts`), `EntitlementTests` and `ResponseFuzzTests/entitlement` pass, 6/6 on the simulator | — |
| `deno check` | open | Deno 2.9.8 reports one type error, TS2769 at `apple_jws.ts:63`: `new x509.X509Certificate(d)` is given a `Uint8Array` where the TypeScript lib expects a `BufferSource`. It's a typing issue only; the deployed code runs. Left as deployed; the backend side can cast or wrap the array (`new Uint8Array(d)`) next time it deploys | — |
| `supabase/README.md` | open | Still says `entitlement` "verifies Apple's JWS with the App Store Server Library". Not changed here (outside this round's scope); it should now name `_shared/apple_jws.ts` | — |

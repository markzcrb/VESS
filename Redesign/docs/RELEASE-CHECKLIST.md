# UMEVA 1.0 release checklist

Everything that needs Mark is marked **[Mark]**, with the exact clicks. Status: ☐ to do · ☑ done · ⏸ waiting on something else · — not applicable. The code side is in git on `redesign` (see the commit next to each step). Brief: `UMEVA-release-prep-prompt.md`.

**State on 2026-11-15** (App Store Connect figures from Mark; the repo and umeva.app checked here):
**1.0 (4) is Waiting for Review** together with both subscriptions. Build **5** (minimum iOS 18, `8db146a`) is in TestFlight only — the compat work in `6a10a7a`, `05e7579`, `e776cee` and the iOS 18 minimum are **not** in the build under review. App Apple ID **6830721849**.

**Plan:** 1.0 (4) stays in review as it is. Build 5 ships as **1.0.1** right after 1.0 is approved. If 1.0 (4) is rejected, build 5 goes instead. Nothing on the version page is to be changed meanwhile.

## 1. Signing and capabilities
- ☑ Team KRS3AM9G73 ("Mark Gerasimov", Individual) is now the paid Developer Program team; the project already used it, so the ID didn't change. Automatic signing. Bundle IDs `app.umeva.ios` and `app.umeva.ios.tests` (47b0865).
- ☑ Entitlements: HealthKit, Sign in with Apple, iCloud key-value storage (`KRS3AM9G73.app.umeva.ios`). In-App Purchase needs no entitlement. Xcode's automatic signing registered them on the App ID (a Release build with `-allowProvisioningUpdates` is signed with all three and runs on the iPhone).
- ☑ `VESS_APPLE_SIGN_IN = YES` and `VESS_ICLOUD_PROFILE = YES` (`Config/Supabase.xcconfig`).
- ☑ `ITSAppUsesNonExemptEncryption = NO` in `Config/VESS-Info.plist`, so no export question per build.
- ☑ **[Mark] Export compliance:** never asked. `ITSAppUsesNonExemptEncryption = NO` answers it per build; build 5 reached TestFlight and 1.0 (4) entered review without the question. The answer, if it ever appears (App Store Connect › Apps › UMEVA › TestFlight › the build › Manage, or the version page › Build › Encryption): "Does your app use encryption?" **Yes** → "Does your app qualify for any of the exemptions…?" **Yes: it only uses standard encryption (HTTPS/TLS through Apple's URLSession, Keychain) and no proprietary or non-standard encryption.** No documentation upload is needed. (UMEVA uses only Apple's HTTPS to Supabase, Open Food Facts and the App Store, and the Keychain for the session.)
- ☑ Version 1.0, build **5** (8db146a), minimum iOS 18 (8779d7f). Builds 3 (fb5b81c), 4 (f252d63, the one in review) and 5 were uploaded. Before every upload: `scripts/bump-build.sh`, then commit the project file.
- ☑ Release honours no test launch arguments (demo data, captures, camera tests, `-launchTiming`). `scripts/check-release.py` fails if any launch argument or DEBUG-only screen is outside `#if DEBUG`; run it before every archive.

## 2. Sign in with Apple
- ☑ Code: native Sign in with Apple (nonce, SHA-256 to Apple, raw to GoTrue) → `grant_type=id_token`, provider `apple` (AccountTests/appleSignIn). Email code stays as the second option.
- ☑ **[Mark] Supabase:** done — `/auth/v1/settings` reports `apple: true, email: true` (RELEASE-AUDIT.md, 4 Nov). The clicks were: supabase.com › project `ysiuljqenyugxrwmajmo` › **Authentication** › **Sign In / Providers** › **Apple** › switch **Enable Sign in with Apple** on › **Client IDs:** `app.umeva.ios` › leave Secret Key empty (only web sign-in needs it) › **Save**.
- ☐ **[Mark] On the iPhone** (no longer waiting: the provider is on) (install the Release build from Xcode with the scheme set to Release, or a TestFlight build): You › Account › **Sign in with Apple** › choose **Hide My Email** › Face ID → "Signed in" with a `privaterelay.appleid.com` address. Then **Sign out** › **Sign in with Apple** again (same account comes back) › **Delete account** › **Delete account** in the dialog → signed out. Tell me the result of each; I check the server side.

## 3. Subscriptions in App Store Connect
Do these in order; subscriptions can't be sold before 3.1 is active.

1. ☑ **[Mark] Agreements, tax and banking:** done (Paid Apps active — the subscriptions were accepted for review). Was: appstoreconnect.apple.com › **Business** › **Agreements** › **Paid Apps** › **View and Agree to Terms** › agree. Then on the same page › **Bank Accounts** › **Add** (IBAN of the account for payouts) and **Tax Forms** › **Set Up** › the **U.S. Form W-8BEN** (as an individual outside the US; claim the treaty rate for your country of residence). The Paid Apps status must read **Active** (can take a day).
2. ☑ **[Mark] App record:** done — `app.umeva.ios`, Apple ID **6830721849**. Was: **Apps** › **+** › **New App** › Platforms **iOS** › Name **UMEVA** (if it's taken: **UMEVA: Food & Recovery**) › Primary Language **English (U.K.)** › Bundle ID **app.umeva.ios** › SKU **umeva-ios** › User Access **Full Access** › **Create**.
3. ☑ **[Mark] Subscription group:** done — group **UMEVA+** with `app.umeva.ios.plus.monthly` and `app.umeva.ios.plus.annual`, both submitted with 1.0. Was: the app › **Monetization** › **Subscriptions** › **Subscription Groups** › **Create** › Reference Name **UMEVA+** › **Create**. In the group › **Localization** › **Create** › English (U.K.): Subscription Group Display Name **UMEVA+**, App Name Display Options **Use Custom Name** off.
   - **Create** (subscription) › Reference Name **UMEVA+ Monthly** › Product ID **app.umeva.ios.plus.monthly** › **Create** › Subscription Duration **1 Month** › **Subscription Prices** › **Add Subscription Price** › country **Austria** (or Germany), price **€9.99** (1.0; **€6.99** from 1.1, see the step below) › **Next** (let Apple set the other countries) › **Confirm**. **Localization** › English (U.K.): Display Name **UMEVA+ Monthly**, Description **All of UMEVA+, billed monthly.** **Review Information:** a screenshot of the UMEVA+ screen (I'll capture it, `Redesign/Captures/appstore/en/review-paywall.png`) and the note "More Coach, photo estimate and AI Chef uses per day; see the App Review notes." Then **Subscription Prices** › **+** next to Introductory Offers › **Create Introductory Offer** › all countries › Start date today, no end date › Type **Free** › Duration **3 days** › **Confirm**.
   - **Create** › Reference Name **UMEVA+ Annual** › Product ID **app.umeva.ios.plus.annual** › Duration **1 Year** › price **€49.99** (1.0; **€39.99** from 1.1) the same way › Localization: **UMEVA+ Annual**, **All of UMEVA+, billed once a year.** › Review Information as above. Then **Subscription Prices** › **+** next to Introductory Offers › **Create Introductory Offer** › all countries › Start date today, no end date › Type **Free** › Duration **1 week** › **Confirm**.
   - Both products are now **Waiting for Review**, submitted together with 1.0 (4).
4. ☑ **[Mark] Server notifications:** done — Production and Sandbox URLs both `https://ysiuljqenyugxrwmajmo.supabase.co/functions/v1/appstore-notifications`, Version 2. Was: the app › **App Information** › **App Store Server Notifications** › **Production Server URL** › Edit › `https://ysiuljqenyugxrwmajmo.supabase.co/functions/v1/appstore-notifications` › Version **2** › Save; **Sandbox Server URL** › the same URL › Version **2** › Save.
5. ☐ **[Mark] `APP_APPLE_ID` on the server.** The number is known: **6830721849** (App Information › General Information › Apple ID). Only the secret is left, and I can't read or set it from here (no Supabase CLI on this Mac, and the MCP connector has no secrets tool):
   `npx supabase login`, then `npx supabase secrets list --project-ref ysiuljqenyugxrwmajmo`; if `APP_APPLE_ID` is missing, `npx supabase secrets set APP_APPLE_ID=6830721849 --project-ref ysiuljqenyugxrwmajmo`. Not a blocker — since `entitlement` v5 Production purchases verify without it; with it, `appstore-notifications` v4 also checks Production notifications' `appAppleId`.
6. — **Sandbox tester: not needed.** TestFlight builds buy through sandbox with the normal Apple ID, and Xcode uses the StoreKit configuration file. A separate Sandbox test account would only be needed for a sandbox purchase outside TestFlight; the original steps were: **Users and Access** › **Sandbox** › **Test Accounts** › **+** › a new email address you control (not your Apple Account), country **Austria**, password › **Create**. On the iPhone: **Settings** › **Developer** › **Sandbox Apple Account** › **Sign In** with it (Developer only appears with Developer Mode on, which Xcode already turned on).
7. ☑ **[Mark] Sandbox purchase run:** done — checked through TestFlight and Xcode (sandbox purchases with the normal Apple ID, no separate tester account). What was covered:
   - You › Account › sign in (Sign in with Apple) › You › **UMEVA+** › **Start free trial** › confirm with the Sandbox account → the screen shows **Active**.
   - The server counts **Production** and **Sandbox** subscriptions as UMEVA+ (App Review buys in Sandbox), so `entitlement` answers `plus` with 30 / 30 / 10 (or `tester` for accounts in `ai_testers`, which takes precedence). Tell me; I check the `subscriptions` row and the answer.
   - Delete the app, install again, sign in › You › UMEVA+ › **Restore** → Active again.
   - **Settings** › **Developer** › **Sandbox Apple Account** › **Manage** › cancel UMEVA+ Annual. Sandbox time runs fast (a week ≈ 3 minutes, a year ≈ 1 hour); after it ends, reopen UMEVA → Free, 3 / 1 / 1.
- ☐ **[Mark] 1.1 prices (decided 15 Dec 2026):** App Store Connect › the app › **Monetization** › **Subscriptions** › **UMEVA+** › **UMEVA+ Monthly** › **Subscription Prices** › **+** › **Plan a Price Change** › country **Austria** (or Germany), price **€6.99** › start date: the day 1.1 goes live › **Next** › let Apple set the other countries › **Confirm**. Same for **UMEVA+ Annual** at **€39.99**. A price decrease applies to existing subscribers automatically; trials stay as they are. The app reads the new prices from StoreKit; nothing to change in code.
- ☑ Code (1.1): `VESS.storekit` and `VESSTests/UMEVAPlusTests.storekit` at €6.99 / €39.99, same product IDs and trials. The annual badge is computed from StoreKit (52 %); nothing in the app hard-codes a price or a saving outside DEBUG fallbacks.
- ☑ Code: `VESS.storekit` and `VESSTests/UMEVAPlusTests.storekit` have exactly these two products, prices and the free trials (monthly 3 days, annual 1 week), named UMEVA+ (3435743, 585d222). The paywall shows StoreKit's `displayPrice` only; Release shows "—" rather than any price that isn't the App Store's.

## 4. Legal, privacy and review information
- ☑ **[Mark] Domain:** done — `umeva.app`, and `/`, `/privacy`, `/terms`, `/support`, `/contact` all answer 200 (checked 15 Nov). Was: buy **umeva.app** (any registrar; .app needs HTTPS, which the hosting the backend side sets up provides). Tell the backend side; it publishes `/privacy`, `/terms` and `/support`. The app already links `https://umeva.app/privacy` and `/terms` (`LegalLinks`), and the paywall uses Apple's standard EULA for Terms of Use.
- ☑ **[Mark] App Privacy questionnaire:** filled. Was: the app › **App Privacy** › exact answers, screen by screen, in `APP-STORE-PRIVACY.md` › "App Store Connect, screen by screen". Then **Privacy Policy URL:** `https://umeva.app/privacy` (once it's live).
- ☑ **[Mark] Age rating:** filled. Was: the app › **App Information** › **Age Rating** › **Edit** › answers in `APP-STORE-PRIVACY.md` › "Age rating answers".
- ☑ **[Mark] Review information:** filled. Was: the version page › **App Review Information**: Sign-in required **No** (the app works without an account; AI features use Sign in with Apple, which reviewers can use); Contact: your name, phone, email; **Notes:** paste "Review notes" from `APP-STORE-PRIVACY.md`.
- ☑ **[Mark] URLs and copyright:** filled. Was: version page › **Support URL** `https://umeva.app/support`, **Marketing URL** `https://umeva.app` (optional); **Copyright** `© 2026 ` + your legal name (or company).

- — **Leaked-password protection: not applicable.** UMEVA has no passwords — sign-in is an email one-time code or Sign in with Apple, so there is nothing for the leaked-password check to protect. (RELEASE-AUDIT.md, 4 Nov, listed it as open; it does not apply.)

## 5. App Store listing (English)
- ☑ Listing text: `Redesign/docs/appstore/en.md` (name, subtitle, keywords, promotional text, description).
- ☑ Screenshots, light mode: `Redesign/Captures/appstore/en/` (7 files), accepted by App Store Connect.
- ☑ **[Mark]** Pasted the text and uploaded the screenshots on the version page › English (U.K.).

## 6. Localisation, wave 1
- ⏸ Waiting for Mark's approval of the glossary (`UMEVA-localization-prompt.md`, step 0). Then de, fr, es, it, ru, uk: app strings, subscription display names and the listing.

## 7. Final checks and upload
- ☐ Full VESSTests and UI suite on the iPhone (Do Not Disturb on): 0 failures or each explained.
- ☐ **[Mark]** Fresh-install run on the iPhone as one screen recording (Control Centre › Screen Recording): onboarding, Health permission, Sign in with Apple, a photo estimate, Coach, AI Chef, Sober, a Sandbox purchase, Restore, Delete account.
- ☐ VoiceOver and AX5: onboarding, Today, Add, the paywall.
- ☐ Offline: airplane mode; logging works, AI features show the offline message.
- ☐ **[Mark] Deploy food-photo** (polish round Wave 3, 9dc4c64: the estimate note is asked to be short and trimmed at a sentence end). In Terminal from the repo: `supabase functions deploy food-photo`. Safe in either order with the app build; until then the server still cuts the note at 200 characters.
- ☐ **[Mark] Deploy receipt-scan and update the privacy policy** (polish round Wave 5, Pantry › Scan receipt). In Terminal from the repo: `supabase functions deploy receipt-scan` (no migration: it uses the `photo` daily limit). Deploy before the build with Scan receipt reaches testers; until then the button shows "Something went wrong". Then update https://umeva.app/privacy and the App Store privacy label's Photos description as listed in `APP-STORE-PRIVACY.md` › Receipt scanning. Also: confirm in Supabase › Edge Functions › Secrets that `AI_PROVIDER` is unset or `anthropic` (receipts go to Gemini only when it's exactly `gemini`); publish the updated policy before the build reaches testers; re-run `python3 scripts/check-release.py` after a fresh Release build.
- ☐ Instruments: cold launch < 400 ms to first frame; no hitches scrolling Today.
- ☑ **[Mark] Archive and upload:** done for builds 3, 4 and 5. Was: `scripts/check-release.py` and `scripts/bump-build.sh` first. In Xcode: run destination **Any iOS Device (arm64)** › **Product** › **Archive** › Organizer › **Distribute App** › **App Store Connect** › **Upload** › keep the defaults (automatic signing, upload symbols) › **Upload**. Or create an App Store Connect API key (Users and Access › **Integrations** › **App Store Connect API** › **+**, role **App Manager**), give me the Key ID, Issuer ID and the .p8 file, and I upload with `xcodebuild`.
- ☑ **[Mark] TestFlight and submission:** build 5 is in TestFlight (groups **Team** and **Friends**) and 1.0 (4) was submitted — **Waiting for Review**.
- **Next version (decided, no action on the version page):** 1.0 (4) stays in review. Build 5 — minimum iOS 18 (8779d7f) and the iOS 26/27 compat fixes (6a10a7a, 05e7579, e776cee) — ships as **1.0.1** once 1.0 is approved, and replaces 4 only if 1.0 (4) is rejected.

## 8. Release fixes round (2026-11-01)

Fixes from Mark's 2026-11-01 review. `scripts/check-release.py` passed before the archive. Everything marked "simulator" was checked on the iPhone 18 Pro simulator (iOS 27) in light, dark and AX5 unless it says otherwise.

### Done

| Item | Commit | How it was checked |
|---|---|---|
| New app icons (Light, Dark, Tinted), 1024×1024 RGB, no alpha | 63dbc1a | `sips`; compiled renditions in Assets.car; home screen with the Default, Dark and Tinted icon styles (simulator) |
| Coach's sugar row and the product check cite WHO 2015 from one shared citation | e9937a9 | SourcesTests |
| Email code can't be sent (/otp 5xx): calm message, retry, no code step | ba64c4a | Unit test; simulator with `-aiMockScenario otpFails` |
| Open Food Facts: local names, barcode forms, water and juice as drinks, drinks in ml | af45e58 | Real requests from the Mac; fixture tests |
| Product check UI fixes | c012b6a | Before/after captures, `Redesign/Captures/product-check-ui/` |
| Screens pushed in sheets are opaque | a51d731 | Simulator frame mid-push |
| Food detail: price slot reserved, no jump | ef31aef | Simulator |
| Photo: Meal / Menu / Barcode switch without shifting text | a0a523a | Simulator |
| Reduce Motion in the last three ungated animations | c89c750 | Code audit of every animation |
| Open Food Facts User-Agent with the contact URL | f375f8c | Unit test |
| Zero compiler warnings in Release | 3e094e5 | Release build |
| Release binary has no launch flags, demo data, mock tokens or debug UI | 3e094e5 | `strings` on the Release binary |
| Build 2, archived and exported for App Store Connect locally (42 MB IPA, App Store signing, entitlements: Sign in with Apple, HealthKit, iCloud KVS; no packaging errors); not uploaded | 7634ac1 | `scripts/check-release.py`, `xcodebuild archive` and `-exportArchive` (destination export) |
| Privacy manifest and APP-STORE-PRIVACY.md match | 7634ac1 | Read against the code |
| Unit tests | — | VESSTests 592/592 on the simulator |
| `PlusStoreKitTests/askToBuy` | — | 10/10 when run alone; it failed once inside a full run (shared StoreKit test session) |
| Product check UI tests | — | ProductCheckUITests 4/4 on the simulator |

### Needs Mark's iPhone

1. **Release build on the phone.** Select "Mark's iPhone 17 Pro" and the Release configuration, then Run.
2. **Icons.** Home screen with the Default, Dark and Tinted icon styles (long-press › Edit › Customize).
3. **Sign in with email** once the Resend key is fixed. A code should arrive and sign in. While it's broken, check that the calm message shows and Sign in with Apple works.
4. **Drinks by barcode.**
   - Scan a can of Coca-Cola (5449000000996) and two Slovak or Czech drinks, through each entry point: Photo › Barcode, Food search's barcode button, and Plan › Grocery › Scan to check.
   - Log it should land in Hydration in ml, not as food.
   - Send me the barcodes that still aren't found.
5. **Transitions.**
   - Add › Create a food, and food search › a food: push, then swipe back slowly. Nothing should show through.
   - Photo: switch Meal / Menu / Barcode while the camera runs. The preview should fade, not pop.
6. **Food detail** (Tiramisu or any product with a price): no grey bars flashing, no jump under the serving control.
7. **Instruments, Animation Hitches** (the simulator can't record it).
   - In Xcode: Product › Profile with the Release scheme on the phone, and choose Animation Hitches.
   - Record while scrolling Today and Food search for 20 s each.
   - Send me the hitch count and the longest hitch.
8. **VoiceOver** on the product check: the For you conflict is read first.
9. **Larger Text at the largest size:** C03 (How the score works) and the Sign in screen.
10. **Validate the archive** (Xcode › Organizer › Validate App). It needs your App Store Connect sign-in; I only archived locally and did not upload.

### Open

- The Drinks tab in Add has no barcode entry (reported, not added).
- Apple's Sign in button kept the light style when I switched to dark while the screen was open. Check it on a fresh launch on the phone.

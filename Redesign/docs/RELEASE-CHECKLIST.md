# UMEVA 1.0 release checklist

Everything that needs Mark is marked **[Mark]**, with the exact clicks. Status: ☐ to do · ☑ done · ⏸ waiting on something else. The code side is in git on `redesign` (see the commit next to each step). Brief: `UMEVA-release-prep-prompt.md`.

## 1. Signing and capabilities
- ☑ Team KRS3AM9G73 ("Mark Gerasimov", Individual) is now the paid Developer Program team; the project already used it, so the ID didn't change. Automatic signing. Bundle IDs `app.umeva.ios` and `app.umeva.ios.tests` (47b0865).
- ☑ Entitlements: HealthKit, Sign in with Apple, iCloud key-value storage (`KRS3AM9G73.app.umeva.ios`). In-App Purchase needs no entitlement. Xcode's automatic signing registered them on the App ID (a Release build with `-allowProvisioningUpdates` is signed with all three and runs on the iPhone).
- ☑ `VESS_APPLE_SIGN_IN = YES` and `VESS_ICLOUD_PROFILE = YES` (`Config/Supabase.xcconfig`).
- ☑ `ITSAppUsesNonExemptEncryption = NO` in `Config/VESS-Info.plist`, so no export question per build.
- ☐ **[Mark] Export compliance answer**, if App Store Connect still asks (App Store Connect › Apps › UMEVA › TestFlight › the build › Manage, or the version page › Build › Encryption): "Does your app use encryption?" **Yes** → "Does your app qualify for any of the exemptions…?" **Yes: it only uses standard encryption (HTTPS/TLS through Apple's URLSession, Keychain) and no proprietary or non-standard encryption.** No documentation upload is needed. (UMEVA uses only Apple's HTTPS to Supabase, Open Food Facts and the App Store, and the Keychain for the session.)
- ☑ Version 1.0, build 1. Before every upload: `scripts/bump-build.sh`, then commit the project file.
- ☑ Release honours no test launch arguments (demo data, captures, camera tests); only `-launchTiming` (timing, no user data). `scripts/check-release.py` fails if any launch argument or DEBUG-only screen is outside `#if DEBUG`; run it before every archive.

## 2. Sign in with Apple
- ☑ Code: native Sign in with Apple (nonce, SHA-256 to Apple, raw to GoTrue) → `grant_type=id_token`, provider `apple` (AccountTests/appleSignIn). Email code stays as the second option.
- ☐ **[Mark] Supabase:** supabase.com › project `ysiuljqenyugxrwmajmo` › **Authentication** › **Sign In / Providers** › **Apple** › switch **Enable Sign in with Apple** on › **Client IDs:** `app.umeva.ios` › leave Secret Key empty (only web sign-in needs it) › **Save**.
- ⏸ **[Mark] On the iPhone, after the Supabase switch** (install the Release build from Xcode with the scheme set to Release, or a TestFlight build): You › Account › **Sign in with Apple** › choose **Hide My Email** › Face ID → "Signed in" with a `privaterelay.appleid.com` address. Then **Sign out** › **Sign in with Apple** again (same account comes back) › **Delete account** › **Delete account** in the dialog → signed out. Tell me the result of each; I check the server side.

## 3. Subscriptions in App Store Connect
Do these in order; subscriptions can't be sold before 3.1 is active.

1. ☐ **[Mark] Agreements, tax and banking:** appstoreconnect.apple.com › **Business** › **Agreements** › **Paid Apps** › **View and Agree to Terms** › agree. Then on the same page › **Bank Accounts** › **Add** (IBAN of the account for payouts) and **Tax Forms** › **Set Up** › the **U.S. Form W-8BEN** (as an individual outside the US; claim the treaty rate for your country of residence). The Paid Apps status must read **Active** (can take a day).
2. ☐ **[Mark] App record:** **Apps** › **+** › **New App** › Platforms **iOS** › Name **UMEVA** (if it's taken: **UMEVA: Food & Recovery**) › Primary Language **English (U.K.)** › Bundle ID **app.umeva.ios** › SKU **umeva-ios** › User Access **Full Access** › **Create**.
3. ☐ **[Mark] Subscription group:** the app › **Monetization** › **Subscriptions** › **Subscription Groups** › **Create** › Reference Name **UMEVA+** › **Create**. In the group › **Localization** › **Create** › English (U.K.): Subscription Group Display Name **UMEVA+**, App Name Display Options **Use Custom Name** off.
   - **Create** (subscription) › Reference Name **UMEVA+ Monthly** › Product ID **app.umeva.ios.plus.monthly** › **Create** › Subscription Duration **1 Month** › **Subscription Prices** › **Add Subscription Price** › country **Austria** (or Germany), price **€7.99** › **Next** (let Apple set the other countries) › **Confirm**. **Localization** › English (U.K.): Display Name **UMEVA+ Monthly**, Description **All of UMEVA+, billed monthly.** **Review Information:** a screenshot of the UMEVA+ screen (I'll capture it, `Redesign/Captures/appstore/en/review-paywall.png`) and the note "More Coach, photo estimate and AI Chef uses per day; see the App Review notes."
   - **Create** › Reference Name **UMEVA+ Annual** › Product ID **app.umeva.ios.plus.annual** › Duration **1 Year** › price **€49.99** the same way › Localization: **UMEVA+ Annual**, **All of UMEVA+, billed once a year.** › Review Information as above. Then **Subscription Prices** › **+** next to Introductory Offers › **Create Introductory Offer** › all countries › Start date today, no end date › Type **Free** › Duration **1 week** › **Confirm**.
   - Both products: status **Ready to Submit**. They're submitted with the first app version (version page › **In-App Purchases and Subscriptions** › **+** › select both).
4. ☐ **[Mark] Server notifications:** the app › **App Information** › **App Store Server Notifications** › **Production Server URL** › Edit › `https://ysiuljqenyugxrwmajmo.supabase.co/functions/v1/appstore-notifications` › Version **2** › Save; **Sandbox Server URL** › the same URL › Version **2** › Save.
5. ☐ **[Mark] Apple ID:** the app › **App Information** › General Information › **Apple ID** (a 10-digit number). Send it to the backend side, which sets `APP_APPLE_ID` on the server.
6. ☐ **[Mark] Sandbox tester:** **Users and Access** › **Sandbox** › **Test Accounts** › **+** › a new email address you control (not your Apple Account), country **Austria**, password › **Create**. On the iPhone: **Settings** › **Developer** › **Sandbox Apple Account** › **Sign In** with it (Developer only appears with Developer Mode on, which Xcode already turned on).
7. ⏸ **[Mark] Sandbox purchase run** (after 1–6, with a build from Xcode or TestFlight; I prepare the checks):
   - You › Account › sign in (Sign in with Apple) › You › **UMEVA+** › **Start 7-day free trial** › confirm with the Sandbox account → the screen shows **Active**, Coach shows 15 a day.
   - Tell me; I check `entitlement` answers `plus` with 15 / 10 / 5.
   - Delete the app, install again, sign in › You › UMEVA+ › **Restore** → Active again.
   - **Settings** › **Developer** › **Sandbox Apple Account** › **Manage** › cancel UMEVA+ Annual. Sandbox time runs fast (a week ≈ 3 minutes, a year ≈ 1 hour); after it ends, reopen UMEVA → Free, 3 / 1 / 1.
- ☑ Code: `VESS.storekit` and `VESSTests/UMEVAPlusTests.storekit` have exactly these two products, prices and the 1-week free trial, named UMEVA+ (3435743). The paywall shows StoreKit's `displayPrice` only; Release shows "—" rather than any price that isn't the App Store's.

## 4. Legal, privacy and review information
- ☐ **[Mark] Domain:** buy **umeva.app** (any registrar; .app needs HTTPS, which the hosting the backend side sets up provides). Tell the backend side; it publishes `/privacy`, `/terms` and `/support`. The app already links `https://umeva.app/privacy` and `/terms` (`LegalLinks`), and the paywall uses Apple's standard EULA for Terms of Use.
- ☐ **[Mark] App Privacy questionnaire:** the app › **App Privacy** › exact answers, screen by screen, in `APP-STORE-PRIVACY.md` › "App Store Connect, screen by screen". Then **Privacy Policy URL:** `https://umeva.app/privacy` (once it's live).
- ☐ **[Mark] Age rating:** the app › **App Information** › **Age Rating** › **Edit** › answers in `APP-STORE-PRIVACY.md` › "Age rating answers".
- ☐ **[Mark] Review information:** the version page › **App Review Information**: Sign-in required **No** (the app works without an account; AI features use Sign in with Apple, which reviewers can use); Contact: your name, phone, email; **Notes:** paste "Review notes" from `APP-STORE-PRIVACY.md`.
- ☐ **[Mark] URLs and copyright:** version page › **Support URL** `https://umeva.app/support`, **Marketing URL** `https://umeva.app` (optional); **Copyright** `© 2026 ` + your legal name (or company).

## 5. App Store listing (English)
- ☐ Listing text: `Redesign/docs/appstore/en.md` (name, subtitle, keywords, promotional text, description).
- ☐ Screenshots, 6.9-inch (1320 × 2868), light mode: `Redesign/Captures/appstore/en/`.
- ☐ **[Mark]** Paste the text and upload the screenshots on the version page › English (U.K.).

## 6. Localisation, wave 1
- ⏸ Waiting for Mark's approval of the glossary (`UMEVA-localization-prompt.md`, step 0). Then de, fr, es, it, ru, uk: app strings, subscription display names and the listing.

## 7. Final checks and upload
- ☐ Full VESSTests and UI suite on the iPhone (Do Not Disturb on): 0 failures or each explained.
- ☐ **[Mark]** Fresh-install run on the iPhone as one screen recording (Control Centre › Screen Recording): onboarding, Health permission, Sign in with Apple, a photo estimate, Coach, AI Chef, Sober, a Sandbox purchase, Restore, Delete account.
- ☐ VoiceOver and AX5: onboarding, Today, Add, the paywall.
- ☐ Offline: airplane mode; logging works, AI features show the offline message.
- ☐ Instruments: cold launch < 400 ms to first frame; no hitches scrolling Today.
- ☐ **[Mark] Archive and upload:** `scripts/check-release.py` and `scripts/bump-build.sh` first. In Xcode: run destination **Any iOS Device (arm64)** › **Product** › **Archive** › Organizer › **Distribute App** › **App Store Connect** › **Upload** › keep the defaults (automatic signing, upload symbols) › **Upload**. Or create an App Store Connect API key (Users and Access › **Integrations** › **App Store Connect API** › **+**, role **App Manager**), give me the Key ID, Issuer ID and the .p8 file, and I upload with `xcodebuild`.
- ☐ **[Mark] TestFlight:** the app › **TestFlight** › **Internal Testing** › **+** › group "UMEVA team" › add yourself › the build › test 2–3 days › then the version page › **Add for Review** › **Submit**.

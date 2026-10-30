# UMEVA 1.0: release preparation (paid developer account)

Mark now has the paid Apple Developer Program. Branch `redesign`. One commit per step, tests green, verified on Mark's iPhone 17 Pro (Release). Never push to `main`. Some steps need Mark in the developer portal or App Store Connect: when a step needs him, write exactly what to click in `Redesign/docs/RELEASE-CHECKLIST.md`, mark it **[Mark]**, and carry on with the next step that doesn't depend on it.

## 1. Signing and capabilities
- Switch the project to Mark's paid team. Bundle ID `app.umeva.ios`, test target `app.umeva.ios.tests`. Automatic signing.
- Capabilities on the App ID and in the entitlements:
  - HealthKit (read only, as today);
  - Sign in with Apple;
  - iCloud (key-value storage), for the profile copy and the returning-user restore. Turn the `VESS_ICLOUD_PROFILE` flag on by default now that the team can sign it.
  - In-App Purchase is on by default.
- `Info.plist`: `ITSAppUsesNonExemptEncryption = NO`. The app only uses standard HTTPS; list this in the checklist for Mark's export compliance answer.
- Version 1.0, build 1. The build number increases on every upload, with a script or agvtool.
- Release configuration: no demo data, no DEBUG menus, no test launch arguments honoured, logging at the Release level. Add a test that fails if any DEBUG-only screen is reachable in Release.

## 2. Sign in with Apple, end to end
- Native Sign in with Apple, then `signInWithIdToken` to Supabase.
- **[Mark]** Supabase › Authentication › Providers › Apple: enabled, Client IDs `app.umeva.ios`.
- Email code sign-in stays as the second option.
- Test on the phone: sign in, sign out, sign in again, delete account. Apple's private relay e-mail must work.

## 3. Subscriptions in App Store Connect
**[Mark]**, in this order (the checklist has the exact steps):
1. **Agreements, Tax and Banking:** the Paid Apps agreement signed, bank account and tax forms done. Subscriptions don't work without it.
2. **App record:**
   - name "UMEVA" (or "UMEVA: Food & Recovery" if UMEVA alone is taken);
   - primary language English (U.K.);
   - bundle `app.umeva.ios`;
   - SKU `umeva-ios`.
3. **Subscription group "UMEVA+":**
   - `app.umeva.ios.plus.monthly` at 7,99 € per month;
   - `app.umeva.ios.plus.annual` at 49,99 € per year, with a 7-day free trial as the introductory offer;
   - display names and descriptions in English (and the wave 1 languages later).
4. **App Store Server Notifications V2,** production and sandbox URL: `https://ysiuljqenyugxrwmajmo.supabase.co/functions/v1/appstore-notifications`.
5. Send the backend side the app's numeric **Apple ID**, from App Information. The backend sets `APP_APPLE_ID` on the server so production purchases verify.
6. Create a **Sandbox tester** account.

**Code:**
- Make sure the products and prices in `VESS.storekit`, and its test copy, match App Store Connect.
- The paywall shows StoreKit's localized price, never a hard-coded one.
- On the phone, with the Sandbox tester:
  - buy the annual plan with its trial;
  - check that `entitlement` answers `plus` with 15 / 10 / 5 for a non-tester account;
  - Restore;
  - cancel in Settings and check that expiry brings the account back to free.
- Report each step.

## 4. Legal, privacy and review information
- **[Mark]** Buy `umeva.app`. The backend side then publishes `/privacy`, `/terms` and `/support` pages there. In the app, point `LegalLinks` and the paywall at those URLs. The app falls back to Apple's standard EULA for Terms if the page isn't live.
- Update `Redesign/docs/APP-STORE-PRIVACY.md` against the code as it is now:
  - Anthropic as the AI processor;
  - Purchases;
  - Sober data stays on the device unless Coach sharing is on;
  - iCloud profile copy.

  Turn it into the exact answers for the App Store Connect privacy questionnaire, one screen at a time, so Mark can fill them in.
- **Age rating:** the app references alcohol, tobacco and drug use (Alcohol, Sober) and has health content. Draft the questionnaire answers honestly, and Mark submits them. Don't pick a lower rating to look nicer.
- **Review notes:**
  - what each feature does;
  - that AI features need an account (Sign in with Apple works for reviewers);
  - the Sandbox note for UMEVA+;
  - HealthKit use: read only, no advertising, never sent to a server except the summary Coach sends with consent;
  - a "not medical advice" statement;
  - where account deletion is.
- **Support URL, marketing URL and copyright** ("© 2026 Mark …", Mark fills in his legal name or company).

## 5. App Store listing (English first)
- Name, subtitle (30 characters), keywords (100 characters), promotional text and description, in `Redesign/docs/appstore/en.md`. Calm, no health claims: the app logs and shows patterns, it doesn't diagnose.
- Screenshots: a UI-test scheme that captures the 6.9-inch set (1320 × 2868) from demo data:
  1. B02 first launch;
  2. Today;
  3. photo or menu estimate result;
  4. Coach with a chart;
  5. Recipes or AI Chef;
  6. Hydration or Fuel;
  7. Sober.

  Light mode, plain status bar (9:41, full battery). Into `Redesign/Captures/appstore/en/`.
- An optional App Preview video: skip for 1.0.

## 6. Localisation, wave 1
Follow `Redesign/docs/UMEVA-localization-prompt.md` (de, fr, es, it), including step 0's stop for Mark's approval of the glossary. Add the subscription display names and the listing for each language.

## 7. Final checks before upload
- Full VESSTests and UI suite on the phone, with Do Not Disturb on. 0 failures, or each one explained.
- A fresh install on the phone: onboarding, Health permission, sign in with Apple, a photo estimate, Coach, AI Chef, Sober, a purchase in Sandbox, restore, delete account. Record it as one screen recording.
- Accessibility: VoiceOver through onboarding, Today, Add and the paywall. Check AX5 on the same screens.
- Offline: launch in airplane mode; logging works and AI features show the offline message.
- Instruments: cold launch under 400 ms to first frame, and no hitches on the Today scroll.
- **[Mark]** Archive and upload with Xcode › Product › Archive › Distribute › App Store Connect, or `xcodebuild` with an App Store Connect API key if Mark creates one. Then TestFlight internal testing for 2–3 days before submitting.

## Report
- commits;
- `RELEASE-CHECKLIST.md`, with every [Mark] step and its status;
- the Sandbox purchase results;
- test results;
- the screenshot set;
- anything blocked.

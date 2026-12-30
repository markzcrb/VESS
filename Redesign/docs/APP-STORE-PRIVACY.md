# App Store privacy: labels, policy text, review notes

The AI processor is named in the app from one constant, `AIProcessor.active`: **`.anthropic`, "Anthropic Claude"** (the server's model is `claude-haiku-5-5`). `.gemini` is still defined, but the app has no fallback to it. **Processor: Anthropic (Claude API).** Switching the processor again means changing `active` and bumping `AIProcessor.processorVersion`, which asks everyone again.

**Order for this switch:** this app update names Anthropic and asks every user again (Coach, photo and menu estimates, AI Chef: consent version bumped for all three). Mark adds the `ANTHROPIC_API_KEY` secret and sets `AI_PROVIDER=anthropic` in Supabase. Nothing is sent to Anthropic from a build that still names Google, because the consent the user gave names the processor.

What Coach sends is listed in one place, `CoachDisclosure` (the consent sheet's text is built from it, and a unit test compares its keys with an encoded `CoachContext`). Keep the rows below, the Apple Health paragraph and `NSHealthShareUsageDescription` in step with it.

## Privacy nutrition label (App Store Connect)
| Data type | Collected | Linked to the user | Used for tracking | Purpose |
|---|---|---|---|---|
| Contact Info › Email Address | Yes, only with an account (email code or Sign in with Apple, which may be a private relay address) | Yes | No | App Functionality (sign-in for Coach and photo estimates) |
| Identifiers › User ID | Yes, only with an account: the account's ID, used to count daily AI uses | Yes | No | App Functionality |
| User Content › Photos or Videos | Yes, only when the user takes or picks a photo of a meal or a menu for an estimate. Sent once for processing, not stored by UMEVA. (1.1: Share workout and Save image make an image on the iPhone; UMEVA doesn't receive or keep it, and Photos access is add-only.) | Yes (sent with the signed-in request) | No | App Functionality |
| Health & Fitness › Health, Fitness | Yes, only when the user asks Coach: a summary made on the iPhone (your first name, the date and time, your daily targets, today's totals, meals and planned meals, energy, protein, water, carbs, fat, fiber and sugar for the last 7 and 30 days, today's vitamins, minerals, cholesterol and types of fat from the foods logged, drinks and caffeine, steps, active energy and workouts, this week's strength workouts (each session's date, minutes, muscle groups, sets and volume, personal bests with the exercise name and estimated max, and planned workouts with the names the user gave them), sleep, resting heart rate, heart rate variability and the stress estimate, weight, goal weight and BMI, habits and supplements, pantry items to use soon, your diet, preferences, allergies and the ingredients you avoid; cycle day and next estimated window only if "Share cycle with Coach" is on; `"pregnant": true` only if the user has switched on Pregnant in You › Body). Steps, active energy, workouts, sleep, resting heart rate, heart rate variability, the stress estimate and weight can come from Apple Health; and when the user creates an AI Chef recipe: their food allergies and today's remaining protein. Sent once for processing, not stored by UMEVA | Yes (sent with the signed-in request) | No | App Functionality |
| User Content › Other User Content | Yes, only when the user asks Coach: the question and the conversation so far; and when the user creates an AI Chef recipe: the pantry list (item names and which to use soon), the choices for the recipe (must-use items, meal, goal, servings, only what I have), the diet and the ingredients they don't eat. Sent once, not stored by UMEVA | Yes | No | App Functionality |
| Search History | Yes: food search words, scanned barcodes and (for product check swaps) the scanned product's category are sent to Open Food Facts to find products | No | No | App Functionality |
| Location › Coarse Location | Yes, only with an account and prices shown: the shopping country's code (for example `CZ`), sent to UMEVA's server with the foods to price (`prices` function, `Redesign/docs/PRICES-API.md`). Never a city, GPS or the iPhone's location; Open Food Facts never receives it | Yes (sent with the signed-in request) | No | App Functionality |
| Purchases › Purchase History | Yes, only with UMEVA+: the subscription's original transaction ID, product, expiry and any refund or revocation are stored with the account, so the server can apply the UMEVA+ limits. Apple's signed transaction is checked by the server (App Store Server Library) | Yes | No | App Functionality |

Everything UMEVA stores (profile, food log, drinks, workouts, pantry, plans, supplements, cycle days, habits, the Coach conversation, the user's own and saved AI recipes with their photos) stays on the iPhone. The server keeps only the account (user ID and email) and a per-day count of AI uses (`ai_usage`), plus anonymous daily totals of AI usage with no link to anyone (`ai_token_usage`: calls and tokens per day, feature and model), and the times of the user's requests from the last 24 hours, to stop abuse (`ai_calls`: user ID and time only, no content). Apple Health data (read only: steps, workouts, active energy, weight, body fat, waist circumference, sleep analysis, heart rate, resting heart rate, walking heart rate average, heart rate variability, State of Mind and mindful minutes) is read on the device and not kept; nothing from it leaves the iPhone except in Coach's summary, when the user asks: steps, active energy, recorded workouts (type, minutes, kcal), sleep (time asleep, bedtime, wake time, stages), resting heart rate, heart rate variability, the stress estimate (calm, elevated or high) and weight. Body fat, waist, walking heart rate, State of Mind and mindful minutes are never sent. Sleep, Heart and Stress are worked out on the device. "Restore from Apple Health" (a returning user on a new install with nothing to restore) also reads sex, date of birth and height, once, to fill in those answers on the iPhone; they're not sent anywhere. The Pregnant switch (You › Body) is stored only on the iPhone.

**Profile in iCloud (on in 1.0: `VESS_ICLOUD_PROFILE = YES`, iCloud key-value storage entitlement):** the profile's answers and targets (name, goal, sex, birth year, height, weight, goal weight, activity, diet and preferences, allergens, avoid list, daily targets) are kept in the user's own iCloud key-value storage when iCloud is on for UMEVA, so a new install can restore them after sign-in. That's Apple's iCloud, under the user's Apple Account; UMEVA's server never receives it, so it isn't "collected" for the label. Never the log, cycle days or the Pregnant switch. Delete all data removes it. No analytics, no ads, no tracking, no third-party SDKs.

**Third-party processor:** Anthropic (Claude API, Claude Haiku 5.5), for Coach answers, photo and menu estimates and AI Chef recipes, through UMEVA's server (Supabase, EU, Frankfurt). Anthropic processes the requests under its API terms (commercial API: inputs aren't used to train models).

**Legal pages (live since 4 Nov):** https://umeva.app/privacy and https://umeva.app/terms (`LegalLinks`). Welcome and the UMEVA+ paywall link both; the Terms of Use include Apple's standard EULA. Enter the Privacy Policy URL in App Store Connect.

**Privacy manifest:** `VESS/PrivacyInfo.xcprivacy` declares no tracking and no tracking domains, the collected types in the table above (email, user ID, photos, health, fitness, other user content, coarse location: linked, app functionality; search history: not linked), and one required-reason API, UserDefaults (CA92.1). `LaunchTiming` reads the process's own start time with `sysctl` (`KERN_PROC_PID`), not the boot time, so 35F9.1 isn't needed.

## Privacy policy text (to add to the published policy)
> **Account.** You only need an account for Coach, photo estimates and AI Chef. You sign in with a one-time code by email (or Sign in with Apple). We keep your email address (or Apple's private relay address), your account ID and a count of how many AI requests you made each day, so we can apply the daily limits, the times of your AI requests from the last 24 hours (never their content), to stop abuse, and, if you subscribe, your UMEVA+ subscription. We also keep anonymous daily totals of AI usage, with no link to you. Your food log and other data are not stored on our server. You can delete your account at any time in You › Account; this removes your email, account ID and usage counts from our server. Data on your iPhone stays until you also choose Delete all data.
>
> **Coach.** Coach is optional. Before your first question, UMEVA asks for your consent. When you ask, UMEVA sends your question, the conversation so far, and a summary made on your iPhone (your first name, the date and time, your daily targets, today's totals, meals and planned meals, energy, protein, water, carbs, fat, fiber and sugar for the last 7 and 30 days, today's vitamins, minerals, cholesterol and types of fat from the foods logged, drinks and caffeine, steps, active energy and workouts, this week's strength workouts (each session's date, minutes, muscle groups, sets and volume, personal bests with the exercise name and estimated max, and planned workouts with the names the user gave them), sleep, resting heart rate, heart rate variability and the stress estimate, weight, goal weight and BMI, habits and supplements, pantry items to use soon, your diet, preferences, allergies and the ingredients you avoid; your cycle day and next estimated window only if you turn on Share cycle with Coach; and that you're pregnant, only if you've switched on Pregnant in You › Body, so Coach doesn't suggest losing weight) through UMEVA's server to Anthropic's Claude API for an answer. UMEVA doesn't store your questions, the summary or the answers on its server; the conversation is kept only on your iPhone, and you can clear it in Coach. Anthropic processes the request under its API terms. You can see exactly what is sent in Coach › What Coach sees, and turn Coach off in You › Privacy and data.
>
> **AI Chef.** AI Chef is optional. Before the first recipe, UMEVA asks for your consent. When you tap Create recipe, UMEVA sends your pantry list (item names and which ones to use soon), the choices you made (must-use items, meal, goal, servings, only what I have), your diet, the ingredients you don't eat, your allergies and today's remaining protein through UMEVA's server to Anthropic's Claude API to write one recipe. Nothing else from your log is sent. UMEVA doesn't store the request or the recipe on its server. Nutrition is calculated on your iPhone from USDA FoodData Central and Open Food Facts, not taken from the AI, and UMEVA checks the recipe against your allergies and the ingredients you don't eat before showing it. The recipe is saved only if you save it, and then only on your iPhone. You can turn AI Chef off in You › Privacy and data.
>
> **Photo estimates.** Photo estimates are optional. Before the first one, UMEVA asks for your consent. When you take or pick a photo of a meal or a menu, UMEVA makes it smaller, removes its location and camera details, and sends it once through UMEVA's server to Anthropic's Claude API to estimate the food in it. UMEVA doesn't store the photo, on the server or on your iPhone. Nothing is added to your log until you review and confirm the estimate. Anthropic processes the request under its API terms. You can turn photo estimates off in You › Privacy and data.
>
> **Open Food Facts.** When you search for a food or scan a barcode, UMEVA sends the search words or the barcode to Open Food Facts (openfoodfacts.org) to find the product; a barcode it doesn't find may be tried once more in its other standard form (for example with a leading 0). For "Better swaps" in the product check, it also sends the scanned product's category (for example "breakfast cereals") to find similar products. Nothing else is sent: no account, name, country, allergies, diet, location or health data; the product check is worked out on your iPhone. Products found are kept on your iPhone so they work offline. Open Food Facts' own privacy policy applies to these requests.
>
> **Where you shop and prices.** In You › Where you shop (and once in onboarding, which you can skip) you can choose the country you shop in; UMEVA suggests your iPhone's region. If you skip, nothing is saved and UMEVA uses your iPhone's region. The country is kept only on your iPhone, not in your iCloud profile copy, and is never sent to Open Food Facts: search results are ordered on your iPhone, with products sold in your country first. To show approximate prices, UMEVA sends your country's code (for example CZ) and the foods to price (barcodes or generic food names, with amounts) to UMEVA's server with your signed-in request. UMEVA never uses your iPhone's location or GPS and never asks for a city. Prices are estimates from Open Food Facts' Open Prices, a shared table of typical prices, or an AI estimate; the server keeps prices per country and food, not who asked. You can hide prices in You › Where you shop. Delete all data removes the country from your iPhone.
>
> **Apple Health.** UMEVA only reads from Apple Health, and only the types you allow: steps, workouts, active energy, weight, body fat, waist circumference, sleep, heart rate (resting, walking and heart rate variability), State of Mind and mindful minutes. It never writes to Health. These readings are shown and worked out on your iPhone (for example the sleep, heart and stress screens, which are estimates and not medical measurements) and UMEVA doesn't keep a copy. None of it is sent anywhere, except in Coach's summary when you ask Coach a question: your steps, active energy, recorded workouts, sleep, resting heart rate, heart rate variability, the stress estimate and weight. Body fat, waist, walking heart rate, State of Mind and mindful minutes are never sent.
>
> **Your profile in iCloud.** If iCloud is on for UMEVA, your answers and targets (name, goal, sex, birth year, height, weight, activity, diet, allergies, the ingredients you avoid and your daily targets) are also kept in your own iCloud, so a new iPhone can restore them when you sign in. This is Apple's iCloud, not UMEVA's server. Your log, cycle days and the Pregnant switch are never stored there. Delete all data removes this copy too.
>
> **Pregnant.** You can switch on Pregnant in You › Body. It's stored only on your iPhone. While it's on, UMEVA hides BMI and anything about losing weight, and Coach's summary includes that you're pregnant so Coach doesn't suggest losing weight.
>
> **Cycle tracking.** Off unless you turn it on. Cycle days stay on your iPhone and are never shared with Apple Health. They're sent nowhere, except that Coach receives your current cycle day and the next estimated window with a question if you turn on Share cycle with Coach (off by default). You can export them with Export my data and remove them with Delete cycle data or Delete all data.

## Receipt scanning (Pantry › Scan receipt, polish round Wave 5): changes needed

Receipt scanning sends a photo of a grocery receipt once through `receipt-scan` (UMEVA's server) to the AI processor, under the photo consent (now version 102, so everyone is asked again) and the shared photo daily limit (`ai_usage` kind `photo`). Only food and drink items come back (name, quantity, unit); the server drops price, total, tax, payment, loyalty and similar lines and logs only counts and status. The photo is not stored or logged, on the server or on the iPhone. Found items go into the pantry only after the user reviews them and taps Add.

- **App Store privacy label:** no new data type. **User Content › Photos or Videos** already covers it: update its description to "a photo of a meal, a menu or a grocery receipt". Linked to the user: **Yes** (sent with the signed-in request, as for photo estimates). Tracking: **No**. Purpose: **App Functionality**. Not retained. A receipt can show a card's last digits, a loyalty number or the store; these are in the photo sent for processing, but UMEVA neither asks for nor keeps them, so no Financial Info or Location type is added. Mention this in the policy (below).
- **Privacy policy (umeva.app/privacy):** replace the Photo estimates paragraph with this draft (review fixes, Wave 5; from the legal check):

  > **Photo estimates and receipt scans.** Both are optional. Before the first one, UMEVA asks for your consent. When you take or pick a photo of a meal, a menu or a grocery receipt, UMEVA makes it smaller, removes its location and camera details, and sends the whole photo once through UMEVA's server to Anthropic's Claude API. A receipt photo can show more than food: prices, the store's name and address, the date and time, and card, payment or loyalty numbers. UMEVA asks the AI to return only the food and drink items (name, quantity and unit), and UMEVA's server drops any other lines it returns anyway. UMEVA doesn't store the photo, on the server or on your iPhone; Anthropic processes it under its API terms. We recommend covering or cropping out card numbers and loyalty codes before you scan: only the product lines are needed. Nothing is added to your log or your pantry until you check the result and confirm. You can withdraw your consent any time by turning off photo estimates in You › Privacy and data; this stops future photos from being sent and doesn't affect what was processed before.

- **Legal basis (policy section):** add "Photo estimates and receipt scans: your consent (Art. 6(1)(a) GDPR; for a meal photo that reveals health information, your explicit consent, Art. 9(2)(a)). You can withdraw it any time in You › Privacy and data."
- **Third-party processor line (policy):** "Anthropic (Claude API), for Coach answers, photo, menu and receipt scans and AI Chef recipes. The whole photo is sent, including anything else printed on a receipt; it's processed in the United States."
- **[Mark] confirm before publishing:** (1) the transfer mechanism to Anthropic in the United States: EU–US Data Privacy Framework certification or the Standard Contractual Clauses in Anthropic's DPA; name the one that applies. (2) Anthropic's current retention period for API inputs; the app says only "under its API terms" and the policy should not quote a figure until it's confirmed.
- **Consent section:** photo: "a photo of a meal, a menu or a grocery receipt".
- **Review notes:** Pantry › Scan receipt uses the same consent and the same daily photo limit as photo estimates.

## Consent (guideline 5.1.2(i))
- Before the first Coach question, the first photo estimate and the first AI Chef recipe, a one-time sheet says what is sent (Coach: the question, the conversation and the summary listed in `CoachDisclosure`; photo: a photo of a meal or a menu; AI Chef: the pantry list, the recipe choices, diet, avoid list, allergies and today's protein gap), to whom ("Anthropic Claude, through UMEVA's server"), and that "UMEVA doesn't store it. Anthropic processes it under its API terms." Buttons: Allow / Not now. Not now sends nothing.
- Consent is stored per feature and per processor (consent version). Switching provider bumps the version, so the sheet is shown again.
- Revocable at any time in You › Privacy and data › AI features.

## Account deletion (guideline 5.1.1(v))
- You › Account › Delete account calls the `delete-account` function, which deletes the user in Supabase Auth; the `ai_usage` rows go with it (on delete cascade). The app then signs out.
- The dialog offers "Delete account" (the log stays on the iPhone) and "Delete account and all data" (also runs Delete all data).

## Review notes (App Review Information › Notes)
> Coach, photo estimates and AI Chef are optional and need a free account. To review them, use Sign in with Apple (You › Account). Sign-in with a one-time code by email also exists, as a fallback. Before the first use of each, the app asks for consent and names the processor (Anthropic Claude, through our server). Requests are forwarded once and not stored by us; the server keeps the account, a daily usage counter and, with UMEVA+, the subscription (transaction ID, product, expiry). Daily limits, counted per UTC day and always applied by the server: free, Coach 3, photo and menu estimates 1, AI Chef recipes 1; UMEVA+ (monthly 6,99 € with a 3-day free trial, or annual 39,99 € with a 7-day free trial), Coach 30, photo and menu estimates up to 30, AI Chef recipes 10. Nothing from a photo estimate is logged and no AI Chef recipe is saved without the user's confirmation; AI Chef recipes are checked on the device against the user's allergies, and their nutrition is calculated on the device. Accounts can be deleted in the app (You › Account › Delete account).
>
> **To test UMEVA+:** sign in first (buying needs an account; the purchase is tied to it with `appAccountToken`), then You › UMEVA+ › Start free trial with a Sandbox Apple Account. Sandbox purchases count as UMEVA+ on our server, so a review purchase gets the UMEVA+ limits above. Several AI requests within 5 seconds (or over 30 in an hour) get a short "One moment — try again in a few seconds." without using an estimate. The server verifies the signed transaction and raises the limits; You › UMEVA+ shows "Active" and Coach shows the new count. Restore is at the top right of the UMEVA+ screen. Terms of Use (with Apple's standard EULA) and the Privacy Policy are linked under the button.
>
> Alcohol and Sober: drinks, including alcoholic ones, can be logged like any drink, and the Alcohol screen shows standard drinks and their energy as facts, without judgement. Sober (You › Sober) lets the user track a habit they want to stop (alcohol, smoking, vaping, cannabis, caffeine, sugar, gambling or their own): a streak, check-ins, cravings and slips. It is a self-tracking aid, not a treatment programme; it links to findahelpline.com and says to talk to a doctor. Sober data stays on the device; it reaches Coach only if the user turns on "Share Sober with Coach" (off by default, its own consent), and then only the kind, streak, goal and this week's check-ins. An optional Face ID lock protects it.
>
> UMEVA is not medical advice. It logs food, drinks and activity, estimates nutrition and shows patterns; it does not diagnose, treat or prevent any condition, and its estimates are labelled as estimates.
>
> Cycle tracking is opt-in (You › Preferences). Cycle data is stored only on the device and is not shared with HealthKit; it is sent to Coach only if the user turns on "Share cycle with Coach" (off by default). The estimate is labelled as an estimate, not medical advice and not contraception; there are no fertility or ovulation features. A Pregnant switch (You › Body, stored on the device) only hides BMI and weight-loss wording and tells Coach not to suggest weight loss; there is no pregnancy tracking. HealthKit is read-only (steps, workouts, active energy, weight, body fat, waist circumference, sleep analysis, heart rate, resting and walking heart rate, heart rate variability, State of Mind, mindful minutes). Sleep, heart and stress screens are on-device estimates, labelled as not medical measurements; no HealthKit data is sent off the device except in the Coach summary, when the user asks (steps, active energy, workouts, sleep, resting heart rate, heart rate variability, the stress estimate and weight).

## Sober (S01, S02)

- **Stored:** Sober trackers (kind, start date, goal, cost, baseline, the private reason, check-in time) and their check-ins, cravings (with optional private notes) and slips are kept only in the app's local store on this iPhone. They are not sent to UMEVA's server and not used for analytics.
- **Coach:** off by default. "Share Sober with Coach" (You › Privacy) has its own consent text and consent version (`SoberSettings.consentVersion`). When it's on, Coach's context gets only each tracker's kind, streak days, goal and this week's check-in counts (`sober` key, listed in `CoachDisclosure`), and only when the user asks Coach something. Reasons and craving notes are never sent.
- **Reminders:** the daily check-in is a local notification with neutral text ("How did today go?") that never names the habit.
- **Face ID:** "Lock Sober with Face ID" (off by default) uses LocalAuthentication on the device, with the passcode as fallback. `NSFaceIDUsageDescription` explains it. Nothing biometric leaves the device or reaches the app.
- **Deletion:** Delete all data and account deletion remove all Sober data. The data export includes it, at the user's request.
- **App Privacy label:** no change. Sober data is not collected (it never leaves the device), and the AI processor's use is covered under the existing Coach disclosure. Review notes: Sober is a self-tracking aid, not a treatment programme. It links to findahelpline.com and says to talk to a doctor.

## App Store Connect, screen by screen

**App Privacy** (the app › App Privacy › Get Started):

1. "Do you or your third-party partners collect data from this app?" › **Yes, we collect data from this app** › Next.
2. Tick these data types, nothing else › Save:
   - Contact Info › **Email Address**
   - Health & Fitness › **Health**, **Fitness**
   - Purchases › **Purchase History**
   - User Content › **Photos or Videos**, **Other User Content**
   - Search History › **Search History**
   - Identifiers › **User ID**
   - Location › **Coarse Location**
3. For each type, **Set Up** and answer:

| Data type | Purposes (tick only) | Linked to the user's identity? | Used for tracking? |
|---|---|---|---|
| Email Address | App Functionality | Yes | No |
| Health | App Functionality | Yes | No |
| Fitness | App Functionality | Yes | No |
| Purchase History | App Functionality | Yes | No |
| Photos or Videos | App Functionality | Yes | No |
| Other User Content | App Functionality | Yes | No |
| Search History | App Functionality | **No** | No |
| User ID | App Functionality | Yes | No |
| Coarse Location | App Functionality | Yes | No |

   Why: email, user ID and purchases are the account; the shopping country's code goes with the signed-in prices request; health, fitness, photos and other content go only to the AI features through the signed-in server request (not kept); search words and barcodes go to Open Food Facts without any account. No analytics, advertising, personalisation for ads, or tracking anywhere.
4. **Publish**. Then App Privacy › **Privacy Policy URL** › `https://umeva.app/privacy`.

Not collected (don't tick): Precise Location, Contacts, Browsing History, Diagnostics, Usage Data, Sensitive Info, Financial Info. Sober, cycle days, the food log and the iCloud profile copy stay on the device or in the user's own iCloud.

## Age rating answers

The app › App Information › Age Rating › Edit. Answer as the app is; App Store Connect computes the rating. Don't soften an answer to get a lower one.

| Question | Answer | Why |
|---|---|---|
| Parental controls | No | none in the app |
| Age assurance | No | |
| Unrestricted web access | No | only fixed links (privacy, terms, Apple's EULA, findahelpline.com) open in Safari |
| User-generated content | No | nothing a user makes is shown to other users |
| Messaging and chat | No | no chat between people; Coach is an AI assistant answering the user's own questions |
| Advertising | No | |
| Alcohol, tobacco or drug use or references | **Frequent** | alcoholic drinks are logged like any drink, the Alcohol screen, and Sober trackers for alcohol, smoking, vaping and cannabis |
| Medical or treatment information | **Infrequent** | nutrition targets, health readings and estimates, labelled as not medical; Sober points to a doctor and helplines |
| Health or wellness topics | **Yes** | food, hydration, activity, sleep and recovery |
| Gambling (real money) | No | Sober's "Gambling" tracker counts days without gambling; there is no gambling |
| Simulated gambling, contests, loot boxes | None / No | |
| Violence, horror, profanity, sexual content, nudity, mature or suggestive themes | None | |

Expect a high rating (likely 17+ or 18+) because of the frequent alcohol, tobacco and drug references. That's correct for what the app shows; keep it.

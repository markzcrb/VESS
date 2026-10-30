# UMEVA localisation, wave 1: de, fr, es, it, ru, uk

Start after the current fix rounds are committed. Branch `redesign`, one commit per step and language, tests green. Never push to `main`. Source language stays English (British spelling).

Wave 1 languages: German `de`, French `fr`, Spanish `es`, Italian `it`, Russian `ru`, Ukrainian `uk`. Mark asked for Russian and Ukrainian in the first wave; he reviews both himself. English stays the base and covers the US, UK, Canada, Australia and the Nordics. These four were chosen because they're the fastest to add (Latin script, similar length and layout) and they cover high-paying markets: Germany, Switzerland, Austria, France, Belgium, Canada and Spain, plus Spanish speakers in the US. Wave 2, later: Japanese (high revenue, but it needs a full, careful localisation), Portuguese (Brazil) and Slovak. Build everything so a new language is only translation work.

## 0. Glossary and tone first (stop for Mark's OK)
Write `Redesign/docs/LOCALIZATION.md` with these three parts, then **stop and ask Mark to approve it** before translating anything.

**Tone.** Calm, short and plain, as in English. No exclamation marks, no emoji. Proposed form of address:

| Language | Form |
|---|---|
| de | du |
| es | tú |
| it | tu |
| fr | vous |
| ru | ты |
| uk | ти |

These are proposals for Mark to confirm.

**Brand terms that are never translated:** UMEVA, UMEVA+, Fuel, Coach.

**Terms to translate, with one fixed word per language:** a table for Sober, AI Chef, Pantry, Diary, Insights, Hydration, Habits, Cycle, Today, Plan, You, standard drink, alcohol-free day, streak, milestone, check-in, craving, slip, Fibre, HRV, resting heart rate, kcal, the meal names, and the day and month abbreviations. Propose the wording. Mark checks ru and uk himself; native reviewers check the rest.

**Health and safety wording.** The disclaimers keep their meaning exactly:
- "not a doctor", "patterns, not causes", "not a treatment programme";
- the alcohol and withdrawal note;
- "Talk to a doctor".

No softening, no added claims.

## 1. Code readiness
- **Every user-visible string** is in `Localizable.xcstrings`: buttons, VoiceOver labels and hints, notifications, alerts, widget text if any, error messages, chart summaries, and the generated sentences (headlines, "How Fuel works", footnotes).
- **Generated sentences** are built from format strings with arguments, never by concatenating fragments, because word order differs between languages.
- **Plurals** use the string catalog's plural variants everywhere a number meets a noun: days, drinks, meals, recipes, "N left today". ru and uk need the one, few and many forms (1 день, 2 дні/дня, 5 днів/дней), so every plural must use the catalog's plural variants, never "%d days" with one form. Add unit tests that format 1, 2, 5, 11, 21 and 22 in ru and uk, and 0, 1 and 2 in fr (0 and 1 are singular).
- **Units and numbers:**
  - dates, times, numbers and measurements always go through the shared formatters, with the locale's decimal and grouping separators;
  - the time format follows the device;
  - "kcal", "g", "ml" and "L" stay metric.
- **`InfoPlist.xcstrings`:**
  - the display name (UMEVA in every language);
  - the camera, Health and photo-library usage descriptions, translated with the same meaning.
- **Server.** The edge functions already pass `locale` and answer in the user's language. Check that the app sends the current app language, not the region.
- **Sign-in email.** The Supabase template is one for all users. Propose a neutral version (the 6-digit code, the app name and one short line in English) and leave it as it is in Supabase. The backend side changes it.

## 2. Pseudo-localisation pass
Before any real translation, run the app with a pseudo-language: Xcode's "Double-Length Pseudolanguage" and "Accented Pseudolanguage", at the default size and AX5.
- Fix every cut, truncated or overlapping text: tab bar labels, chips, segmented controls, buttons, ring labels, StatusRows, paywall plan cards, sheet headers, onboarding.
- German, French and Russian are about 30–40 % longer than English.
- **Fonts and Cyrillic:**
  - Check that every font in the app covers Cyrillic, including Ukrainian і, ї, є and ґ.
  - SF Pro does. Check Newsreader, the serif used for headlines; if it lacks Cyrillic, ru and uk use the system serif (New York, `.serif` design) at the same sizes.
  - The Latin languages keep Newsreader.
  - Screenshot the headlines in ru and uk to confirm there are no fallback boxes or mixed fonts. Prefer wrapping or `ViewThatFits` over smaller fonts.
- The Today rings are not touched (Mark's decision). Only check that their labels don't break.

## 3. Translate the UI (one commit per language)
- Translate every key in `Localizable.xcstrings` and `InfoPlist.xcstrings`, following the glossary. Mark each one as needing review, so reviewers can find them in Xcode.
- Keep every format specifier and argument order valid. Add a build-time or unit check that every translation has the same placeholders as English.

## 4. Content
- **Recipes** (`Resources/recipes.json`, 122): add per-language name, ingredient display names and steps. Keep the ingredient keys, the grams and the nutrition untouched. Test that every recipe has all wave 1 languages and the same ingredient count.
- **Foods** (USDA SR Legacy):
  - translate the display names of the 1 000 most useful foods: every food used by a recipe, plus the most common generic foods;
  - everything else keeps its English name;
  - search matches both the localized and the English name, so "Joghurt", "yaourt", "йогурт" and "yogurt" all find yogurt;
  - test the search in de, fr, ru and uk;
  - for Cyrillic, search ignores case and treats ё as е.
- **Drinks, workouts, habits presets, supplement presets and diet/allergen names:** translate them all, following the EU allergen names in each language.

## 5. App Store and legal
- Write App Store metadata per language in `Redesign/docs/appstore/<lang>.md`: name, subtitle (30 characters), keywords (100 characters, no duplicates of the name), promotional text and description.
- Screenshots: a UI-test scheme that launches with `-AppleLanguages (<lang>)` and the demo data, and captures the App Store set (B02, Today, Add, Coach with a chart, Recipes, Hydration) for the 6.9-inch size into `Redesign/Captures/appstore/<lang>/`.
- Draft the privacy policy and terms in each language into `Redesign/docs/legal/<lang>.md`, marked "needs legal review".

## 6. Review and report
- Make a review export for native speakers: `xcodebuild -exportLocalizations` → `.xcloc` per language in `Redesign/Localization/`.
- Mark reviews ru and uk. Every other language goes to a native reviewer before release.
- Report:
  - commits;
  - string counts per language;
  - the pseudo-localisation fixes, with before/after screenshots;
  - the screens checked in de, fr and ru at AX5;
  - the font check for ru and uk;
  - the recipe and food coverage;
  - anything left in English, and why.

# UMEVA localisation: tone, glossary, health wording (wave 1)

**Status: proposal, waiting for Mark's approval.** Nothing is translated until this is approved. Mark reviews ru and uk himself; de, fr, es and it go to native reviewers before release. Source language: English (British spelling).

## 1. Tone
Calm, short and plain, as in English. No exclamation marks, no emoji, no hype, no guilt ("25 kcal above your target", never "too much"). Patterns, not causes. Estimates are always called estimates.

| Language | Form of address | Example ("Add your first meal") |
|---|---|---|
| de | du | Füge deine erste Mahlzeit hinzu |
| fr | vous | Ajoutez votre premier repas |
| es | tú | Añade tu primera comida |
| it | tu | Aggiungi il tuo primo pasto |
| ru | ты | Добавь первый приём пищи |
| uk | ти | Додай перший прийом їжі |

fr uses *vous* because *tu* reads as too familiar for a health app in France; the others use the informal form common in consumer apps. To confirm.

## 2. Brand terms, never translated
**UMEVA**, **UMEVA+**, **Fuel**, **Coach**. They keep their spelling and capital letter in every language, also in Cyrillic text ("Спроси Coach", "Fuel сегодня"). Grammar around them adapts (de "dein Fuel", fr "votre Fuel").

## 3. Glossary: one fixed word per language
Used everywhere the English term appears: tab names, headers, VoiceOver, notifications. ⚠ marks a choice I'd like Mark to decide.

| English | de | fr | es | it | ru | uk |
|---|---|---|---|---|---|---|
| Today | Heute | Aujourd'hui | Hoy | Oggi | Сегодня | Сьогодні |
| Plan | Plan | Plan | Plan | Piano | План | План |
| You ⚠ | Profil | Profil | Perfil | Profilo | Профиль | Профіль |
| Diary | Tagebuch | Journal | Diario | Diario | Дневник | Щоденник |
| Insights | Einblicke | Analyses | Análisis | Approfondimenti | Аналитика | Аналітика |
| Hydration | Trinken | Hydratation | Hidratación | Idratazione | Вода | Вода |
| Habits | Gewohnheiten | Habitudes | Hábitos | Abitudini | Привычки | Звички |
| Cycle | Zyklus | Cycle | Ciclo | Ciclo | Цикл | Цикл |
| Pantry | Vorrat | Garde-manger | Despensa | Dispensa | Запасы | Запаси |
| AI Chef | KI-Koch | Chef IA | Chef IA | Chef IA | ИИ-шеф | ШІ-шеф |
| Sober ⚠ | Verzicht | Sobriété | Sobriedad | Sobrietà | Без привычки | Без звички |
| standard drink | Standardgetränk | verre standard | unidad de bebida estándar | unità alcolica | стандартная порция | стандартна порція |
| alcohol-free day | alkoholfreier Tag | jour sans alcool | día sin alcohol | giorno senza alcol | день без алкоголя | день без алкоголю |
| streak | Serie | série | racha | serie | серия | серія |
| milestone | Meilenstein | étape | hito | traguardo | рубеж | рубіж |
| check-in | Check-in | bilan du jour | registro del día | check-in | отметка | відмітка |
| craving | Verlangen | envie | antojo | voglia | тяга | потяг |
| slip | Ausrutscher | écart | desliz | passo falso | срыв | зрив |
| Fibre | Ballaststoffe | Fibres | Fibra | Fibre | Клетчатка | Клітковина |
| HRV | HFV | VFC | VFC | VFC | ВСР | ВСР |
| resting heart rate | Ruhepuls | fréquence cardiaque au repos | frecuencia cardiaca en reposo | frequenza cardiaca a riposo | пульс в покое | пульс у спокої |
| kcal ⚠ | kcal | kcal | kcal | kcal | ккал | ккал |
| Breakfast | Frühstück | Petit-déjeuner | Desayuno | Colazione | Завтрак | Сніданок |
| Lunch | Mittagessen | Déjeuner | Comida | Pranzo | Обед | Обід |
| Dinner | Abendessen | Dîner | Cena | Cena | Ужин | Вечеря |
| Snack | Snack | En-cas | Tentempié | Spuntino | Перекус | Перекус |

Choices to decide:
- **You:** the tab is the user's own area. A literal "Du / Vous / Tú" reads oddly as a tab name, so I propose "Profile" in every language.
- **Sober:** the feature covers alcohol, smoking, vaping, cannabis, caffeine, sugar and gambling, so it isn't only about alcohol. de "Verzicht" (going without) fits all of them; fr, es and it keep the sobriety word, which is used for this kind of app there. ru and uk "Трезвость/Тверезість" would point only at alcohol, so I propose "Без привычки / Без звички" (without the habit). Mark decides for ru and uk.
- **kcal:** the unit stays metric. In Russian and Ukrainian the usual abbreviation is "ккал". Alternatively, keep "kcal" everywhere for one visual unit.
- **HRV:** HFV (Herzfrequenzvariabilität), VFC (variabilité / variabilidad / variabilità della frequenza cardiaca), ВСР (вариабельность / варіабельність серцевого ритму). These are the standard medical abbreviations in each language, spelled out once in the Heart screen's explanation.
- **Units:** g, ml and L stay as they are in every language. ru and uk get г, мл and л only if Mark wants local unit abbreviations; otherwise they stay g, ml and L, like kcal.

**Day and month names and abbreviations:** never hand-translated. They come from the system's date formatters (`Date.FormatStyle`, CLDR) in the user's locale, for example de "Di., 6. Okt.", fr "mar. 6 oct.", ru "вт, 6 окт.", uk "вт, 6 жовт.". The chart axis letters (M T W …) use the formatter's narrow weekday symbols (de "M D M D F S S", ru "П В С Ч П С В").

## 4. Health and safety wording
The meaning stays exact: no softening, no added claims. Proposed translations of the key lines:

**"Talk to a doctor"**
- de: Sprich mit einer Ärztin oder einem Arzt
- fr: Parlez-en à un médecin
- es: Habla con un médico
- it: Parlane con un medico
- ru: Поговори с врачом
- uk: Поговори з лікарем

**"For information only, not a medical device. If you feel unwell or notice unusual readings, talk to a doctor."**
- de: Nur zur Information, kein Medizinprodukt. Wenn du dich unwohl fühlst oder ungewöhnliche Werte bemerkst, sprich mit einer Ärztin oder einem Arzt.
- fr: À titre informatif uniquement, ce n'est pas un dispositif médical. Si vous ne vous sentez pas bien ou remarquez des valeurs inhabituelles, parlez-en à un médecin.
- es: Solo con fines informativos, no es un producto sanitario. Si te encuentras mal o notas valores inusuales, habla con un médico.
- it: Solo a scopo informativo, non è un dispositivo medico. Se non ti senti bene o noti valori insoliti, parlane con un medico.
- ru: Только для информации, не медицинское изделие. Если ты плохо себя чувствуешь или замечаешь необычные показатели, поговори с врачом.
- uk: Лише для інформації, не медичний виріб. Якщо ти погано почуваєшся або помічаєш незвичні показники, поговори з лікарем.

**"Patterns, not causes."**
- de: Muster, keine Ursachen. · fr: Des tendances, pas des causes. · es: Patrones, no causas. · it: Schemi, non cause. · ru: Закономерности, а не причины. · uk: Закономірності, а не причини.

**"Starting estimates from your answers, not medical advice."**
- de: Erste Schätzungen aus deinen Antworten, keine medizinische Beratung. · fr: Premières estimations d'après vos réponses, pas un avis médical. · es: Estimaciones iniciales a partir de tus respuestas, no son consejo médico. · it: Stime iniziali dalle tue risposte, non un consiglio medico. · ru: Первые оценки по твоим ответам, а не медицинский совет. · uk: Перші оцінки за твоїми відповідями, а не медична порада.

**Sober: "not a treatment programme"**
- de: kein Behandlungsprogramm · fr: pas un programme de traitement · es: no es un programa de tratamiento · it: non è un programma di trattamento · ru: не программа лечения · uk: не програма лікування

**The alcohol and withdrawal note: "Stopping some things suddenly, like alcohol after heavy daily drinking or certain medicines, can be risky. Talk to a doctor, and reach out any time you'd like support."**
- de: Manches plötzlich abzusetzen, etwa Alkohol nach starkem täglichem Trinken oder bestimmte Medikamente, kann gefährlich sein. Sprich mit einer Ärztin oder einem Arzt und hol dir Unterstützung, wann immer du möchtest.
- fr: Arrêter brutalement certaines choses, comme l'alcool après une forte consommation quotidienne ou certains médicaments, peut être risqué. Parlez-en à un médecin, et demandez du soutien quand vous le souhaitez.
- es: Dejar algunas cosas de golpe, como el alcohol tras beber mucho a diario o ciertos medicamentos, puede ser peligroso. Habla con un médico y pide apoyo cuando lo necesites.
- it: Smettere all'improvviso certe cose, come l'alcol dopo un forte consumo quotidiano o alcuni farmaci, può essere rischioso. Parlane con un medico e chiedi supporto quando vuoi.
- ru: Резко прекращать некоторые вещи, например алкоголь после ежедневного сильного употребления или определённые лекарства, может быть опасно. Поговори с врачом и обращайся за поддержкой, когда захочешь.
- uk: Різко припиняти деякі речі, наприклад алкоголь після щоденного сильного вживання або певні ліки, може бути небезпечно. Поговори з лікарем і звертайся по підтримку, коли захочеш.

**Cycle: "Estimates can be off. This is not medical advice and not contraception."**
- de: Schätzungen können danebenliegen. Das ist keine medizinische Beratung und keine Verhütung. · fr: Les estimations peuvent être inexactes. Ce n'est ni un avis médical ni une contraception. · es: Las estimaciones pueden fallar. No es consejo médico ni un método anticonceptivo. · it: Le stime possono sbagliare. Non è un consiglio medico né un contraccettivo. · ru: Оценки могут ошибаться. Это не медицинский совет и не контрацепция. · uk: Оцінки можуть помилятися. Це не медична порада і не контрацепція.

## 5. Fonts
SF Pro covers Latin and Cyrillic, including Ukrainian і, ї, є and ґ. Headlines use the system serif (New York); Newsreader was only a Figma stand-in and isn't bundled, so there's no font gap for ru and uk. Step 2 still screenshots the ru and uk headlines to confirm.

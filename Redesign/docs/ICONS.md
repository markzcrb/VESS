# Icons → SF Symbols

The Figma icons (`Icon/*`) are stand-ins drawn to look like SF Symbols. In the app, use the SF Symbol below.
- Rendering: monochrome. Colour comes from `textSecondary` (rows), `textPrimary` (nav and buttons) or a metric hue (metric context only).
- Weight: `.regular`. Row icons use a 17 pt font in a 20 pt frame; nav icons use 22–24 pt.
- Names marked * should be checked in the SF Symbols app, since availability varies by iOS version.

| Figma | SF Symbol | Used for |
|---|---|---|
| flame | `flame` | Energy |
| fish | `fish` | Protein (pescatarian) |
| leaf | `leaf` | Fibre, whole foods, snack marker |
| wheat | `laurel.leading`* | Carbs (or omit the icon) |
| drop / drop2 | `drop` | Hydration / water |
| glass | `waterbottle`* or `drop` | Water quick-add tiles |
| cup | `cup.and.saucer` | Coffee / tea |
| walk | `figure.walk` | Steps |
| bolt | `bolt` | Active energy |
| dumbbell | `dumbbell` | Workouts / strength |
| heartbeat | `waveform.path.ecg` | Coach label, heart data |
| heart | `heart` / `heart.fill` | Favourite |
| clock | `clock` | Time, planned slot, meal regularity |
| sun | `sun.max` | Today tab, "before noon" |
| fork | `fork.knife` | Nutrition tab, meals |
| calendar | `calendar` | Plan tab, tomorrow |
| person | `person` | You tab |
| cart | `cart` | Grocery |
| pantry | `refrigerator`* | Pantry |
| scale | `scalemass` | Weight |
| coin | `eurosign.circle` | Cost |
| trendUp | `chart.line.uptrend.xyaxis` | "Trending up" chip |
| chat | `bubble.left` | Coach entry |
| sliders | `slider.horizontal.3` | Coach settings / filters |
| search | `magnifyingglass` | Search field |
| barcode | `barcode.viewfinder` | Barcode entry |
| info | `info.circle` | Nav info |
| share | `square.and.arrow.up` | Share |
| check | `checkmark` | Added / eaten |
| plus / minus | `plus` / `minus` | Add, steppers |
| close | `xmark` | Close sheet |
| chevronLeft/Right/Down | `chevron.left` / `chevron.right` / `chevron.down` | Nav, rows |
| arrowRight | `arrow.right` | CTA links |
| arrowUp | `arrow.up` | Send (Coach) |
| moon | `moon` | Sleep (future) |
| — | `camera`, `camera.viewfinder` | Photo estimate |
| cycle | `calendar` (placeholder) | Cycle row on Today, Cycle in the Add sheet. One constant, `CycleCopy.symbol`, so it can be swapped later. |
| camera | `camera` | Photo tile in the Add sheet (DEBUG) |
| pill | `pills` | Supplements tile in the Add sheet |

Add sheet tiles (`AddType.symbol`): Photo `camera`, Quick add `bolt`, Food `fork.knife`, Drink `waterbottle`*, Supplements `pills`, Workout `dumbbell`, Habits `checkmark`, Weight `scalemass`, Cycle `CycleCopy.symbol`.
| bottle | `waterbottle` | Milk tile (no milk-carton symbol exists) |
| sparkling | `humidity`* | Sparkling tile |
| espresso | `cup.and.heat.waves` | Espresso tile |
| — | `cup.and.saucer` | Coffee tile (as the coffee log rows) |
| tea | `mug` | Tea tile (as the tea log rows) |
| milk | `waterbottle` | Milk tile |
| juice | `takeoutbag.and.cup.and.straw` | Juice, cola, cocktail |
| — | per drink | Every drink row has its own symbol, never its neighbour's (`DrinkPreset.symbol`, checked by `DrinkIconTests`): coffee `cup.and.heat.waves` / `mug` / `cup.and.saucer` alternating, cold brew `snowflake`, decaf `moon`; green tea and matcha `leaf`, herbal `laurel.leading`; soft drink `humidity`, energy `bolt`, smoothie `carrot`, sports drink `figure.run`; beer `mug`, wine `wineglass`, spirit `drop.halffull`; where nothing fits (instant coffee, kombucha, cider, other) the neutral `drop` |
| more | `ellipsis` | More… tile |
| menu | `menucard` | Menu mode in Photo |
| scan | `viewfinder` | Camera framing |
| chart | `chart.bar` | Today row in Add › Drink; Coach chart cards |
| lock | `lock` | UMEVA+ feature rows |

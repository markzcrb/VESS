import Foundation

/// The summary Coach gets with a question: targets, today's totals, the
/// last 7 days' averages, today's meals, habits, workouts and supplements,
/// every other metric (sleep, heart, stress, caffeine, body…), 30-day
/// series, and cycle data only when tracking and sharing are both on. Plain values,
/// whole numbers, no IDs. "What Coach sees" shows exactly this JSON.
nonisolated struct CoachContext: Codable, Equatable, Sendable {
    struct Targets: Codable, Equatable, Sendable {
        var kcal: Int
        var proteinG: Int
        var carbsG: Int
        var fatG: Int
        var waterMl: Int
        var steps: Int
    }

    struct Totals: Codable, Equatable, Sendable {
        var kcal: Int
        var proteinG: Int
        var carbsG: Int
        var fatG: Int
        var waterMl: Int
        /// `nil` without Apple Health.
        var steps: Int?
    }

    struct Week: Codable, Equatable, Sendable {
        /// Days with meals among the 7 before today.
        var daysLogged: Int
        var avgKcal: Int?
        var avgProteinG: Int?
        var avgWaterMl: Int?
        var avgSteps: Int?
    }

    struct Meal: Codable, Equatable, Sendable {
        var meal: String
        var name: String
        var kcal: Int
    }

    struct Workout: Codable, Equatable, Sendable {
        var date: String
        var type: String
        var minutes: Int?
        var kcal: Int?
    }

    struct Checklist: Codable, Equatable, Sendable {
        var done: [String]
        var open: [String]
    }

    /// Only with "Share Sober with Coach" on: the kind, the streak, the goal
    /// and this week's check-ins. Never the reason or a craving note.
    struct Sober: Codable, Equatable, Sendable {
        var kind: String
        var streakDays: Int
        var goalDays: Int?
        var checkInsThisWeek: [String: Int]

        enum CodingKeys: String, CodingKey {
            case kind, streakDays = "streak_days", goalDays = "goal_days", checkInsThisWeek = "check_ins_this_week"
        }
    }

    struct Cycle: Codable, Equatable, Sendable {
        var cycleDay: Int?
        /// The estimated window for the next period, if there is one.
        var nextPeriodFrom: String?
        var nextPeriodTo: String?
        var note: String
    }

    var date: String
    var time: String
    var name: String?
    var targets: Targets
    var today: Totals
    var last7Days: Week
    var mealsToday: [Meal]
    var habitsToday: Checklist
    var workoutsLast7Days: [Workout]
    var supplementsToday: Checklist
    var cycle: Cycle?
    /// Set (true) only when the user has switched on Pregnant in You › Body;
    /// absent otherwise. The Coach must not suggest losing weight.
    var pregnant: Bool? = nil
    /// Set only with "Share Sober with Coach" on and a tracker; absent otherwise.
    var sober: [Sober]? = nil
    /// Today's vitamins, minerals and the other fats from the logged foods,
    /// keyed with their unit ("vitamin_c_mg"); absent when no food has any.
    var micronutrientsToday: Micronutrients? = nil
    /// This week's strength sessions and planned days (`CoachWorkoutBlock`);
    /// absent when there are none. The server rule reads this key.
    var strength: CoachWorkoutBlock.Block? = nil

    struct Micronutrients: Codable, Equatable, Sendable {
        var values: [String: Double]
        /// Keys whose value leaves out foods without data.
        var partial: [String]?

        /// From a day's total (`NutrientTotals.total`); `nil` with no values.
        static func from(_ facts: NutritionFacts) -> Micronutrients? {
            var values: [String: Double] = [:]
            var partial: [String] = []
            for nutrient in Micronutrient.allCases {
                guard let value = facts.additional[nutrient.id] else { continue }
                let key = "\(nutrient.rawValue)_\(nutrient.unit == .micrograms ? "ug" : nutrient.unit.rawValue)"
                values[key] = (value * 100).rounded() / 100
                if facts.partialNutrients?.contains(nutrient.id) == true { partial.append(key) }
            }
            return values.isEmpty ? nil : Micronutrients(values: values, partial: partial.isEmpty ? nil : partial.sorted())
        }
    }

    /// P01: the diet ("pescatarian"), extra preferences, the EU-14 allergens
    /// (raw values) and the ingredients not eaten. Every food suggestion
    /// must follow these.
    var diet: String = Diet.noRestrictions.rawValue
    var prefer: [String] = []
    var allergens: [String] = []
    var avoid: [String] = []

    /// The 7 days before today, oldest first, already added up, so the
    /// Coach never has to: `nil` (JSON null) for a day without data. Steps
    /// come from Apple Health (absent without it); energy (kcal, drinks
    /// included), protein (g) and water (ml) from the log.
    var stepsByDay: [DayValue]? = nil
    var steps7dTotal: Int? = nil
    var steps7dAvgKnownDays: Int? = nil
    var energyByDay: [DayValue] = []
    var energy7dTotal: Int? = nil
    var energy7dAvgKnownDays: Int? = nil
    var proteinByDay: [DayValue] = []
    var protein7dTotal: Int? = nil
    var protein7dAvgKnownDays: Int? = nil
    var waterByDay: [DayValue] = []
    var water7dTotal: Int? = nil
    var water7dAvgKnownDays: Int? = nil

    /// Today and the 6 days before, counted exactly as the app's Week
    /// screens count them, so Coach's numbers match what the user sees:
    /// steps as Activity › Steps › Week (each day's whole count, today's
    /// so far; the average over days with data), energy as Energy's "Last 7
    /// days", protein as Macros' "Protein this week", water as Hydration's
    /// "Last 7 days". It includes today, so it changes minute to minute:
    /// the Coach function sends it uncached (`LIVE_KEYS`). The `*_by_day`
    /// and `*_7d_*` keys above stay the 7 days before today, for the cache.
    var thisWeek: ThisWeek? = nil

    struct ThisWeek: Codable, Equatable, Sendable {
        struct Metric: Codable, Equatable, Sendable {
            /// The week's sum, today so far included.
            var total: Int
            /// As the screen shows it; `nil` when it shows none ("Not
            /// enough days yet").
            var avgPerDay: Int?
            /// Days in the week with any data, today included.
            var daysWithData: Int
            /// Energy and water only: the screen's average leaves today
            /// out and needs 3 days; these are the days it counts.
            var avgDays: Int? = nil
            var avgExcludesToday: Bool? = nil
        }

        /// First and last day, "2026-10-29" to "2026-11-04".
        var from: String
        var to: String
        /// Absent without Apple Health.
        var steps: Metric?
        var energyKcal: Metric
        var proteinG: Metric
        var waterMl: Metric
    }

    /// One day's total; `value` is encoded as null when there's no data.
    struct DayValue: Codable, Equatable, Sendable {
        var date: String
        var value: Int?

        enum CodingKeys: String, CodingKey { case date, value }

        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(date, forKey: .date)
            try container.encode(value, forKey: .value)
        }
    }

    // Every other metric (CoachContextMetrics.swift).
    var carbs: Series? = nil
    var fat: Series? = nil
    var fiber: Series? = nil
    var sugar: Series? = nil
    var caffeine: Caffeine? = nil
    var drinksToday: [DrinkCount] = []
    var workouts: WorkoutTotals? = nil
    var activeEnergy: Series? = nil
    var sleep: Sleep? = nil
    var restingHr: Vital? = nil
    var hrv: Vital? = nil
    var stress: Stress? = nil
    var body: Body? = nil
    var habitsCompletion7dPct: Int? = nil
    var plannedMealsToday: [Meal] = []
    var pantryUseSoon: [String] = []
    var last30Days: Month? = nil

    enum CodingKeys: String, CodingKey {
        case date, time, name, targets, today, cycle, pregnant, sober, diet, prefer, allergens, avoid
        case micronutrientsToday = "micronutrients_today", strength
        case carbs, fat, fiber, sugar, caffeine, workouts, sleep, hrv, stress, body
        case drinksToday = "drinks_today", activeEnergy = "active_energy", restingHr = "resting_hr"
        case habitsCompletion7dPct = "habits_completion_7d_pct", plannedMealsToday = "planned_meals_today"
        case pantryUseSoon = "pantry_use_soon", last30Days = "last_30_days"
        case stepsByDay = "steps_by_day", steps7dTotal = "steps_7d_total", steps7dAvgKnownDays = "steps_7d_avg_known_days"
        case energyByDay = "energy_by_day", energy7dTotal = "energy_7d_total", energy7dAvgKnownDays = "energy_7d_avg_known_days"
        case proteinByDay = "protein_by_day", protein7dTotal = "protein_7d_total", protein7dAvgKnownDays = "protein_7d_avg_known_days"
        case waterByDay = "water_by_day", water7dTotal = "water_7d_total", water7dAvgKnownDays = "water_7d_avg_known_days"
        case last7Days = "last_7_days"
        case thisWeek = "this_week"
        case mealsToday = "meals_today"
        case habitsToday = "habits_today"
        case workoutsLast7Days = "workouts_last_7_days"
        case supplementsToday = "supplements_today"
    }
}

/// What the builder reads. Kept plain so the rule is testable.
nonisolated struct CoachContextInput: Sendable {
    var now: Date
    var calendar: Calendar
    var name: String?
    var targets: NutritionTargets
    var waterTargetMilliliters: Double
    var stepsTarget: Int
    /// Food entries covering at least today and the 7 days before.
    var entries: [FoodLogEntry]
    var drinks: [HydrationLog]
    /// `nil` without Apple Health.
    var hourlySteps: [HourlyValue]?
    var habitsDone: [String]
    var habitsOpen: [String]
    var workouts: [Workout]
    var supplementsTaken: [String]
    var supplementsDue: [String]
    /// Only set when cycle tracking AND "Share cycle with Coach" are on.
    var cycle: CycleShare?
    /// You › Body › Pregnant.
    var pregnant = false
    /// Only set when "Share Sober with Coach" is on (`CoachSettings`).
    var sober: [SoberShare] = []
    /// P01 and the allergens.
    var preferences = NutritionPreferences()
    var allergens: Set<Allergen> = []
    /// Apple Health, for sleep, heart, stress, active energy and weight.
    var health: HealthSnapshot? = nil
    var sleepTargetMinutes = 480
    /// The profile weight and when it was last saved.
    var weightKilograms: Double? = nil
    var weightSavedAt: Date? = nil
    var goalWeightKilograms: Double? = nil
    /// `nil` when BMI is hidden.
    var bmi: Double? = nil
    /// Share of listed habit-days done over the 7 days before today, 0...1.
    var habitCompletion7d: Double? = nil
    var plannedMealsToday: [PlannedMeal] = []
    /// Pantry items to use soon (today to 3 days, or past their date).
    var pantryUseSoon: [String] = []
    /// This week's strength block (`CoachWorkoutBlock.build`), already capped.
    var strength: CoachWorkoutBlock.Block? = nil

    struct CycleShare: Sendable {
        var cycleDay: Int?
        var nextPeriod: DateInterval?
    }

    struct SoberShare: Sendable {
        var kind: SoberKind
        var streakDays: Int
        var goalDays: Int?
        var checkInsThisWeek: [SoberEvent.Mood: Int]
    }
}

nonisolated enum CoachContextBuilder {
    /// The JSON stays under this many characters, the server's limit.
    static let maxCharacters = 16_000

    static func build(_ input: CoachContextInput) -> CoachContext {
        let calendar = input.calendar
        let today = calendar.startOfDay(for: input.now)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? today
        let weekStart = calendar.date(byAdding: .day, value: -7, to: today) ?? today

        let todayEntries = input.entries.filter { $0.loggedAt >= today && $0.loggedAt < tomorrow && $0.loggedAt <= input.now }
        let todayDrinks = input.drinks.filter { $0.loggedAt >= today && $0.loggedAt < tomorrow && $0.loggedAt <= input.now }
        let food = todayEntries.map(\.nutrition).total

        // The 7 days before today: averages over the days with meals.
        let weekEntries = input.entries.filter { $0.loggedAt >= weekStart && $0.loggedAt < today }
        let byDay = Dictionary(grouping: weekEntries) { calendar.startOfDay(for: $0.loggedAt) }
        let weekDrinks = input.drinks.filter { $0.loggedAt >= weekStart && $0.loggedAt < today }
        let drinksByDay = Dictionary(grouping: weekDrinks) { calendar.startOfDay(for: $0.loggedAt) }
        let dayKcal = byDay.map { day, entries in
            entries.map(\.nutrition).total.calories + (drinksByDay[day] ?? []).reduce(0) { $0 + $1.energyCalories }
        }
        let dayProtein = byDay.map { day, entries in
            entries.map(\.nutrition).total.proteinGrams + (drinksByDay[day] ?? []).macroTotals.protein
        }
        let dayWater = drinksByDay.values.map { $0.reduce(0) { $0 + $1.hydrationMilliliters } }

        // The actual count so far: HealthKit's current-hour bucket already
        // holds only the steps up to now, so it counts in full, not in
        // proportion to the minutes gone (that's `total(upTo:)`, for past
        // days at the same time). Hours that haven't started don't count.
        let steps = input.hourlySteps.flatMap { hourly in
            ActivityTrends.total(hourly.filter { $0.start <= input.now }, on: input.now, calendar: calendar)
        }
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today) ?? today
        let weekSteps = input.hourlySteps.flatMap {
            ActivityTrends.average(ActivityTrends.dailyTotals($0, days: 7, endingOn: yesterday, calendar: calendar))
        }

        let meals = todayEntries.sorted { $0.loggedAt < $1.loggedAt }.map {
            CoachContext.Meal(meal: $0.mealType.rawValue, name: $0.foodName, kcal: round($0.nutrition.calories))
        }
        let workouts = input.workouts
            .compactMap { workout -> (Date, Workout)? in
                guard let end = workout.completedAt, end >= weekStart, end <= input.now else { return nil }
                return (end, workout)
            }
            .sorted { $0.0 > $1.0 }
            .map { end, workout in
                CoachContext.Workout(
                    date: day(end, calendar: calendar),
                    type: workout.type.rawValue,
                    minutes: workout.durationMinutes,
                    kcal: workout.activeEnergyKilocalories.map(round)
                )
            }

        let context = CoachContext(
            date: day(input.now, calendar: calendar),
            time: clock(input.now, calendar: calendar),
            name: input.name?.isEmpty == false ? input.name : nil,
            targets: .init(
                kcal: round(input.targets.calories), proteinG: round(input.targets.proteinGrams),
                carbsG: round(input.targets.carbohydrateGrams), fatG: round(input.targets.fatGrams),
                waterMl: round(input.waterTargetMilliliters), steps: input.stepsTarget
            ),
            today: .init(
                kcal: round(food.calories + todayDrinks.reduce(0) { $0 + $1.energyCalories }),
                proteinG: round(food.proteinGrams + todayDrinks.macroTotals.protein),
                carbsG: round(food.carbohydrateGrams + todayDrinks.macroTotals.carbs),
                fatG: round(food.fatGrams + todayDrinks.macroTotals.fat),
                waterMl: round(todayDrinks.reduce(0) { $0 + $1.hydrationMilliliters }),
                steps: steps.map(round)
            ),
            last7Days: .init(
                daysLogged: byDay.count,
                avgKcal: average(dayKcal).map(round),
                avgProteinG: average(dayProtein).map(round),
                avgWaterMl: average(dayWater).map(round),
                avgSteps: weekSteps.map(round)
            ),
            mealsToday: meals,
            habitsToday: .init(done: input.habitsDone, open: input.habitsOpen),
            workoutsLast7Days: workouts,
            supplementsToday: .init(done: input.supplementsTaken, open: input.supplementsDue),
            cycle: input.cycle.map { share in
                .init(
                    cycleDay: share.cycleDay,
                    nextPeriodFrom: share.nextPeriod.map { day($0.start, calendar: calendar) },
                    nextPeriodTo: share.nextPeriod.map { day($0.end, calendar: calendar) },
                    note: "Estimate from logged periods, not a medical prediction."
                )
            },
            pregnant: input.pregnant ? true : nil
        )
        var result = context
        result.diet = input.preferences.diet.rawValue
        result.prefer = input.preferences.alsoPrefer.map(\.rawValue).sorted()
        result.allergens = input.allergens.map(\.rawValue).sorted()
        result.avoid = input.preferences.avoidIngredients
        result.sober = input.sober.isEmpty ? nil : input.sober.map { share in
            .init(kind: share.kind.rawValue, streakDays: share.streakDays, goalDays: share.goalDays,
                  checkInsThisWeek: Dictionary(uniqueKeysWithValues: share.checkInsThisWeek.map { ($0.key.rawValue, $0.value) }))
        }

        // The 7 days before today, oldest first.
        let days = (1...7).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
        func series(_ value: (Date) -> Double?) -> (days: [CoachContext.DayValue], total: Int?, average: Int?) {
            let values = days.map { (day: $0, value: value($0)) }
            let known = values.compactMap(\.value)
            return (
                values.map { .init(date: Self.day($0.day, calendar: calendar), value: $0.value.map(round)) },
                known.isEmpty ? nil : round(known.reduce(0, +)),
                average(known).map(round)
            )
        }
        if let hourly = input.hourlySteps {
            let steps = series { ActivityTrends.total(hourly, on: $0, calendar: calendar) }
            (result.stepsByDay, result.steps7dTotal, result.steps7dAvgKnownDays) = (steps.days, steps.total, steps.average)
        }
        let energy = series { day in
            guard let entries = byDay[day] else { return nil }
            return entries.map(\.nutrition).total.calories + (drinksByDay[day] ?? []).reduce(0) { $0 + $1.energyCalories }
        }
        (result.energyByDay, result.energy7dTotal, result.energy7dAvgKnownDays) = (energy.days, energy.total, energy.average)
        let protein = series { day in
            byDay[day].map { $0.map(\.nutrition).total.proteinGrams + (drinksByDay[day] ?? []).macroTotals.protein }
        }
        (result.proteinByDay, result.protein7dTotal, result.protein7dAvgKnownDays) = (protein.days, protein.total, protein.average)
        result.thisWeek = thisWeek(input, today: today)
        let water = series { drinksByDay[$0].map { $0.reduce(0) { $0 + $1.hydrationMilliliters } } }
        (result.waterByDay, result.water7dTotal, result.water7dAvgKnownDays) = (water.days, water.total, water.average)
        addMetrics(&result, input: input)
        // Already consented nutrition data: what today's foods add up to.
        result.micronutrientsToday = .from(NutrientTotals.total(todayEntries.map(\.nutrition)))
        result.strength = input.strength
        return fitted(result)
    }

    /// Compact JSON with snake_case keys, sorted for a stable result.
    static func json(_ context: CoachContext) -> Data {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return (try? encoder.encode(context)) ?? Data("{}".utf8)
    }

    /// The same JSON, indented, for "What Coach sees".
    static func readableJSON(_ context: CoachContext) -> String {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        encoder.outputFormatting = [.sortedKeys, .prettyPrinted, .withoutEscapingSlashes]
        return (try? encoder.encode(context)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
    }

    static func characters(_ context: CoachContext) -> Int {
        String(decoding: json(context), as: UTF8.self).count
    }

    /// Drops detail before totals when the summary is too long: the 30-day
    /// series first, then workouts, meals and long names.
    static func fitted(_ context: CoachContext) -> CoachContext {
        var context = context
        while characters(context) > maxCharacters {
            if context.micronutrientsToday != nil {
                context.micronutrientsToday = nil
            } else if context.last30Days != nil {
                context.last30Days = nil
            } else if context.pantryUseSoon.count > 5 {
                context.pantryUseSoon = Array(context.pantryUseSoon.prefix(5))
            } else if context.workoutsLast7Days.count > 3 {
                context.workoutsLast7Days.removeLast()
            } else if context.mealsToday.count > 5 {
                context.mealsToday.removeFirst()
            } else if context.mealsToday.contains(where: { $0.name.count > 40 }) {
                context.mealsToday = context.mealsToday.map { var meal = $0; meal.name = String(meal.name.prefix(40)); return meal }
            } else if !context.workoutsLast7Days.isEmpty {
                context.workoutsLast7Days.removeLast()
            } else if !context.mealsToday.isEmpty {
                context.mealsToday.removeFirst()
            } else if context.habitsToday.done.count + context.habitsToday.open.count > 0 {
                context.habitsToday = .init(done: Array(context.habitsToday.done.prefix(5)), open: Array(context.habitsToday.open.prefix(5)))
                if characters(context) > maxCharacters { context.habitsToday = .init(done: [], open: []) }
            } else {
                context.supplementsToday = .init(done: [], open: [])
                break
            }
        }
        return context
    }

    /// Today and the 6 days before, with each Week screen's own functions:
    /// Steps (`ActivityTrends.dailyTotals` / `average`), Energy and Macros
    /// (`IntakeAnalysis.dailyTotals` with the drinks' energy; Energy's
    /// `weekAverage`, Macros' `average`), Hydration (`HydrationBreakdown`).
    static func thisWeek(_ input: CoachContextInput, today: Date) -> CoachContext.ThisWeek {
        let calendar = input.calendar
        let now = input.now
        let first = calendar.date(byAdding: .day, value: -6, to: today) ?? today

        let steps = input.hourlySteps.map { hourly -> CoachContext.ThisWeek.Metric in
            let totals = ActivityTrends.dailyTotals(hourly, days: 7, endingOn: now, calendar: calendar)
            let known = totals.compactMap(\.value)
            return .init(total: round(known.reduce(0, +)), avgPerDay: ActivityTrends.average(totals).map(round), daysWithData: known.count)
        }

        let intake = IntakeAnalysis.dailyTotals(input.entries, extra: input.drinks.drinkEnergy, endingOn: now, days: 7, calendar: calendar)
        let logged = intake.filter(\.hasEntries)
        let energyAverage = IntakeAnalysis.weekAverage(intake, today: now, calendar: calendar)
        let energy: CoachContext.ThisWeek.Metric = switch energyAverage {
        case .average(let calories, let days):
            .init(total: round(intake.reduce(0) { $0 + $1.nutrition.calories }), avgPerDay: round(calories),
                  daysWithData: logged.count, avgDays: days, avgExcludesToday: true)
        case .notEnough(let days):
            .init(total: round(intake.reduce(0) { $0 + $1.nutrition.calories }), avgPerDay: nil,
                  daysWithData: logged.count, avgDays: days, avgExcludesToday: true)
        }
        let protein = CoachContext.ThisWeek.Metric(
            total: round(intake.reduce(0) { $0 + $1.nutrition.proteinGrams }),
            avgPerDay: IntakeAnalysis.average(intake, \.proteinGrams).map(round),
            daysWithData: logged.count
        )

        let hydration = HydrationBreakdown.dailyTotals(input.drinks, days: 7, endingOn: now, calendar: calendar)
        let waterAverage = HydrationBreakdown.weekAverage(hydration, today: now, calendar: calendar)
        let water = CoachContext.ThisWeek.Metric(
            total: round(hydration.reduce(0) { $0 + $1.countedMilliliters }),
            avgPerDay: waterAverage.map { round($0.milliliters) },
            daysWithData: hydration.filter(\.hasDrinks).count,
            avgDays: waterAverage?.days ?? hydration.filter { $0.hasDrinks && !calendar.isDate($0.day, inSameDayAs: now) }.count,
            avgExcludesToday: true
        )

        return .init(from: day(first, calendar: calendar), to: day(today, calendar: calendar),
                     steps: steps, energyKcal: energy, proteinG: protein, waterMl: water)
    }

    private static func round(_ value: Double) -> Int { Int(value.rounded()) }

    private static func average(_ values: [Double]) -> Double? {
        values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }

    private static func day(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    private static func clock(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
    }
}

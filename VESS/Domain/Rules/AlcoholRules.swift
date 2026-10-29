import Foundation

/// A01 Alcohol: grams and standard drinks, and the summaries the page shows.
/// Facts only: there is no target, no score and no judgement here.
///
/// - grams of alcohol = ml × ABV × 0.789 (the density of ethanol);
/// - one standard drink = 10 g;
/// - kcal come from the logged drink (`HydrationLog.alcoholCalories`).
nonisolated enum AlcoholRules {
    static let gramsPerStandardDrink = StandardDrink.grams
    static let ethanolDensity = StandardDrink.ethanolDensity

    static func grams(milliliters: Double, percentByVolume: Double) -> Double {
        max(milliliters, 0) * max(percentByVolume, 0) / 100 * ethanolDensity
    }

    static func standardDrinks(grams: Double) -> Double {
        grams / gramsPerStandardDrink
    }

    /// The strength a log was drunk at, from its grams and volume.
    static func percentByVolume(grams: Double, milliliters: Double) -> Double? {
        guard milliliters > 0, grams > 0 else { return nil }
        return grams / (milliliters * ethanolDensity) * 100
    }

    /// How much of a drink at `percentByVolume` is one standard drink.
    static func millilitersForOneDrink(percentByVolume: Double) -> Double {
        guard percentByVolume > 0 else { return 0 }
        return gramsPerStandardDrink / (percentByVolume / 100 * ethanolDensity)
    }

    /// The alcoholic logs, with their grams (0 for an old log saved
    /// before alcohol was tracked).
    static func alcoholic(_ logs: [HydrationLog]) -> [HydrationLog] {
        logs.filter(\.isAlcoholic)
    }

    static func drinks(_ log: HydrationLog) -> Double {
        standardDrinks(grams: log.alcoholGrams ?? 0)
    }

    // MARK: Days

    struct Day: Hashable, Sendable {
        let day: Date
        let drinks: Double
        let calories: Double
        var isAlcoholFree: Bool { drinks <= 0 }
    }

    /// The `count` calendar days ending on `today`, oldest first.
    static func days(_ logs: [HydrationLog], count: Int, endingOn today: Date, calendar: Calendar) -> [Day] {
        let last = calendar.startOfDay(for: today)
        let alcohol = alcoholic(logs)
        return (0..<count).reversed().compactMap { back in
            guard let day = calendar.date(byAdding: .day, value: -back, to: last) else { return nil }
            let dayLogs = alcohol.filter { calendar.isDate($0.loggedAt, inSameDayAs: day) }
            return Day(day: day, drinks: dayLogs.reduce(0) { $0 + drinks($1) }, calories: dayLogs.reduce(0) { $0 + $1.alcoholCalories })
        }
    }

    /// The hero: drinks over the days, days with and without.
    struct Period: Hashable, Sendable {
        let days: [Day]
        var totalDrinks: Double { days.reduce(0) { $0 + $1.drinks } }
        var drinkingDays: Int { days.filter { !$0.isAlcoholFree }.count }
        var alcoholFreeDays: Int { days.filter(\.isAlcoholFree).count }
        var calories: Double { days.reduce(0) { $0 + $1.calories } }
    }

    static func period(_ logs: [HydrationLog], days count: Int, endingOn today: Date, calendar: Calendar) -> Period {
        Period(days: days(logs, count: count, endingOn: today, calendar: calendar))
    }

    /// Last 30 days: average drinks per week (30 days are 30/7 weeks).
    static func averagePerWeek(_ period: Period) -> Double {
        guard !period.days.isEmpty else { return 0 }
        return period.totalDrinks / (Double(period.days.count) / 7)
    }

    /// The drink logged most often (by name); the latest wins a tie.
    static func mostLogged(_ logs: [HydrationLog]) -> String? {
        let alcohol = alcoholic(logs)
        let counts = Dictionary(grouping: alcohol, by: \.drinkName)
        return counts.max { lhs, rhs in
            lhs.value.count == rhs.value.count
                ? (lhs.value.map(\.loggedAt).max() ?? .distantPast) < (rhs.value.map(\.loggedAt).max() ?? .distantPast)
                : lhs.value.count < rhs.value.count
        }?.key
    }

    // MARK: Weeks

    struct Week: Hashable, Sendable {
        let start: Date
        /// The calendar's week number ("38").
        let number: Int
        let drinks: Double
    }

    /// The `count` calendar weeks ending with the one holding `today`, oldest first.
    static func weeks(_ logs: [HydrationLog], count: Int, endingOn today: Date, calendar: Calendar) -> [Week] {
        guard let current = calendar.dateInterval(of: .weekOfYear, for: today)?.start else { return [] }
        let alcohol = alcoholic(logs)
        return (0..<count).reversed().compactMap { back in
            guard let start = calendar.date(byAdding: .weekOfYear, value: -back, to: current),
                  let end = calendar.date(byAdding: .weekOfYear, value: 1, to: start) else { return nil }
            let weekLogs = alcohol.filter { $0.loggedAt >= start && $0.loggedAt < end }
            return Week(start: start, number: calendar.component(.weekOfYear, from: start), drinks: weekLogs.reduce(0) { $0 + drinks($1) })
        }
    }
}

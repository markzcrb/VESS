import Foundation

/// F01 "What makes {score}": the Fuel score's own parts, weights and values,
/// in points that add up to the score exactly.
nonisolated extension FuelScore {
    struct Part: Equatable, Sendable {
        enum Kind: CaseIterable, Sendable {
            case energy, protein, hydration, regularity
        }

        let kind: Kind
        /// The part's own score, 0...1.
        let score: Double
        /// What it adds to the score.
        let points: Int
        /// The most it can add today (the weights rescale without regularity).
        let maxPoints: Int
    }

    /// The parts in the score today, in order. Points are rounded so they
    /// sum to `value`, and the maxima to 100 (largest remainder); a part
    /// never shows more points than its maximum.
    var parts: [Part] {
        var entries: [(kind: Part.Kind, weight: Double, score: Double)] = [
            (.energy, Self.energyWeight, components.energy),
            (.protein, Self.proteinWeight, components.protein),
            (.hydration, Self.hydrationWeight, components.hydration),
        ]
        if let regularity = components.regularity {
            entries.append((.regularity, Self.regularityWeight, regularity))
        }
        let total = entries.reduce(0) { $0 + $1.weight }
        let maxima = Self.apportion(entries.map { $0.weight / total * 100 }, to: 100)
        var points = Self.apportion(entries.map { $0.weight / total * 100 * $0.score }, to: value)
        // Rounding can give a full part one point over its maximum; move it
        // to the part with the most room left.
        for index in points.indices where points[index] > maxima[index] {
            let extra = points[index] - maxima[index]
            points[index] = maxima[index]
            if let other = points.indices.filter({ $0 != index && points[$0] < maxima[$0] }).max(by: { maxima[$0] - points[$0] < maxima[$1] - points[$1] }) {
                points[other] += extra
            }
        }
        return entries.indices.map { Part(kind: entries[$0].kind, score: entries[$0].score, points: points[$0], maxPoints: maxima[$0]) }
    }

    /// Whole numbers that sum to `total`: floor each, then give the rest to
    /// the largest remainders (earlier parts first on a tie).
    static func apportion(_ values: [Double], to total: Int) -> [Int] {
        var result = values.map { Int($0.rounded(.down)) }
        let remainders = values.enumerated().sorted { lhs, rhs in
            let a = lhs.element - lhs.element.rounded(.down), b = rhs.element - rhs.element.rounded(.down)
            return a == b ? lhs.offset < rhs.offset : a > b
        }
        var left = total - result.reduce(0, +)
        for item in remainders where left > 0 {
            result[item.offset] += 1
            left -= 1
        }
        return result
    }

    /// The score for any day, built the way Today builds it: that day's food
    /// and drinks against the profile's targets, regularity from the 14 days
    /// before it. `nil` for a day without food.
    static func day(
        _ day: Date,
        entries: [FoodLogEntry],
        drinks: [HydrationLog],
        targets: NutritionTargets,
        waterTargetMilliliters: Double,
        now: Date,
        calendar: Calendar
    ) -> FuelScore? {
        let start = calendar.startOfDay(for: day)
        let dayEntries = entries.filter { calendar.isDate($0.loggedAt, inSameDayAs: day) }
        let historyStart = calendar.date(byAdding: .day, value: -MealRegularity.historyDays, to: start) ?? start
        let history = entries.filter { $0.loggedAt >= historyStart && $0.loggedAt < start }
        let summary = DaySummary(
            entries: dayEntries,
            hydrationLogs: drinks.filter { calendar.isDate($0.loggedAt, inSameDayAs: day) },
            targets: targets,
            waterTargetMilliliters: waterTargetMilliliters,
            day: day,
            now: now,
            calendar: calendar
        )
        return FuelScore(
            summary: summary,
            hasLoggedFood: !dayEntries.isEmpty,
            regularity: MealRegularity.dayProgress(today: dayEntries, history: history, calendar: calendar)
        )
    }
}

/// A part's level on F01: the same bands as meal regularity, on the
/// part's own score (optimal from 85 %, sufficient from 60 %).
nonisolated extension StatusLevel {
    static func fuelPart(_ score: Double) -> StatusLevel {
        regularity(score)
    }
}

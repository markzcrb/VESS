import Foundation

/// W01 "What counted": a day's drinks in groups, each with what was drunk
/// and what counted toward water. The counted amount is the sum of each
/// log's `hydrationMilliliters`, so it follows the share captured when the
/// drink was logged (the user's own setting at the time); nothing here
/// assumes a share.
nonisolated struct HydrationBreakdown: Sendable {
    /// The rows of "What counted", in this order.
    enum Group: CaseIterable, Sendable {
        case water, tea, coffee, other, alcohol

        init(_ type: DrinkType) {
            switch type {
            case .water: self = .water
            case .tea: self = .tea
            case .coffee: self = .coffee
            case .alcohol: self = .alcohol
            case .juice, .softDrink, .energyDrink, .custom: self = .other
            }
        }
    }

    struct Row: Hashable, Sendable {
        let group: Group
        /// What was drunk.
        let volumeMilliliters: Double
        /// What counted toward water.
        let countedMilliliters: Double

        /// The share that counted, 0–100, rounded to whole percent.
        var countedPercent: Int {
            guard volumeMilliliters > 0 else { return 0 }
            return Int((countedMilliliters / volumeMilliliters * 100).rounded())
        }

        /// Alcohol and anything set to 0 %.
        var countsNothing: Bool { countedMilliliters <= 0 }
    }

    /// Groups with at least one drink, in `Group` order.
    let rows: [Row]

    init(logs: [HydrationLog]) {
        rows = Group.allCases.compactMap { group in
            let groupLogs = logs.filter { Group($0.drinkType) == group }
            guard !groupLogs.isEmpty else { return nil }
            return Row(
                group: group,
                volumeMilliliters: groupLogs.reduce(0) { $0 + $1.volumeMilliliters },
                countedMilliliters: groupLogs.reduce(0) { $0 + $1.hydrationMilliliters }
            )
        }
    }

    /// Total counted toward water: the same sum `HydrationProgress` uses.
    var countedMilliliters: Double { rows.reduce(0) { $0 + $1.countedMilliliters } }

    /// One day's counted water for the 7-day bars and History.
    struct DayTotal: Hashable, Sendable {
        let day: Date
        let countedMilliliters: Double
        let hasDrinks: Bool
    }

    /// The `days` calendar days ending on `today`, oldest first.
    static func dailyTotals(_ logs: [HydrationLog], days: Int, endingOn today: Date, calendar: Calendar) -> [DayTotal] {
        let last = calendar.startOfDay(for: today)
        return (0..<days).reversed().compactMap { back in
            guard let day = calendar.date(byAdding: .day, value: -back, to: last) else { return nil }
            let dayLogs = logs.filter { calendar.isDate($0.loggedAt, inSameDayAs: day) }
            return DayTotal(day: day, countedMilliliters: dayLogs.reduce(0) { $0 + $1.hydrationMilliliters }, hasDrinks: !dayLogs.isEmpty)
        }
    }

    /// Days needed for an average, as on the Energy screen.
    static let daysForAverage = 3

    /// Average counted per day over the days with a drink logged, not
    /// counting `today` (still in progress). `nil` with fewer than 3.
    static func weekAverage(_ totals: [DayTotal], today: Date, calendar: Calendar) -> (milliliters: Double, days: Int)? {
        let past = totals.filter { $0.hasDrinks && !calendar.isDate($0.day, inSameDayAs: today) }
        guard past.count >= daysForAverage else { return nil }
        return (past.reduce(0) { $0 + $1.countedMilliliters } / Double(past.count), past.count)
    }
}

import Foundation

/// The training week (Figma R07): what each weekday holds, the same every
/// week. Stored on this iPhone only, cleared by Delete all data and part of
/// the export. A day holds a strength template or a simple planned activity
/// (a name and minutes, not tracked); a day without an entry is rest.
nonisolated struct TrainingPlan: Codable, Hashable, Sendable {
    nonisolated enum Item: Codable, Hashable, Sendable {
        case template(UUID)
        /// "Easy walk", 40 minutes. `minutes` is `nil` when none was entered.
        case activity(name: String, minutes: Int?)
    }

    nonisolated struct Day: Codable, Hashable, Sendable {
        /// `Calendar.component(.weekday, …)` numbering: 1 = Sunday … 7 = Saturday,
        /// so the plan reads the same whichever day the user's week starts on.
        var weekday: Int
        var item: Item
    }

    var days: [Day] = []

    func item(on weekday: Int) -> Item? {
        days.first { $0.weekday == weekday }?.item
    }

    /// `nil` makes the day a rest day.
    mutating func set(_ item: Item?, on weekday: Int) {
        days.removeAll { $0.weekday == weekday }
        if let item { days.append(Day(weekday: weekday, item: item)) }
        days.sort { $0.weekday < $1.weekday }
    }
}

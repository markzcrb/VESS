import Foundation

/// S01: the streak, milestones, the calendar, money kept and units not used,
/// the sleep-and-recovery rule and the check-in pattern. Pure; counts days
/// on the calendar, so the start day is day 1.
nonisolated enum SoberRules {
    static let milestones = [1, 7, 14, 30, 60, 90, 180, 365]
    static let goalOptions = [7, 14, 30, 60, 90, 180, 365]

    // MARK: Streak

    /// The first day of the current streak: the start, or the day after the
    /// last slip.
    static func streakStart(_ tracker: SoberTracker, events: [SoberEvent], calendar: Calendar) -> Date {
        let start = calendar.startOfDay(for: tracker.startDate)
        let lastSlip = events.filter { $0.trackerID == tracker.id && $0.isSlip }.map { calendar.startOfDay(for: $0.date) }.max()
        guard let lastSlip, let after = calendar.date(byAdding: .day, value: 1, to: lastSlip), after > start else { return start }
        return after
    }

    /// Days in the streak, the first day counting as 1; 0 on the day of a slip.
    static func streakDays(_ tracker: SoberTracker, events: [SoberEvent], now: Date, calendar: Calendar) -> Int {
        let first = streakStart(tracker, events: events, calendar: calendar)
        let today = calendar.startOfDay(for: now)
        guard first <= today else { return 0 }
        return (calendar.dateComponents([.day], from: first, to: today).day ?? 0) + 1
    }

    struct Milestone: Hashable, Sendable {
        let days: Int
        /// The day it is (or will be) reached in this streak.
        let date: Date
        let isReached: Bool
    }

    static func milestones(_ tracker: SoberTracker, events: [SoberEvent], now: Date, calendar: Calendar) -> [Milestone] {
        let first = streakStart(tracker, events: events, calendar: calendar)
        let streak = streakDays(tracker, events: events, now: now, calendar: calendar)
        return milestones.map { days in
            Milestone(days: days, date: calendar.date(byAdding: .day, value: days - 1, to: first) ?? first, isReached: streak >= days)
        }
    }

    /// The next milestone not yet reached and how many days away it is.
    static func nextMilestone(_ tracker: SoberTracker, events: [SoberEvent], now: Date, calendar: Calendar) -> (days: Int, inDays: Int)? {
        let streak = streakDays(tracker, events: events, now: now, calendar: calendar)
        guard let next = milestones.first(where: { $0 > streak }) else { return nil }
        return (next, next - streak)
    }

    // MARK: Calendar

    enum DayState: Hashable, Sendable {
        case beforeStart, slip, sober, today, future
    }

    static func state(of day: Date, tracker: SoberTracker, events: [SoberEvent], now: Date, calendar: Calendar) -> DayState {
        let day = calendar.startOfDay(for: day)
        let today = calendar.startOfDay(for: now)
        if day > today { return .future }
        if day < calendar.startOfDay(for: tracker.startDate) { return .beforeStart }
        if events.contains(where: { $0.trackerID == tracker.id && $0.isSlip && calendar.isDate($0.date, inSameDayAs: day) }) { return .slip }
        return day == today ? .today : .sober
    }

    // MARK: Kept and not used

    /// `baselinePerWeek × weeks in the streak`; `nil` without a baseline.
    static func unitsNotUsed(_ tracker: SoberTracker, baselinePerWeek: Double?, events: [SoberEvent], now: Date, calendar: Calendar) -> Double? {
        guard let baseline = baselinePerWeek, baseline > 0 else { return nil }
        let weeks = Double(streakDays(tracker, events: events, now: now, calendar: calendar)) / 7
        return baseline * weeks
    }

    /// `baselinePerWeek × weeks in the streak × cost`; `nil` without a
    /// baseline or a cost.
    static func moneyKept(_ tracker: SoberTracker, baselinePerWeek: Double?, events: [SoberEvent], now: Date, calendar: Calendar) -> Double? {
        guard let cost = tracker.costPerUnit, cost > 0,
              let units = unitsNotUsed(tracker, baselinePerWeek: baselinePerWeek, events: events, now: now, calendar: calendar) else { return nil }
        return units * cost
    }

    /// Days the baseline is taken from, before the start.
    static let baselineDays = 28

    /// The baseline to use: the one asked in S02, or for alcohol the average
    /// standard drinks per week in the 4 weeks before the start, when any
    /// were logged.
    static func baselinePerWeek(_ tracker: SoberTracker, drinks: [HydrationLog], calendar: Calendar) -> Double? {
        if let asked = tracker.baselinePerWeek, asked > 0 { return asked }
        guard tracker.kind == .alcohol else { return nil }
        let start = calendar.startOfDay(for: tracker.startDate)
        guard let from = calendar.date(byAdding: .day, value: -baselineDays, to: start) else { return nil }
        let before = AlcoholRules.alcoholic(drinks).filter { $0.loggedAt >= from && $0.loggedAt < start }
        guard !before.isEmpty else { return nil }
        return before.reduce(0) { $0 + AlcoholRules.drinks($1) } / (Double(baselineDays) / 7)
    }

    // MARK: Sleep and recovery

    /// Days of Health data needed on each side of the start.
    static let recoveryDaysNeeded = 14

    struct Comparison: Hashable, Sendable {
        /// The 4 weeks before the start.
        let before: Double
        /// Since the start.
        let after: Double
    }

    /// Daily values compared before and after the start: only for kinds
    /// that compare recovery, and only with at least 14 days on each side.
    static func recovery(_ tracker: SoberTracker, daily: [(day: Date, value: Double)], now: Date, calendar: Calendar) -> Comparison? {
        guard tracker.kind.comparesRecovery else { return nil }
        let start = calendar.startOfDay(for: tracker.startDate)
        guard let from = calendar.date(byAdding: .day, value: -baselineDays, to: start) else { return nil }
        let before = daily.filter { $0.day >= from && $0.day < start }
        let after = daily.filter { $0.day >= start && $0.day <= now }
        guard Set(before.map { calendar.startOfDay(for: $0.day) }).count >= recoveryDaysNeeded,
              Set(after.map { calendar.startOfDay(for: $0.day) }).count >= recoveryDaysNeeded else { return nil }
        func mean(_ values: [(day: Date, value: Double)]) -> Double { values.reduce(0) { $0 + $1.value } / Double(values.count) }
        return Comparison(before: mean(before), after: mean(after))
    }

    // MARK: Check-ins

    /// Today's check-in, if any.
    static func checkIn(on day: Date, tracker: SoberTracker, events: [SoberEvent], calendar: Calendar) -> SoberEvent? {
        events.first { $0.trackerID == tracker.id && $0.mood != nil && calendar.isDate($0.date, inSameDayAs: day) }
    }

    /// Check-ins this calendar week, by mood.
    static func checkInsThisWeek(_ tracker: SoberTracker, events: [SoberEvent], now: Date, calendar: Calendar) -> [SoberEvent.Mood: Int] {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: now) else { return [:] }
        let moods = events.filter { $0.trackerID == tracker.id && week.contains($0.date) }.compactMap(\.mood)
        return Dictionary(grouping: moods, by: { $0 }).mapValues(\.count)
    }

    static func cravingsThisWeek(_ tracker: SoberTracker, events: [SoberEvent], now: Date, calendar: Calendar) -> Int {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: now) else { return 0 }
        return events.filter { $0.trackerID == tracker.id && $0.isCraving && week.contains($0.date) }.count
    }

    /// Check-ins needed before a pattern is shown.
    static let checkInsForPattern = 14

    /// From the user's own check-ins only: the weekday most often marked
    /// hard ("3 of 4 Fridays"), with at least 4 check-ins on it and 3 hard,
    /// and 14 check-ins in all.
    static func hardWeekday(_ tracker: SoberTracker, events: [SoberEvent], calendar: Calendar) -> (weekday: Int, hard: Int, of: Int)? {
        let checkIns = events.filter { $0.trackerID == tracker.id && $0.mood != nil }
        guard checkIns.count >= checkInsForPattern else { return nil }
        let byWeekday = Dictionary(grouping: checkIns) { calendar.component(.weekday, from: $0.date) }
        return byWeekday.compactMap { weekday, items -> (weekday: Int, hard: Int, of: Int)? in
            let hard = items.filter { $0.mood == .hard }.count
            guard items.count >= 4, hard >= 3 else { return nil }
            return (weekday, hard, items.count)
        }
        .max { Double($0.hard) / Double($0.of) < Double($1.hard) / Double($1.of) }
    }
}

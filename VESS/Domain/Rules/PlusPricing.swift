import Foundation

/// UMEVA+ prices and free trials, worked out from what the App Store's
/// products say (prices, introductory offers, eligibility). StoreKit stays
/// in the feature layer; nothing here is hard-coded per plan.
nonisolated enum PlusPricing {
    /// An offer's length as App Store Connect sets it: "P3D", "P1W".
    struct Period: Equatable, Sendable {
        enum Unit: Sendable { case day, week, month, year }
        let value: Int
        let unit: Unit

        /// Days from `start`: weeks are 7 days; months and years follow the
        /// calendar.
        func days(from start: Date, calendar: Calendar) -> Int {
            let component: Calendar.Component = switch unit {
            case .day: .day
            case .week: .weekOfYear
            case .month: .month
            case .year: .year
            }
            let first = calendar.startOfDay(for: start)
            guard let end = calendar.date(byAdding: component, value: value, to: first) else { return 0 }
            return calendar.dateComponents([.day], from: first, to: end).day ?? 0
        }
    }

    /// A free trial, `days` long.
    struct Trial: Equatable, Sendable {
        let days: Int
    }

    /// The trial to offer on a plan: its introductory offer, but only while
    /// the user is eligible (StoreKit's `isEligibleForIntroOffer`); none
    /// otherwise, so no card or button promises one.
    static func trial(offerDays: Int?, isEligible: Bool) -> Trial? {
        guard isEligible, let offerDays, offerDays > 0 else { return nil }
        return Trial(days: offerDays)
    }

    /// "58": what the annual plan saves against 12 monthly payments, in
    /// whole percent, rounded down so it never claims more than it saves.
    static func savingPercent(monthly: Decimal, annual: Decimal) -> Int {
        let year = monthly * 12
        guard year > 0, annual > 0, annual < year else { return 0 }
        var saving = (1 - annual / year) * 100
        var whole = Decimal()
        NSDecimalRound(&whole, &saving, 0, .down)
        return NSDecimalNumber(decimal: whole).intValue
    }

    /// The annual price over 12 months, to the cent: 39.99 › 3.33.
    static func perMonth(annual: Decimal) -> Decimal {
        var month = annual / 12
        var cents = Decimal()
        NSDecimalRound(&cents, &month, 2, .plain)
        return cents
    }

    /// The annual card's per-month line and saving badge, from the App
    /// Store's two prices. `nil` when either is missing: no line and no
    /// badge rather than numbers that aren't the App Store's.
    struct AnnualExtras: Equatable, Sendable {
        let perMonth: Decimal
        let savingPercent: Int
    }

    static func annualExtras(monthly: Decimal?, annual: Decimal?) -> AnnualExtras? {
        guard let monthly, let annual else { return nil }
        return AnnualExtras(perMonth: perMonth(annual: annual), savingPercent: savingPercent(monthly: monthly, annual: annual))
    }

    /// Days before the trial ends that its reminder comes: 1 for a trial of
    /// up to 3 days (Monthly), 2 for longer ones (Annual's week).
    static func reminderLeadDays(trialDays: Int) -> Int {
        trialDays <= 3 ? 1 : 2
    }

    /// The trial reminder: on day `trialDays − lead` counted from the day
    /// the trial starts (day 5 of 7, day 2 of 3), at 10:00, or when quiet
    /// hours end if they cover it; but always at least
    /// `minimumNoticeBeforeEnd` before the trial ends (the App Store's 24 h
    /// cancel cutoff, with margin). Too late, it moves earlier: to that
    /// point, or the last minute before quiet hours if they cover it.
    /// `nil` when that would be before the trial starts.
    struct Reminder: Equatable, Sendable {
        let date: Date
        /// What the reminder says is left: "ends in 2 days".
        let daysLeft: Int
    }

    static let minimumNoticeBeforeEnd: TimeInterval = 26 * 60 * 60

    /// `trialEndsAt`: the transaction's expiration date where known;
    /// otherwise `trialDays` after the start.
    static func trialReminder(trialStartedAt start: Date, trialDays: Int, trialEndsAt: Date? = nil,
                              quiet: QuietHours, calendar: Calendar) -> Reminder? {
        let lead = reminderLeadDays(trialDays: trialDays)
        let day = trialDays - lead
        guard day >= 1,
              let date = calendar.date(byAdding: .day, value: day, to: calendar.startOfDay(for: start)),
              let ten = calendar.date(bySettingHour: 10, minute: 0, second: 0, of: date),
              let end = trialEndsAt ?? calendar.date(byAdding: .day, value: trialDays, to: start)
        else { return nil }
        let latest = end.addingTimeInterval(-minimumNoticeBeforeEnd)
        var reminder = quiet.firstAllowed(atOrAfter: ten, calendar: calendar)
        if reminder > latest { reminder = quiet.lastAllowed(atOrBefore: latest, calendar: calendar) }
        guard reminder > start else { return nil }
        let daysLeft = calendar.dateComponents([.day], from: calendar.startOfDay(for: reminder), to: calendar.startOfDay(for: end)).day ?? lead
        return Reminder(date: reminder, daysLeft: max(1, daysLeft))
    }
}

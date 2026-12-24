import Foundation
import Testing
@testable import VESS

@Suite("UMEVA+ prices, trials and paywall copy")
struct PlusPricingTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Vienna") ?? .gmt
        return calendar
    }

    private func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute)) ?? .distantPast
    }

    // MARK: Saving and per month

    @Test("The saving against 12 months, rounded down: 6,99 € and 39,99 € save 52 %", arguments: [
        (Decimal(string: "6.99")!, Decimal(string: "39.99")!, 52),   // 52.32 %
        (Decimal(10), Decimal(string: "54.6")!, 54),                // 54.5 %, never 55
        (Decimal(10), Decimal(60), 50),                             // exactly 50 %
        (Decimal(10), Decimal(120), 0),                             // no saving
        (Decimal(10), Decimal(150), 0),                             // dearer: no saving claimed
        (Decimal(0), Decimal(string: "39.99")!, 0),                 // no monthly price
    ])
    func saving(monthly: Decimal, annual: Decimal, percent: Int) {
        #expect(PlusPricing.savingPercent(monthly: monthly, annual: annual) == percent)
    }

    @Test("The annual price per month, to the cent", arguments: [
        (Decimal(string: "39.99")!, Decimal(string: "3.33")!),
        (Decimal(12), Decimal(1)),
        (Decimal(string: "59.99")!, Decimal(string: "5")!),
    ])
    func perMonth(annual: Decimal, month: Decimal) {
        #expect(PlusPricing.perMonth(annual: annual) == month)
    }

    @Test("Without both App Store prices the annual card has no per-month line and no badge; with them, 3.33 and 52 %")
    func annualExtras() {
        #expect(PlusPricing.annualExtras(monthly: nil, annual: nil) == nil)
        #expect(PlusPricing.annualExtras(monthly: 6.99, annual: nil) == nil)
        #expect(PlusPricing.annualExtras(monthly: nil, annual: 39.99) == nil)
        #expect(PlusPricing.annualExtras(monthly: 6.99, annual: 39.99) == .init(perMonth: Decimal(string: "3.33")!, savingPercent: 52))
    }

    @Test("Offer periods in days: P3D is 3, P1W is 7, P1M follows the calendar")
    func periodDays() {
        let start = date(4, 9)
        #expect(PlusPricing.Period(value: 3, unit: .day).days(from: start, calendar: calendar) == 3)
        #expect(PlusPricing.Period(value: 1, unit: .week).days(from: start, calendar: calendar) == 7)
        #expect(PlusPricing.Period(value: 1, unit: .month).days(from: start, calendar: calendar) == 30) // 4 Nov › 4 Dec
    }

    // MARK: Eligibility

    @Test("Eligible: the trial, its line on the card and Start free trial")
    func eligible() throws {
        let trial = try #require(PlusPricing.trial(offerDays: 7, isEligible: true))
        let annual = PlusPlanCopy(billing: .yearly, price: "39,99 €", trial: trial)
        #expect(annual.trialLine == "7 days free, then 39,99 € a year")
        #expect(annual.periodLine == "Billed yearly", "the trial is in the timeline and under the button")
        #expect(annual.summaryLine == "7 days free, then 39,99 € a year. Renews automatically.")
        #expect(annual.buttonTitle == "Start free trial")
        #expect(annual.billingLine == "Billed yearly after the trial. Cancel any time in Settings.")
        #expect(annual.disclosure.hasPrefix("Billed yearly after the trial. Cancel any time in Settings. Free for 7 days, then 39,99 € a year."))

        let monthly = PlusPlanCopy(billing: .monthly, price: "6,99 €", trial: PlusPricing.trial(offerDays: 3, isEligible: true))
        #expect(monthly.trialLine == "3 days free, then 6,99 € a month")
        #expect(monthly.periodLine == "Billed monthly")
        #expect(monthly.summaryLine == "3 days free, then 6,99 € a month. Renews automatically.")
        #expect(monthly.billingLine == "Billed monthly after the trial. Cancel any time in Settings.")
        #expect(PlusPlanCopy(billing: .monthly, price: "6,99 €", trial: PlusPricing.Trial(days: 1)).trialLine == "1 day free, then 6,99 € a month")
    }

    @Test("Not eligible (or no offer): no trial line, Subscribe for the price and period, billed from the start")
    func notEligible() {
        #expect(PlusPricing.trial(offerDays: 7, isEligible: false) == nil)
        #expect(PlusPricing.trial(offerDays: nil, isEligible: true) == nil)
        let annual = PlusPlanCopy(billing: .yearly, price: "39,99 €", trial: PlusPricing.trial(offerDays: 7, isEligible: false))
        #expect(annual.trialLine == nil)
        #expect(annual.periodLine == "Billed yearly")
        #expect(annual.summaryLine == "39,99 € a year. Renews automatically.")
        #expect(annual.buttonTitle == "Subscribe for 39,99 €/year")
        #expect(annual.billingLine == "Billed yearly. Cancel any time in Settings.")
        #expect(!annual.disclosure.contains("free"), "No trial promised")
        let monthly = PlusPlanCopy(billing: .monthly, price: "6,99 €", trial: nil)
        #expect(monthly.periodLine == "Billed monthly")
        #expect(monthly.summaryLine == "6,99 € a month. Renews automatically.")
        #expect(monthly.buttonTitle == "Subscribe for 6,99 €/month")
        #expect(PlusPlanCopy(billing: .yearly, price: "€39.99", trial: nil).buttonTitle == "Subscribe for €39.99/year", "the storefront's own price format")
    }

    @Test("The badge uses the storefront's percent format")
    func badge() {
        #expect(PlusPlanCopy.savingBadge(52, locale: Locale(identifier: "de_AT")) == "Save 52\u{00A0}%")
        #expect(PlusPlanCopy.savingBadge(52, locale: Locale(identifier: "en_US")) == "Save 52%")
    }

    // MARK: Limits

    @Test("Limits in words, the real numbers: UMEVA+ photo up to 30, Coach 30 and Chef 10 a day; free 1 / 3 / 1")
    func limitCopy() {
        #expect(PlusLimitCopy.photo(UMEVAPlusLimits.plus) == "Up to 30 a day")
        #expect(PlusLimitCopy.perDay(UMEVAPlusLimits.plus.coachQuestions) == "30 a day")
        #expect(PlusLimitCopy.perDay(UMEVAPlusLimits.plus.chefRecipes) == "10 a day")
        #expect(PlusLimitCopy.photo(UMEVAPlusLimits.free) == "1 a day")
        #expect(PlusLimitCopy.perDay(UMEVAPlusLimits.free.coachQuestions) == "3 a day")
    }

    // MARK: Trial reminder

    @Test("Annual's week: the reminder on day 5 at 10:00, 2 days left")
    func annualReminder() throws {
        let reminder = try #require(PlusPricing.trialReminder(trialStartedAt: date(4, 21, 30), trialDays: 7, quiet: .standard, calendar: calendar))
        #expect(reminder.date == date(9, 10))
        #expect(reminder.daysLeft == 2)
    }

    @Test("Monthly's 3 days: day 2 at 10:00 when that is 26 h before the end; otherwise earlier, never later")
    func monthlyReminder() throws {
        // Started 15:00: ends day 7 15:00; day 6 10:00 is 29 h before.
        let afternoon = try #require(PlusPricing.trialReminder(trialStartedAt: date(4, 15), trialDays: 3, quiet: .standard, calendar: calendar))
        #expect(afternoon.date == date(6, 10))
        #expect(afternoon.daysLeft == 1)
        // Started 09:00: 10:00 on day 6 would be 23 h before; 26 h before is 07:00.
        let morning = try #require(PlusPricing.trialReminder(trialStartedAt: date(4, 9), trialDays: 3, quiet: .standard, calendar: calendar))
        #expect(morning.date == date(6, 7))
        #expect(morning.daysLeft == 1)
        // Started 06:00: 26 h before the end is 04:00, in quiet hours, so the evening before they begin.
        let early = try #require(PlusPricing.trialReminder(trialStartedAt: date(4, 6), trialDays: 3, quiet: .standard, calendar: calendar))
        #expect(early.date == date(5, 21, 59))
        #expect(early.daysLeft == 2)
    }

    @Test("The transaction's expiration date wins over start + trial days")
    func reminderUsesExpiration() throws {
        let reminder = try #require(PlusPricing.trialReminder(trialStartedAt: date(4, 15), trialDays: 3, trialEndsAt: date(7, 11),
                                                              quiet: .standard, calendar: calendar))
        #expect(reminder.date == date(6, 9))
    }

    @Test("Every start hour: the reminder comes at least 26 h before the trial ends, outside quiet hours", arguments: [3, 7])
    func reminderNotice(trialDays: Int) throws {
        for hour in 0..<24 {
            for minute in [0, 30] {
                let start = date(4, hour, minute)
                let end = try #require(calendar.date(byAdding: .day, value: trialDays, to: start))
                let reminder = try #require(PlusPricing.trialReminder(trialStartedAt: start, trialDays: trialDays, quiet: .standard, calendar: calendar))
                #expect(end.timeIntervalSince(reminder.date) >= 26 * 3600, "started \(hour):\(minute)")
                #expect(!QuietHours.standard.contains(reminder.date, calendar: calendar))
                #expect(reminder.date > start)
            }
        }
    }

    @Test("Quiet hours over 10:00 move the reminder to when they end; a 1-day trial gets none")
    func reminderEdges() throws {
        let late = QuietHours(start: 9 * 60, end: 11 * 60)
        let reminder = try #require(PlusPricing.trialReminder(trialStartedAt: date(4, 9), trialDays: 7, quiet: late, calendar: calendar))
        #expect(reminder.date == date(9, 11))
        #expect(PlusPricing.trialReminder(trialStartedAt: date(4, 9), trialDays: 1, quiet: .standard, calendar: calendar) == nil)
    }
}

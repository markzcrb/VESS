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

    @Test("The saving against 12 months, rounded down: 9,99 € and 49,99 € save 58 %", arguments: [
        (Decimal(string: "9.99")!, Decimal(string: "49.99")!, 58),   // 58.30 %
        (Decimal(string: "7.99")!, Decimal(string: "49.99")!, 47),   // 47.86 %, never 48
        (Decimal(10), Decimal(60), 50),                             // exactly 50 %
        (Decimal(10), Decimal(120), 0),                             // no saving
        (Decimal(10), Decimal(150), 0),                             // dearer: no saving claimed
        (Decimal(0), Decimal(string: "49.99")!, 0),                 // no monthly price
    ])
    func saving(monthly: Decimal, annual: Decimal, percent: Int) {
        #expect(PlusPricing.savingPercent(monthly: monthly, annual: annual) == percent)
    }

    @Test("The annual price per month, to the cent", arguments: [
        (Decimal(string: "49.99")!, Decimal(string: "4.17")!),
        (Decimal(12), Decimal(1)),
        (Decimal(string: "59.99")!, Decimal(string: "5")!),
    ])
    func perMonth(annual: Decimal, month: Decimal) {
        #expect(PlusPricing.perMonth(annual: annual) == month)
    }

    @Test("Without both App Store prices the annual card has no per-month line and no badge; with them, 4.17 and 58 %")
    func annualExtras() {
        #expect(PlusPricing.annualExtras(monthly: nil, annual: nil) == nil)
        #expect(PlusPricing.annualExtras(monthly: 9.99, annual: nil) == nil)
        #expect(PlusPricing.annualExtras(monthly: nil, annual: 49.99) == nil)
        #expect(PlusPricing.annualExtras(monthly: 9.99, annual: 49.99) == .init(perMonth: Decimal(string: "4.17")!, savingPercent: 58))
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
        let annual = PlusPlanCopy(billing: .yearly, price: "49,99 €", trial: trial)
        #expect(annual.trialLine == "7 days free, then 49,99 € a year")
        #expect(annual.periodLine == annual.trialLine)
        #expect(annual.buttonTitle == "Start free trial")
        #expect(annual.billingLine == "Billed yearly after the trial. Cancel any time in Settings.")
        #expect(annual.disclosure.hasPrefix("Billed yearly after the trial. Cancel any time in Settings. Free for 7 days, then 49,99 € a year."))

        let monthly = PlusPlanCopy(billing: .monthly, price: "9,99 €", trial: PlusPricing.trial(offerDays: 3, isEligible: true))
        #expect(monthly.trialLine == "3 days free, then 9,99 € a month")
        #expect(monthly.billingLine == "Billed monthly after the trial. Cancel any time in Settings.")
        #expect(PlusPlanCopy(billing: .monthly, price: "9,99 €", trial: PlusPricing.Trial(days: 1)).trialLine == "1 day free, then 9,99 € a month")
    }

    @Test("Not eligible (or no offer): no trial line, Subscribe for the price and period, billed from the start")
    func notEligible() {
        #expect(PlusPricing.trial(offerDays: 7, isEligible: false) == nil)
        #expect(PlusPricing.trial(offerDays: nil, isEligible: true) == nil)
        let annual = PlusPlanCopy(billing: .yearly, price: "49,99 €", trial: PlusPricing.trial(offerDays: 7, isEligible: false))
        #expect(annual.trialLine == nil)
        #expect(annual.periodLine == "per year")
        #expect(annual.buttonTitle == "Subscribe for 49,99 €/year")
        #expect(annual.billingLine == "Billed yearly. Cancel any time in Settings.")
        #expect(!annual.disclosure.contains("free"), "No trial promised")
        let monthly = PlusPlanCopy(billing: .monthly, price: "9,99 €", trial: nil)
        #expect(monthly.periodLine == "per month")
        #expect(monthly.buttonTitle == "Subscribe for 9,99 €/month")
        #expect(PlusPlanCopy(billing: .yearly, price: "€49.99", trial: nil).buttonTitle == "Subscribe for €49.99/year", "the storefront's own price format")
    }

    @Test("The badge uses the storefront's percent format")
    func badge() {
        #expect(PlusPlanCopy.savingBadge(58, locale: Locale(identifier: "de_AT")) == "Save 58\u{00A0}%")
        #expect(PlusPlanCopy.savingBadge(58, locale: Locale(identifier: "en_US")) == "Save 58%")
    }

    // MARK: Limits

    @Test("Limits in words, as on the site: UMEVA+ photo Unlimited* with the fair-use line, Coach 30 and Chef 10 a day; free 1 / 3 / 1")
    func limitCopy() {
        #expect(PlusLimitCopy.photo(UMEVAPlusLimits.plus) == "Unlimited*")
        #expect(PlusLimitCopy.fairUse() == "*Fair use: up to 30 photo and menu estimates a day.")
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

    @Test("Monthly's 3 days: the reminder on day 2 at 10:00, 1 day left")
    func monthlyReminder() throws {
        let reminder = try #require(PlusPricing.trialReminder(trialStartedAt: date(4, 9), trialDays: 3, quiet: .standard, calendar: calendar))
        #expect(reminder.date == date(6, 10))
        #expect(reminder.daysLeft == 1)
    }

    @Test("Quiet hours over 10:00 move the reminder to when they end; a 1-day trial gets none")
    func reminderEdges() throws {
        let late = QuietHours(start: 9 * 60, end: 11 * 60)
        let reminder = try #require(PlusPricing.trialReminder(trialStartedAt: date(4, 9), trialDays: 7, quiet: late, calendar: calendar))
        #expect(reminder.date == date(9, 11))
        #expect(PlusPricing.trialReminder(trialStartedAt: date(4, 9), trialDays: 1, quiet: .standard, calendar: calendar) == nil)
    }
}

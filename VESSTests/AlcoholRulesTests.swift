import Foundation
import Testing
@testable import VESS

@Suite("A01 alcohol rules")
struct AlcoholRulesTests {
    private let calendar = TestClock.utc

    private func log(_ name: String, ml: Double, abv: Double, kcal: Double, at date: Date, alcoholic: Bool = true) -> HydrationLog {
        HydrationLog(id: UUID(), userID: UUID(), drinkID: nil, drinkName: name, drinkType: alcoholic ? .alcohol : .water,
                     volumeMilliliters: ml, hydrationContributionPercent: alcoholic ? 0 : 100, calories: kcal, sugarGrams: 0,
                     caffeineMilligrams: 0, loggedAt: date,
                     alcoholGrams: alcoholic ? AlcoholRules.grams(milliliters: ml, percentByVolume: abv) : nil)
    }

    @Test("Grams are ml × ABV × 0.789; a standard drink is 10 g")
    func grams() {
        #expect(AlcoholRules.grams(milliliters: 500, percentByVolume: 5).isApproximately(19.725))
        #expect(AlcoholRules.standardDrinks(grams: 19.725).isApproximately(1.9725))
        #expect(AlcoholRules.grams(milliliters: 150, percentByVolume: 12.5).isApproximately(14.79375))
        #expect(AlcoholRules.percentByVolume(grams: 14.79375, milliliters: 150)?.isApproximately(12.5) == true)
        // About 250 ml of 5 % beer, 100 ml of 12.5 % wine or 30 ml of 40 % spirit.
        #expect(abs(AlcoholRules.millilitersForOneDrink(percentByVolume: 5) - 253.5) < 0.5)
        #expect(abs(AlcoholRules.millilitersForOneDrink(percentByVolume: 12.5) - 101.4) < 0.5)
        #expect(abs(AlcoholRules.millilitersForOneDrink(percentByVolume: 40) - 31.7) < 0.5)
    }

    @Test("Seven days: drinks, days with and without, kcal from the logged drinks; other drinks don't count")
    func lastSeven() throws {
        let today = try TestClock.date(2026, 10, 6, 21)
        let friday = try TestClock.date(2026, 10, 2, 21)
        let saturday = try TestClock.date(2026, 10, 3, 20)
        let logs = [
            log("Beer", ml: 500, abv: 5, kcal: 215, at: friday),
            log("Wine", ml: 150, abv: 12.5, kcal: 120, at: saturday),
            log("Water", ml: 500, abv: 0, kcal: 0, at: saturday, alcoholic: false),
            log("Wine", ml: 150, abv: 12.5, kcal: 120, at: try TestClock.date(2026, 9, 20, 20)),
        ]
        let week = AlcoholRules.period(logs, days: 7, endingOn: today, calendar: calendar)
        #expect(week.days.count == 7)
        #expect(week.drinkingDays == 2)
        #expect(week.alcoholFreeDays == 5)
        #expect(week.totalDrinks.isApproximately(1.9725 + 1.479375))
        #expect(week.calories.isApproximately(335))
    }

    @Test("Thirty days: drinks per week averaged over 30/7 weeks; the most logged drink by count")
    func lastThirty() throws {
        let today = try TestClock.date(2026, 10, 6, 21)
        let logs = (0..<6).map { index in
            log(index < 4 ? "Wine" : "Beer", ml: 150, abv: 12.5, kcal: 120,
                at: calendar.date(byAdding: .day, value: -index * 4, to: today) ?? today)
        }
        let month = AlcoholRules.period(logs, days: 30, endingOn: today, calendar: calendar)
        #expect(AlcoholRules.averagePerWeek(month).isApproximately(month.totalDrinks / (30.0 / 7)))
        #expect(month.alcoholFreeDays == 24)
        #expect(AlcoholRules.mostLogged(logs) == "Wine")
        #expect(AlcoholRules.mostLogged([]) == nil)
    }

    @Test("Weeks: oldest first, ending with this week, with week numbers")
    func weeks() throws {
        var iso = Calendar(identifier: .iso8601)
        iso.timeZone = .gmt
        let today = try TestClock.date(2026, 10, 6, 21)
        let weeks = AlcoholRules.weeks([log("Wine", ml: 150, abv: 12.5, kcal: 120, at: today)], count: 7, endingOn: today, calendar: iso)
        #expect(weeks.count == 7)
        #expect(weeks.last?.number == iso.component(.weekOfYear, from: today))
        #expect(weeks.last?.drinks.isApproximately(1.479375) == true)
        #expect(weeks.dropLast().allSatisfy { $0.drinks == 0 })
    }
}

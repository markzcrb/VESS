import Foundation
import Testing
@testable import VESS

@Suite("W01 hydration breakdown")
struct HydrationBreakdownTests {
    @Test("What counted uses each log's own share, and its total is Today's water")
    func countedFromRules() throws {
        let now = try TestClock.date(2026, 3, 10, 18)
        let data = MockData(now: now, calendar: TestClock.utc)
        let today = data.hydrationLog.filter { TestClock.utc.isDate($0.loggedAt, inSameDayAs: now) }
        let breakdown = HydrationBreakdown(logs: today)
        let progress = HydrationProgress(logs: data.hydrationLog, targetMilliliters: 2200, day: now, calendar: TestClock.utc)

        // The same sum Today shows, not a share assumed here.
        #expect(breakdown.countedMilliliters.isApproximately(progress.consumedMilliliters))
        for row in breakdown.rows {
            let logs = today.filter { HydrationBreakdown.Group($0.drinkType) == row.group }
            #expect(row.countedMilliliters.isApproximately(logs.reduce(0) { $0 + $1.hydrationMilliliters }))
        }
        // Green tea at the tea default (90 %).
        let tea = try #require(breakdown.rows.first { $0.group == .tea })
        #expect(tea.countedPercent == Int(DrinkType.tea.defaultHydrationContributionPercent))
    }

    @Test("A user's own share shows; alcohol counts nothing; groups keep their order")
    func sharesAndOrder() {
        let user = UUID()
        func log(_ type: DrinkType, _ ml: Double, percent: Double) -> HydrationLog {
            HydrationLog(id: UUID(), userID: user, drinkID: nil, drinkName: "\(type)", drinkType: type, volumeMilliliters: ml,
                         hydrationContributionPercent: percent, calories: 0, sugarGrams: 0, caffeineMilligrams: 0, loggedAt: .now)
        }
        let breakdown = HydrationBreakdown(logs: [
            log(.alcohol, 330, percent: 0), log(.coffee, 200, percent: 50), log(.water, 500, percent: 100), log(.juice, 100, percent: 85),
        ])
        #expect(breakdown.rows.map(\.group) == [.water, .coffee, .other, .alcohol])
        #expect(breakdown.rows[1].countedPercent == 50)
        #expect(breakdown.rows[3].countsNothing)
        #expect(breakdown.countedMilliliters.isApproximately(500 + 100 + 85))
    }

    @Test("Seven days oldest first; the average needs three past days with drinks and leaves out today")
    func week() throws {
        let today = try TestClock.date(2026, 3, 10, 18)
        let calendar = TestClock.utc
        func log(daysAgo: Int, _ ml: Double) -> HydrationLog {
            HydrationLog(id: UUID(), userID: UUID(), drinkID: nil, drinkName: "Water", drinkType: .water, volumeMilliliters: ml,
                         hydrationContributionPercent: 100, calories: 0, sugarGrams: 0, caffeineMilligrams: 0,
                         loggedAt: calendar.date(byAdding: .day, value: -daysAgo, to: today) ?? today)
        }
        let two = HydrationBreakdown.dailyTotals([log(daysAgo: 0, 900), log(daysAgo: 1, 2000), log(daysAgo: 3, 1000)], days: 7, endingOn: today, calendar: calendar)
        #expect(two.count == 7)
        #expect(calendar.isDate(two.last?.day ?? .distantPast, inSameDayAs: today))
        #expect(HydrationBreakdown.weekAverage(two, today: today, calendar: calendar) == nil)

        let three = HydrationBreakdown.dailyTotals([log(daysAgo: 0, 900), log(daysAgo: 1, 2000), log(daysAgo: 3, 1000), log(daysAgo: 6, 1500)],
                                                   days: 7, endingOn: today, calendar: calendar)
        let average = try #require(HydrationBreakdown.weekAverage(three, today: today, calendar: calendar))
        #expect(average.days == 3)
        #expect(average.milliliters.isApproximately(1500))
    }
}

import Foundation
import Testing
@testable import VESS

@MainActor
@Suite("Coach chart")
struct CoachChartTests {
    private let calendar = TestClock.utc

    private func drink(_ type: DrinkType, calories: Double = 0, caffeine: Double = 0, at date: Date) -> HydrationLog {
        HydrationLog(id: UUID(), userID: UUID(), drinkID: nil, drinkName: type.rawValue, drinkType: type,
                     volumeMilliliters: 250, hydrationContributionPercent: 100, calories: calories,
                     sugarGrams: 0, caffeineMilligrams: caffeine, loggedAt: date)
    }

    private func request(_ metric: String) throws -> CoachChartRequest {
        try #require(CoachChartRequest(token: "[[chart:\(metric):7d]]"))
    }

    @Test("A water-only day is a gap in Energy, not 0 kcal")
    func waterOnlyEnergyIsGap() throws {
        let store = try LocalStore.inMemory()
        let now = try TestClock.date(2026, 3, 10, 18)
        let yesterday = try TestClock.date(2026, 3, 9, 10)
        try store.add(drink(.water, at: now))
        try store.add(drink(.juice, calories: 110, at: yesterday))

        let series = CoachChartSeries.make(try request("energy"), store: store, health: nil, now: now, calendar: calendar)
        #expect(series.points.last?.value == nil, "Today: water only")
        #expect(series.points.dropLast().last?.value == 110, "Yesterday: a drink with energy")
    }

    @Test("A day without a caffeinated drink is a gap in Caffeine")
    func caffeineGap() throws {
        let store = try LocalStore.inMemory()
        let now = try TestClock.date(2026, 3, 10, 18)
        let yesterday = try TestClock.date(2026, 3, 9, 10)
        try store.add(drink(.water, at: now))
        try store.add(drink(.coffee, caffeine: 80, at: yesterday))

        let series = CoachChartSeries.make(try request("caffeine"), store: store, health: nil, now: now, calendar: calendar)
        #expect(series.points.last?.value == nil)
        #expect(series.points.dropLast().last?.value == 80)
    }

    @Test("Today's point reads Today so far; earlier days keep their date")
    func todayCaption() throws {
        let now = try TestClock.date(2026, 3, 10, 18)
        let morning = try TestClock.date(2026, 3, 10, 8)
        let yesterday = try TestClock.date(2026, 3, 9, 12)
        #expect(CoachChartCaption.make(metric: .energy, date: morning, isSelected: false, now: now, calendar: calendar) == .todaySoFar)
        #expect(CoachChartCaption.make(metric: .energy, date: morning, isSelected: true, now: now, calendar: calendar) == .todaySoFar)
        #expect(CoachChartCaption.make(metric: .energy, date: yesterday, isSelected: false, now: now, calendar: calendar) == .latest(yesterday))
        #expect(CoachChartCaption.make(metric: .energy, date: yesterday, isSelected: true, now: now, calendar: calendar) == .day(yesterday))
        #expect(CoachChartCaption.make(metric: .stress, date: morning, isSelected: false, now: now, calendar: calendar) == .estimate(morning))
    }

    @Test("Stress points map back to the levels they stand for")
    func stressLevels() {
        for level in [StressRules.Level.calm, .elevated, .high] {
            #expect(CoachChartSeries.stressLevel(CoachChartSeries.stressValue(level)) == level)
        }
    }
}

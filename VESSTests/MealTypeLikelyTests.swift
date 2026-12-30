import Foundation
import Testing
@testable import VESS

/// The meal a new entry defaults to by time of day.
@Suite("Default meal by time")
struct MealTypeLikelyTests {
    private let calendar = TestClock.utc

    @Test("Each boundary maps to its meal; 00:00–03:59 is a snack, not breakfast",
          arguments: [
              (0, 0, MealType.snack), (3, 59, .snack),
              (4, 0, .breakfast), (10, 59, .breakfast),
              (11, 0, .lunch), (14, 59, .lunch),
              (15, 0, .snack), (17, 59, .snack),
              (18, 0, .dinner), (23, 59, .dinner),
          ])
    func boundaries(hour: Int, minute: Int, expected: MealType) throws {
        let date = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 30, hour: hour, minute: minute)))
        #expect(MealType.likely(at: date, calendar: calendar) == expected)
    }

    @Test("An empty day at 01:30 still nudges towards breakfast, not a snack")
    func emptyDayAfterMidnight() throws {
        let userID = UUID()
        let history = try (1...3).map { day in
            FoodLogEntry(
                id: UUID(), userID: userID, foodID: nil, foodName: "Oats", mealType: .breakfast,
                quantity: 1, servingUnit: .serving, nutrition: .zero,
                loggedAt: try TestClock.date(2026, 12, day, 8)
            )
        }
        let now = try TestClock.date(2026, 12, 30, 1, 30)
        let summary = DaySummary(
            entries: [], hydrationLogs: [],
            targets: NutritionTargets(calories: 2000, proteinGrams: 100, carbohydrateGrams: 250, fatGrams: 70),
            waterTargetMilliliters: 2000, day: now, now: now, calendar: calendar
        )
        let content = try #require(TodayInsight.content(summary: summary, entries: [], history: history, now: now, calendar: calendar))
        #expect(content.logMeal == .breakfast)
        #expect(content.text.contains(String(localized: MealType.breakfast.title).lowercased()))
    }
}

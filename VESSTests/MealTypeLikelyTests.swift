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
}

import Foundation
import Testing
@testable import VESS

@Suite("You: weight trend")
struct WeightTrendTests {
    private let calendar = TestClock.utc

    private func weigh(_ day: Int, _ kilograms: Double) throws -> BodyMassSample {
        BodyMassSample(kilograms: kilograms, measuredAt: try TestClock.date(2026, 12, day, 7))
    }

    @Test("The trend at each weighing is the mean of the weighings in the 7 days up to it")
    func smoothed() throws {
        let weights = [try weigh(1, 80), try weigh(3, 79), try weigh(7, 78), try weigh(9, 77)]
        let line = WeightTrend.smoothed(weights, calendar: calendar)
        // 9 Dec: 1 Dec is 8 days back, out; 3 Dec is 6 days back, in.
        #expect(line.map(\.value) == [80, 79.5, 79, 78])
        #expect(line.map(\.date) == weights.map(\.measuredAt))
    }

    @Test("A period covers today and the days before it; weighings outside it are left out")
    func weighingsInPeriod() throws {
        let now = try TestClock.date(2026, 12, 15, 20)
        let weights = [try weigh(8, 80), try weigh(9, 79), try weigh(15, 78)]
        // The week is 9–15 Dec.
        #expect(WeightTrend.weighings(weights, in: .week, now: now, calendar: calendar).map(\.kilograms) == [79, 78])
        #expect(WeightTrend.start(of: .week, now: now, calendar: calendar) == (try TestClock.date(2026, 12, 9, 0)))
    }

    @Test("The line counts weighings just before the period in its first point")
    func lineUsesHistory() throws {
        let now = try TestClock.date(2026, 12, 15, 20)
        let weights = [try weigh(8, 80), try weigh(9, 78)]
        #expect(WeightTrend.line(weights, in: .week, now: now, calendar: calendar).map(\.value) == [79])
    }

    @Test("Change: the trend's last point minus its first, over the period")
    func change() throws {
        let now = try TestClock.date(2026, 12, 30, 20)
        // Daily from 1 to 30 Dec, 0.1 kg less each day.
        let weights = try (1...30).map { try weigh($0, 80 - Double($0 - 1) * 0.1) }
        let change = try #require(WeightTrend.change(weights, in: .month, now: now, calendar: calendar))
        // First trend point: 1 Dec alone (80). Last: mean of 24–30 Dec
        // (77.7 … 77.1) = 77.4.
        #expect(abs(change - (77.4 - 80)) < 0.0001)
    }

    @Test("No change with fewer than two weighings, or only weighings on one day")
    func changeNeedsTwoDays() throws {
        let now = try TestClock.date(2026, 12, 15, 20)
        #expect(WeightTrend.change([], in: .month, now: now, calendar: calendar) == nil)
        #expect(WeightTrend.change([try weigh(10, 80)], in: .month, now: now, calendar: calendar) == nil)
        let sameDay = [BodyMassSample(kilograms: 80, measuredAt: try TestClock.date(2026, 12, 15, 7)),
                       BodyMassSample(kilograms: 79.6, measuredAt: try TestClock.date(2026, 12, 15, 19))]
        #expect(WeightTrend.change(sameDay, in: .week, now: now, calendar: calendar) == nil)
    }

    @Test("Nothing during pregnancy")
    func pregnancy() {
        var profile = MockData(now: .now, calendar: calendar).profile
        profile.sex = .female
        profile.isPregnant = true
        #expect(!WeightTrend.shows(profile: profile))
        profile.isPregnant = false
        #expect(WeightTrend.shows(profile: profile))
    }
}

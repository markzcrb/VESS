import Foundation
import Testing
@testable import VESS

@Suite("Drinks timeline")
struct HydrationTimelineTests {
    private let calendar = TestClock.utc

    private func drink(_ hour: Int, _ minute: Int) throws -> HydrationLog {
        DrinkPreset.espresso.drink(name: "Espresso")
            .log(userID: UUID(), volumeMilliliters: 60, at: try TestClock.date(2026, 10, 6, hour, minute))
    }

    @Test("From 06 normally; from 00 when a drink or now is before 06, so nothing sits away from its time")
    func startHour() throws {
        let day = [try drink(9, 10), try drink(13, 0)]
        #expect(HydrationTimeline.startHour(logs: day, now: try TestClock.date(2026, 10, 6, 18, 40), calendar: calendar) == 6)
        #expect(HydrationTimeline.startHour(logs: day + [try drink(0, 33)], now: nil, calendar: calendar) == 0, "A 00:33 drink")
        #expect(HydrationTimeline.startHour(logs: [], now: try TestClock.date(2026, 10, 6, 1, 15), calendar: calendar) == 0, "Now is 01:15")
        #expect(HydrationTimeline.startHour(logs: [try drink(6, 0)], now: nil, calendar: calendar) == 6, "06:00 is on the 06 axis")
    }

    @Test("Drinks within 15 minutes of a group's first share one dot with their count, so every drink can be seen")
    func clusters() throws {
        // Mark's day: 3:49, four at 1:42 PM, 5:23 PM: six drinks, three times.
        let logs = try [drink(3, 49), drink(13, 42), drink(13, 42), drink(13, 42), drink(13, 42), drink(17, 23)]
        let clusters = HydrationTimeline.clusters(logs)
        #expect(clusters.map(\.count) == [1, 4, 1])
        #expect(clusters.reduce(0) { $0 + $1.count } == logs.count, "Every drink in the header is in a dot")
        #expect(clusters[1].volumeMilliliters == 240)
        // 15 minutes from the group's first joins; 16 starts a new one.
        #expect(HydrationTimeline.clusters(try [drink(9, 0), drink(9, 15), drink(9, 31)]).map(\.count) == [2, 1])
        #expect(HydrationTimeline.clusters([]).isEmpty)
    }
}

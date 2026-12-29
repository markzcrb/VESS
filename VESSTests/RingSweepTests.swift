import Foundation
import Testing
@testable import VESS

@Suite("Ring sweep")
struct RingSweepTests {
    @Test("A value the ring already showed does not animate again")
    func sameValue() {
        #expect(VESSRingSweep.plan(last: 0.76, value: 0.76, reduceMotion: false) == .none)
        #expect(VESSRingSweep.plan(last: 0.76, value: 0.76, reduceMotion: true) == .none)
    }

    @Test("A first value sweeps from zero after its stagger delay")
    func firstValue() {
        #expect(VESSRingSweep.plan(last: nil, value: 0.5, reduceMotion: false, delay: 0.24) == .sweep(delay: 0.24))
    }

    @Test("A new value moves from the old one, without the stagger")
    func changedValue() {
        #expect(VESSRingSweep.plan(last: 0.5, value: 0.8, reduceMotion: false, delay: 0.24) == .change)
    }

    @Test("Reduce Motion fades a first value in and sets later ones at once")
    func reduceMotion() {
        #expect(VESSRingSweep.plan(last: nil, value: 0.5, reduceMotion: true) == .fade)
        #expect(VESSRingSweep.plan(last: 0.5, value: 0.8, reduceMotion: true) == .none)
        #expect(VESSRingSweep.fade.animation == nil)
    }

    @Test("The ring's memory keeps the last value per id")
    func memory() {
        VESSRingMemory.reset()
        #expect(VESSRingMemory.last("test.ring") == nil)
        VESSRingMemory.remember(0.4, for: "test.ring")
        #expect(VESSRingMemory.last("test.ring") == 0.4)
        #expect(VESSRingMemory.last("test.other") == nil)
    }

    @Test("A hero ring remembers each day separately")
    func dayKey() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Bratislava") ?? .gmt
        let morning = calendar.date(from: DateComponents(year: 2026, month: 12, day: 29, hour: 8)) ?? .now
        let evening = calendar.date(from: DateComponents(year: 2026, month: 12, day: 29, hour: 22)) ?? .now
        let nextDay = calendar.date(from: DateComponents(year: 2026, month: 12, day: 30, hour: 8)) ?? .now
        #expect(VESSScoreRing.dayKey(morning, calendar: calendar) == VESSScoreRing.dayKey(evening, calendar: calendar))
        #expect(VESSScoreRing.dayKey(morning, calendar: calendar) != VESSScoreRing.dayKey(nextDay, calendar: calendar))
    }

    @Test("Only whole numbers in this locale's format count up")
    func countable() {
        #expect(VESSRingNumber.number(in: 78.formatted()) == 78)
        #expect(VESSRingNumber.number(in: 6420.formatted()) == 6420)
        #expect(VESSRingNumber.number(in: "—") == nil)
        #expect(VESSRingNumber.number(in: "7h 20m") == nil)
    }
}

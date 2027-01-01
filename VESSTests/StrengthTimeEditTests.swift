import Foundation
import Testing
@testable import VESS

@Suite("Editing a workout's start and duration")
struct StrengthTimeEditTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test("A past start whose workout ends by now is fine")
    func valid() {
        #expect(StrengthRules.timeEditError(start: now.addingTimeInterval(-3_600), duration: 3_600, now: now) == nil)
        #expect(StrengthRules.timeEditError(start: now.addingTimeInterval(-60), duration: 60, now: now) == nil)
    }

    @Test("The start can't be after now")
    func startInFuture() {
        #expect(StrengthRules.timeEditError(start: now.addingTimeInterval(60), duration: 60, now: now) == .startInFuture)
    }

    @Test("Between a minute and 12 hours")
    func bounds() {
        let start = now.addingTimeInterval(-13 * 3_600)
        #expect(StrengthRules.timeEditError(start: start, duration: 59, now: now) == .tooShort)
        #expect(StrengthRules.timeEditError(start: start, duration: 12 * 3_600, now: now) == nil)
        #expect(StrengthRules.timeEditError(start: start, duration: 12 * 3_600 + 60, now: now) == .tooLong)
    }

    @Test("The workout must end by now")
    func endsInFuture() {
        #expect(StrengthRules.timeEditError(start: now.addingTimeInterval(-600), duration: 52 * 60, now: now) == .endsInFuture)
    }

    @Test("Retiming keeps everything else")
    func retimed() {
        let summary = WorkoutSummary(sessionId: UUID(), title: "Upper body", date: now, duration: 600, totalVolumeKg: 100,
                                     setCount: 2, totalSetCount: 3, exercises: [])
        let start = now.addingTimeInterval(-3_600)
        let edited = summary.retimed(start: start, duration: 1_800)
        #expect(edited.date == start && edited.duration == 1_800)
        #expect(edited.sessionId == summary.sessionId && edited.totalVolumeKg == 100 && edited.setCount == 2)
    }
}

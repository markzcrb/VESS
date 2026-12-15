import Foundation
import Testing
@testable import VESS

@Suite("You: My statistics")
struct YouStatisticsTests {
    private let bench = StrengthExercise(id: "bench-press", name: "Bench press", muscleGroup: .chest, equipment: .barbell, isBodyweight: false, isCustom: false)

    private var mondayCalendar: Calendar {
        var calendar = TestClock.utc
        calendar.firstWeekday = 2
        return calendar
    }

    private func session(_ start: Date, finished: Bool = true, _ sets: [SetEntry]) -> WorkoutSession {
        WorkoutSession(title: "Session", start: start, end: finished ? start.addingTimeInterval(3_600) : nil,
                       exercises: [WorkoutExercise(exercise: bench, sets: sets)])
    }

    // MARK: Strength this week

    @Test("This week: finished sessions from the first weekday to now, volume per day as W04 counts it")
    func strengthWeek() throws {
        let calendar = mondayCalendar
        // Thursday 10 Dec 2026, 18:00; the week starts Monday 7 Dec.
        let now = try TestClock.date(2026, 12, 10, 18)
        let sessions = [
            // Last Sunday: the week before.
            session(try TestClock.date(2026, 12, 6, 10), [SetEntry(index: 0, weightKg: 100, reps: 5, isDone: true)]),
            // Monday: 60 × 10 done, a warm-up and an undone set add nothing.
            session(try TestClock.date(2026, 12, 7, 18), [
                SetEntry(index: 0, weightKg: 40, reps: 10, isDone: true, isWarmup: true),
                SetEntry(index: 1, weightKg: 60, reps: 10, isDone: true),
                SetEntry(index: 2, weightKg: 60, reps: 10, isDone: false),
            ]),
            // Wednesday: two sessions.
            session(try TestClock.date(2026, 12, 9, 7), [SetEntry(index: 0, weightKg: 50, reps: 8, isDone: true)]),
            session(try TestClock.date(2026, 12, 9, 19), [SetEntry(index: 0, weightKg: 50, reps: 8, isDone: true)]),
            // Today, still open: not counted.
            session(try TestClock.date(2026, 12, 10, 17), finished: false, [SetEntry(index: 0, weightKg: 80, reps: 5, isDone: true)]),
        ]

        let week = StrengthWeek.current(sessions: sessions, now: now, calendar: calendar)

        #expect(week.days.count == 7)
        #expect(week.days.first?.day == (try TestClock.date(2026, 12, 7, 0)))
        #expect(week.sessionCount == 3)
        #expect(week.volumeKg == 600 + 800)
        #expect(week.days.map(\.volumeKg) == [600, 0, 800, 0, 0, 0, 0])
        #expect(week.days.map(\.sessionCount) == [1, 0, 2, 0, 0, 0, 0])
    }

    @Test("No sessions this week: zero sessions, every day empty")
    func strengthWeekEmpty() throws {
        let now = try TestClock.date(2026, 12, 10, 18)
        let week = StrengthWeek.current(sessions: [], now: now, calendar: mondayCalendar)
        #expect(week.sessionCount == 0)
        #expect(week.volumeKg == 0)
        #expect(week.days.count == 7)
    }

    // MARK: Sleep stages

    private func sample(_ start: Date, _ minutes: Double, _ stage: SleepSample.Stage, watch: Bool = true) -> SleepSample {
        SleepSample(start: start, end: start.addingTimeInterval(minutes * 60), stage: stage, isWatch: watch)
    }

    @Test("Last night's stages in time order, Watch only, in-bed and other nights left out")
    func sleepStages() throws {
        let calendar = TestClock.utc
        let samples = [
            sample(try TestClock.date(2026, 10, 5, 23, 0), 480, .inBed, watch: false),
            sample(try TestClock.date(2026, 10, 6, 1, 0), 240, .core),
            sample(try TestClock.date(2026, 10, 5, 23, 30), 90, .deep),
            sample(try TestClock.date(2026, 10, 6, 5, 0), 60, .rem),
            sample(try TestClock.date(2026, 10, 6, 6, 0), 10, .awake),
            // A phone app's guess overlapping the Watch: left out.
            sample(try TestClock.date(2026, 10, 6, 2, 0), 60, .asleep, watch: false),
            // The night before.
            sample(try TestClock.date(2026, 10, 4, 23, 30), 400, .core),
        ]
        let nights = SleepRules.nights(samples, calendar: calendar)
        let night = try #require(SleepRules.lastNight(nights, now: try TestClock.date(2026, 10, 6, 12), calendar: calendar))

        let stages = SleepRules.stageSamples(of: night, in: samples)

        #expect(stages.map(\.stage) == [.deep, .core, .rem, .awake])
    }

    @Test("A night without stages has no stage samples")
    func sleepWithoutStages() throws {
        let calendar = TestClock.utc
        let samples = [sample(try TestClock.date(2026, 10, 5, 23, 0), 450, .asleep, watch: false)]
        let night = try #require(SleepRules.lastNight(SleepRules.nights(samples, calendar: calendar), now: try TestClock.date(2026, 10, 6, 12), calendar: calendar))
        #expect(SleepRules.stageSamples(of: night, in: samples).isEmpty)
    }
}

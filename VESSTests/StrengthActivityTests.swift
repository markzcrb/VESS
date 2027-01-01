import Foundation
import Testing
@testable import VESS

@Suite("Strength sessions in Activity")
struct StrengthActivityTests {
    private let calendar = TestClock.utc
    private let squat = StrengthExercise(id: "back-squat", name: "Back squat", muscleGroup: .legs, equipment: .barbell, isBodyweight: false, isCustom: false)
    private let pullUp = StrengthExercise(id: "pull-up", name: "Pull-up", muscleGroup: .back, equipment: .bodyweight, isBodyweight: true, isCustom: false)

    private func session(start: Date, minutes: Double, finished: Bool = true) -> WorkoutSession {
        WorkoutSession(title: "Lower body", start: start, end: finished ? start.addingTimeInterval(minutes * 60) : nil, exercises: [
            WorkoutExercise(exercise: squat, sets: [
                SetEntry(index: 0, weightKg: 40, reps: 10, isDone: true, isWarmup: true),
                SetEntry(index: 1, weightKg: 100, reps: 5, isDone: true),
                SetEntry(index: 2, weightKg: 100, reps: 5, isDone: true),
                SetEntry(index: 3, weightKg: 100, reps: 5, isDone: false),
            ]),
            WorkoutExercise(exercise: pullUp, sets: [SetEntry(index: 0, reps: 8, isDone: true)]),
        ])
    }

    private func workout(_ type: WorkoutType, completedAt: Date, source: WorkoutSource) -> Workout {
        Workout(id: UUID(), name: "", type: type, durationMinutes: 45, exercises: [], scheduledDate: nil, completedAt: completedAt,
                notes: nil, templateID: nil, effort: source == .entered ? .hard : nil, source: source, activeEnergyKilocalories: 300)
    }

    @Test("Duration and volume: done working sets only; warm-ups and undone sets add nothing; bodyweight sets count the body weight")
    func durationAndVolume() throws {
        let start = try TestClock.date(2026, 12, 9, 7)
        let item = try #require(StrengthActivity.session(session(start: start, minutes: 52.4), weightKilograms: 80))
        #expect(item.minutes == 52)
        #expect(item.volumeKg == 1_000 + 80 * 8)
        #expect(try #require(StrengthActivity.session(session(start: start, minutes: 52.4), weightKilograms: nil)).volumeKg == 1_000)
        #expect(item.title == "Lower body")
        #expect(item.end == start.addingTimeInterval(52.4 * 60))
    }

    @Test("A session left open overnight counts 4 hours for minutes and energy; its real end stays")
    func overnightSessionCapped() throws {
        let start = try TestClock.date(2026, 12, 8, 19)
        let item = try #require(StrengthActivity.session(session(start: start, minutes: 14 * 60), weightKilograms: 80))
        #expect(item.minutes == 240)
        #expect(item.estimatedKilocalories == WorkoutEnergy.estimate(met: StrengthActivity.met, minutes: 240, weightKilograms: 80))
        #expect(item.end == start.addingTimeInterval(14 * 60 * 60))
        // Just under the cap is untouched.
        let normal = try #require(StrengthActivity.session(session(start: start, minutes: 239), weightKilograms: 80))
        #expect(normal.minutes == 239)
    }

    @Test("Energy is the MET estimate at 3.5 (Compendium 02054), and needs a body weight")
    func energyIsAnEstimate() throws {
        let start = try TestClock.date(2026, 12, 9, 7)
        let item = try #require(StrengthActivity.session(session(start: start, minutes: 60), weightKilograms: 80))
        #expect(StrengthActivity.met == 3.5)
        let expected = WorkoutEnergy.estimate(met: 3.5, minutes: 60, weightKilograms: 80)
        #expect(item.estimatedKilocalories == expected)
        #expect(item.estimatedKilocalories == 280)
        // Entered strength workouts keep their own moderate MET.
        #expect(WorkoutEnergy.met(for: .strength, effort: .moderate) == 5.0)
        let noWeight = try #require(StrengthActivity.session(session(start: start, minutes: 60), weightKilograms: nil))
        #expect(noWeight.estimatedKilocalories == nil)
        // The workout summary uses the same estimate, from the duration alone.
        #expect(StrengthActivity.estimatedKilocalories(duration: 60 * 60, weightKilograms: 80) == expected)
        #expect(StrengthActivity.estimatedKilocalories(duration: 14 * 60 * 60, weightKilograms: 80)
            == WorkoutEnergy.estimate(met: StrengthActivity.met, minutes: 240, weightKilograms: 80))
        #expect(StrengthActivity.estimatedKilocalories(duration: 60 * 60, weightKilograms: nil) == nil)
    }

    @Test("An open session is not shown or counted")
    func openSessionExcluded() throws {
        let start = try TestClock.date(2026, 12, 9, 7)
        #expect(StrengthActivity.session(session(start: start, minutes: 30, finished: false), weightKilograms: 80) == nil)
        let entries = StrengthActivity.entries(workouts: [], sessions: [session(start: start, minutes: 30, finished: false)],
                                               since: calendar.startOfDay(for: start), weightKilograms: 80)
        #expect(entries.isEmpty)
    }

    @Test("Today and the last 7 days count sessions with entered and recorded workouts, newest first")
    func countsWithWorkouts() throws {
        let now = try TestClock.date(2026, 12, 9, 20)
        let today = calendar.startOfDay(for: now)
        let weekStart = try #require(calendar.date(byAdding: .day, value: -6, to: today))
        let todaySession = session(start: try TestClock.date(2026, 12, 9, 7), minutes: 52)
        let oldSession = session(start: try TestClock.date(2026, 12, 6, 7), minutes: 50)
        let tooOld = session(start: try TestClock.date(2026, 11, 30, 7), minutes: 50)
        let recorded = workout(.running, completedAt: try TestClock.date(2026, 12, 9, 18), source: .recorded)
        let entered = workout(.yoga, completedAt: try TestClock.date(2026, 12, 7, 9), source: .entered)
        let sessions = [todaySession, oldSession, tooOld]

        let todays = StrengthActivity.entries(workouts: [recorded, entered], sessions: sessions, since: today, weightKilograms: 80)
        #expect(todays.map(\.id) == [recorded.id, todaySession.id])

        let week = StrengthActivity.entries(workouts: [recorded, entered], sessions: sessions, since: weekStart, weightKilograms: 80)
        #expect(week.map(\.id) == [recorded.id, todaySession.id, entered.id, oldSession.id])
        #expect(week.filter { $0.type == .strength }.count == 2)
    }

    @Test("A 1.0 strength workout stays, and is not merged with or counted as a session")
    func legacyStrengthWorkoutNotDoubleCounted() throws {
        let now = try TestClock.date(2026, 12, 9, 20)
        let today = calendar.startOfDay(for: now)
        let legacy = workout(.strength, completedAt: try TestClock.date(2026, 12, 9, 8), source: .entered)
        let todaySession = session(start: try TestClock.date(2026, 12, 9, 7), minutes: 52)

        let entries = StrengthActivity.entries(workouts: [legacy], sessions: [todaySession], since: today, weightKilograms: 80)
        #expect(entries.count == 2)
        #expect(entries.contains(.workout(legacy)))
        #expect(entries.contains { if case .strength(let item) = $0 { item.id == todaySession.id } else { false } })
        let types = ActivityTrends.typesByFrequency(entries.map { (type: $0.type, completedAt: $0.completedAt) })
        #expect(types.first?.type == .strength)
        #expect(types.first?.count == 2)
    }
}

import Foundation
import Testing
@testable import VESS

@Suite("Workout share card (R08)")
struct ShareCardTests {
    private let squat = StrengthExercise(id: "back-squat", name: "Back squat", muscleGroup: .legs, equipment: .barbell, isBodyweight: false, isCustom: false)
    private let lunge = StrengthExercise(id: "walking-lunge", name: "Walking lunge", muscleGroup: .legs, equipment: .dumbbell, isBodyweight: false, isCustom: false)
    private let pullUp = StrengthExercise(id: "pull-up", name: "Pull-up", muscleGroup: .back, equipment: .bodyweight, isBodyweight: true, isCustom: false)

    private func done(_ kg: Double?, _ reps: Int, warmup: Bool = false) -> SetEntry {
        SetEntry(index: 0, weightKg: kg, reps: reps, isDone: true, isWarmup: warmup)
    }

    /// A Wednesday session of 52 minutes; history holds an older squat best of 95 × 5 and lunges of 40 × 10.
    private func summary(newBests: Bool) throws -> WorkoutSummary {
        let start = try TestClock.date(2026, 12, 9, 7)
        let history = [WorkoutSession(title: "Lower body", start: start.addingTimeInterval(-7 * 86_400), end: start.addingTimeInterval(-7 * 86_400 + 3_000), exercises: [
            WorkoutExercise(exercise: squat, sets: [done(95, 5)]),
            WorkoutExercise(exercise: lunge, sets: [done(40, 10)]),
        ])]
        let squatWeight: Double = newBests ? 100 : 90
        let session = WorkoutSession(title: "Lower body", start: start, note: "Left knee felt fine", exercises: [
            WorkoutExercise(exercise: squat, sets: [done(60, 8, warmup: true), done(squatWeight, 5), done(squatWeight, 5)]),
            WorkoutExercise(exercise: lunge, sets: [done(newBests ? 42 : 30, 10)]),
            WorkoutExercise(exercise: pullUp, sets: [done(nil, 8)]),
        ])
        return StrengthRules.summary(of: session, history: history, end: start.addingTimeInterval(52 * 60), bodyWeightKg: nil)
    }

    @Test("Fields: date, title, minutes, volume, sets and exercises, in kilograms")
    func fields() throws {
        let content = ShareCardContent(summary: try summary(newBests: true), unit: .kilograms)
        #expect(content.date == (try TestClock.date(2026, 12, 9, 7)))
        #expect(content.title == "Lower body")
        #expect(content.minutes == 52)
        #expect(content.volume == Double(100 * 5 * 2 + 42 * 10))
        #expect(content.setCount == 4)
        #expect(content.exerciseCount == 3)
        #expect(content.unit == .kilograms)
    }

    @Test("The new best is the one with the highest estimated 1RM, with its best set")
    func newBest() throws {
        let content = ShareCardContent(summary: try summary(newBests: true), unit: .kilograms)
        // Squat 100 × 5 (e1RM 116,7) beats lunges 42 × 10 (56).
        #expect(content.newBest == .init(exerciseName: "Back squat", weight: 100, reps: 5))
    }

    @Test("No new best, no pill")
    func noNewBest() throws {
        let content = ShareCardContent(summary: try summary(newBests: false), unit: .kilograms)
        #expect(content.newBest == nil)
    }

    @Test("Pounds: volume and the new best's weight convert")
    func pounds() throws {
        let content = ShareCardContent(summary: try summary(newBests: true), unit: .pounds)
        #expect(try #require(content.volume).isApproximately(1_420 * WeightUnit.poundsPerKilogram))
        #expect(try #require(content.newBest?.weight).isApproximately(220.462, tolerance: 0.01))
        #expect(content.unit == .pounds)
    }

    @Test("Only what was done: no notes, no energy")
    func nothingElse() throws {
        let content = ShareCardContent(summary: try summary(newBests: true), unit: .kilograms)
        let labels = Mirror(reflecting: content).children.compactMap(\.label)
        #expect(Set(labels) == ["date", "title", "minutes", "volume", "unit", "setCount", "exerciseCount", "exercises", "newBest"])
        #expect(!String(describing: content).contains("Left knee"))
    }

    @Test("Exercises: done sets and best set per line; past the cap, one line fewer and the rest counted")
    func exercises() throws {
        let content = ShareCardContent(summary: try summary(newBests: true), unit: .kilograms)
        #expect(content.exercises.map(\.name) == ["Back squat", "Walking lunge", "Pull-up"])
        #expect(content.exercises.map(\.setCount) == [2, 1, 1])
        #expect(content.exercises.first?.bestSet?.weightKg == 100)
        #expect(content.listedExercises.count == 3)
        #expect(content.moreExerciseCount == 0)

        let many = ShareCardContent.demo(now: try TestClock.date(2026, 12, 9, 7))
        #expect(many.exercises.count == 7)
        #expect(many.listedExercises.count == ShareCardContent.maxExerciseLines - 1)
        #expect(many.moreExerciseCount == 3)
    }
}

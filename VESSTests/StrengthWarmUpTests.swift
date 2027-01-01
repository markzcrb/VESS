import Foundation
import Testing
@testable import VESS

@Suite("Strength warm-up sets")
struct StrengthWarmUpTests {
    private let bench = StrengthExercise(id: "bench-press", name: "Bench press", muscleGroup: .chest, equipment: .barbell,
                                         isBodyweight: false, isCustom: false)
    private let pullUp = StrengthExercise(id: "pull-up", name: "Pull-up", muscleGroup: .back, equipment: .bodyweight,
                                          isBodyweight: true, isCustom: false)

    private func exercise(_ base: StrengthExercise, _ sets: [SetEntry]) -> WorkoutExercise {
        WorkoutExercise(exercise: base, sets: sets)
    }

    @Test("Warm-ups are about 50 % × 8 and 70 % × 5, rounded to 2.5 kg")
    func kilograms() {
        let sets = StrengthRules.warmUpSets(workingWeightKg: 80, unit: .kilograms)
        #expect(sets.map(\.weightKg) == [40, 55])
        #expect(sets.map(\.reps) == [8, 5])
        #expect(sets.allSatisfy { $0.isWarmup && !$0.isDone })
        // 72.5 × 0.5 = 36.25 → 37.5; × 0.7 = 50.75 → 50.
        #expect(StrengthRules.warmUpSets(workingWeightKg: 72.5, unit: .kilograms).map(\.weightKg) == [37.5, 50])
    }

    @Test("In pounds the weights are whole 5 lb steps")
    func pounds() {
        // 100 kg ≈ 220.5 lb: 110.2 → 110 lb, 154.3 → 155 lb.
        let shown = StrengthRules.warmUpSets(workingWeightKg: 100, unit: .pounds)
            .compactMap(\.weightKg).map { (WeightUnit.pounds.display(fromKilograms: $0) * 1000).rounded() / 1000 }
        #expect(shown == [110, 155])
    }

    @Test("A light working weight keeps at least one step and never goes above it")
    func light() {
        let sets = StrengthRules.warmUpSets(workingWeightKg: 4, unit: .kilograms)
        #expect(sets.compactMap(\.weightKg).allSatisfy { $0 >= 2.5 && $0 <= 4 })
        #expect(StrengthRules.roundedToPlateStep(1, unit: .kilograms, cap: 2) == 2)
    }

    @Test("The working weight: the first working set's, else last time's top set; none for bodyweight or with warm-ups")
    func workingWeight() {
        let current = exercise(bench, [SetEntry(index: 0, weightKg: 70, reps: 8)])
        #expect(StrengthRules.warmUpWorkingWeight(for: current, last: nil, unit: .kilograms) == 70)

        let empty = exercise(bench, [SetEntry(index: 0)])
        let last = exercise(bench, [SetEntry(index: 0, weightKg: 75, reps: 8, isDone: true),
                                    SetEntry(index: 1, weightKg: 80, reps: 6, isDone: true),
                                    SetEntry(index: 2, weightKg: 100, reps: 5, isDone: true, isWarmup: true)])
        #expect(StrengthRules.warmUpWorkingWeight(for: empty, last: last, unit: .kilograms) == 80)
        #expect(StrengthRules.warmUpWorkingWeight(for: empty, last: nil, unit: .kilograms) == nil)

        let warmedUp = exercise(bench, [SetEntry(index: 0, weightKg: 40, reps: 8, isWarmup: true),
                                        SetEntry(index: 1, weightKg: 80, reps: 5)])
        #expect(StrengthRules.warmUpWorkingWeight(for: warmedUp, last: nil, unit: .kilograms) == nil)
        #expect(StrengthRules.warmUpWorkingWeight(for: exercise(pullUp, [SetEntry(index: 0, reps: 8)]), last: nil, unit: .kilograms) == nil)
    }

    @Test("Done warm-ups count in no volume, best set, e1RM or working set count")
    func excluded() {
        let sets = StrengthRules.warmUpSets(workingWeightKg: 100, unit: .kilograms).map {
            var set = $0
            set.isDone = true
            return set
        } + [SetEntry(index: 2, weightKg: 60, reps: 5, isDone: true)]
        let done = exercise(bench, sets)
        let session = WorkoutSession(title: "Upper body", start: .now, exercises: [done])
        let summary = StrengthRules.summary(of: session, history: [], end: .now, bodyWeightKg: nil)
        #expect(summary.totalVolumeKg == 300)
        #expect(summary.setCount == 1)
        #expect(summary.totalSetCount == 1)
        #expect(StrengthRules.bestSet(of: done, bodyWeightKg: nil)?.weightKg == 60)
        #expect(StrengthRules.doneSetCount(session) == 1)
        #expect(sets.prefix(2).allSatisfy { StrengthRules.estimatedOneRepMax($0, bodyWeightKg: nil) == nil })
    }

    @Test("Only warm-ups done is like nothing done: no save, no DONE day, no record")
    func warmUpOnly() {
        let warmUps = StrengthRules.warmUpSets(workingWeightKg: 80, unit: .kilograms).map {
            var set = $0
            set.isDone = true
            return set
        }
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let session = WorkoutSession(title: "Upper body", start: start, end: start.addingTimeInterval(20 * 60),
                                     exercises: [exercise(bench, warmUps + [SetEntry(index: 2, weightKg: 80, reps: 5)])])
        #expect(StrengthRules.doneSetCount(session) == 0)
        #expect(!TrainingWeek.countsAsDone(session))
        #expect(StrengthProgress.records(of: bench.id, in: [session]).isEmpty)
    }
}

@Suite("Warm-up sets: light weights and the engine")
struct StrengthWarmUpMoreTests {
    private let bench = StrengthExercise(id: "bench-press", name: "Bench press", muscleGroup: .chest, equipment: .barbell,
                                         isBodyweight: false, isCustom: false)

    @Test("No card at two plate steps or less: 5 kg, 10 lb")
    func lightWorkingWeight() {
        let five = WorkoutExercise(exercise: bench, sets: [SetEntry(index: 0, weightKg: 5, reps: 10)])
        #expect(StrengthRules.warmUpWorkingWeight(for: five, last: nil, unit: .kilograms) == nil)
        let sevenAndAHalf = WorkoutExercise(exercise: bench, sets: [SetEntry(index: 0, weightKg: 7.5, reps: 10)])
        #expect(StrengthRules.warmUpWorkingWeight(for: sevenAndAHalf, last: nil, unit: .kilograms) == 7.5)
        let tenPounds = WorkoutExercise(exercise: bench, sets: [SetEntry(index: 0, weightKg: WeightUnit.pounds.kilograms(fromDisplay: 10), reps: 10)])
        #expect(StrengthRules.warmUpWorkingWeight(for: tenPounds, last: nil, unit: .pounds) == nil)
    }

    @Test("With an empty first set, last time's top working set is the weight")
    func fromLastSession() {
        let empty = WorkoutExercise(exercise: bench, sets: [SetEntry(index: 0), SetEntry(index: 1)])
        let last = WorkoutExercise(exercise: bench, sets: [SetEntry(index: 0, weightKg: 60, reps: 8, isDone: true),
                                                           SetEntry(index: 1, weightKg: 70, reps: 6, isDone: true)])
        #expect(StrengthRules.warmUpWorkingWeight(for: empty, last: last, unit: .kilograms) == 70)
    }

    @MainActor
    @Test("Adding warm-ups twice adds them once")
    func addTwice() throws {
        let store = try LocalStore.inMemory()
        let engine = StrengthSessionEngine(store: store, now: { Date(timeIntervalSince1970: 1_800_000_000) })
        engine.start(title: "Upper body")
        engine.addExercise(bench)
        let exercise = try #require(engine.session?.exercises.first)
        let first = try #require(exercise.sets.first)
        engine.setWeight(80, setID: first.id, exerciseID: exercise.id)
        engine.addWarmUpSets(exerciseID: exercise.id, unit: .kilograms)
        let count = engine.exercise(id: exercise.id)?.sets.count
        engine.addWarmUpSets(exerciseID: exercise.id, unit: .kilograms)
        let sets = try #require(engine.exercise(id: exercise.id)?.sets)
        #expect(sets.count == count)
        #expect(sets.filter(\.isWarmup).count == 2)
    }

    @MainActor
    @Test("Finishing with only warm-ups done saves nothing and keeps the session open")
    func finishWarmUpOnly() throws {
        let store = try LocalStore.inMemory()
        let engine = StrengthSessionEngine(store: store, now: { Date(timeIntervalSince1970: 1_800_000_000) })
        engine.start(title: "Upper body")
        engine.addExercise(bench)
        let exercise = try #require(engine.session?.exercises.first)
        let first = try #require(exercise.sets.first)
        engine.setWeight(80, setID: first.id, exerciseID: exercise.id)
        engine.addWarmUpSets(exerciseID: exercise.id, unit: .kilograms)
        for set in try #require(engine.exercise(id: exercise.id)?.sets).filter(\.isWarmup) {
            _ = engine.toggleDone(setID: set.id, exerciseID: exercise.id)
        }
        #expect(try engine.finish() == nil)
        #expect(engine.session != nil)
    }
}

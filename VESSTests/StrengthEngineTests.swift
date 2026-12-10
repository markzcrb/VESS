import Foundation
import SwiftData
import Testing
@testable import VESS

@Suite("Strength rules")
struct StrengthRulesTests {
    @Test("Epley: 100 kg × 5 is about 116.7 kg; 1 rep is about the weight × 1.033")
    func epley() {
        let five = SetEntry(index: 0, weightKg: 100, reps: 5, isDone: true)
        #expect(StrengthRules.estimatedOneRepMax(five, bodyWeightKg: nil)?.isApproximately(116.667, tolerance: 0.001) == true)
        let one = SetEntry(index: 0, weightKg: 100, reps: 1, isDone: true)
        #expect(StrengthRules.estimatedOneRepMax(one, bodyWeightKg: nil)?.isApproximately(103.333, tolerance: 0.001) == true)
    }

    @Test("No e1RM for warm-ups, undone sets, bodyweight sets, or reps outside 1–12")
    func e1RMLimits() {
        #expect(StrengthRules.estimatedOneRepMax(SetEntry(index: 0, weightKg: 60, reps: 5, isDone: true, isWarmup: true), bodyWeightKg: nil) == nil)
        #expect(StrengthRules.estimatedOneRepMax(SetEntry(index: 0, weightKg: 60, reps: 5, isDone: false), bodyWeightKg: nil) == nil)
        #expect(StrengthRules.estimatedOneRepMax(SetEntry(index: 0, weightKg: nil, reps: 5, isDone: true), bodyWeightKg: nil) == nil)
        #expect(StrengthRules.estimatedOneRepMax(SetEntry(index: 0, weightKg: 60, reps: 13, isDone: true), bodyWeightKg: nil) == nil)
        #expect(StrengthRules.estimatedOneRepMax(SetEntry(index: 0, weightKg: 60, reps: 0, isDone: true), bodyWeightKg: nil) == nil)
        #expect(StrengthRules.estimatedOneRepMax(SetEntry(index: 0, weightKg: 60, reps: 12, isDone: true), bodyWeightKg: nil) != nil)
    }
}

@MainActor
@Suite("Bodyweight sets")
struct StrengthBodyweightTests {
    private let pullUp = StrengthExercise(id: "pull-up", name: "Pull-up", muscleGroup: .back, equipment: .bodyweight, isBodyweight: true, isCustom: false)

    private func session(end: Date?) throws -> WorkoutSession {
        let start = try TestClock.date(2026, 12, 10, 15)
        return WorkoutSession(title: "Strength", start: start, end: end, exercises: [
            WorkoutExercise(exercise: pullUp, sets: [SetEntry(index: 0, weightKg: nil, reps: 10, isDone: true),
                                                     SetEntry(index: 1, weightKg: nil, reps: 8, isDone: false)]),
        ])
    }

    @Test("With a body weight, BW × 10 counts body weight × reps in volume, e1RM, summary, share card and stats")
    func withBodyWeight() throws {
        let set = SetEntry(index: 0, weightKg: nil, reps: 10, isDone: true)
        #expect(set.volumeKg(bodyWeightKg: 80) == 800)
        #expect(try #require(StrengthRules.estimatedOneRepMax(set, bodyWeightKg: 80)).isApproximately(106.667, tolerance: 0.001))
        // Added weight is the set's own; body weight only fills a set without one.
        #expect(SetEntry(index: 0, weightKg: 10, reps: 5, isDone: true).volumeKg(bodyWeightKg: 80) == 50)

        let start = try TestClock.date(2026, 12, 10, 15)
        let finished = try session(end: start.addingTimeInterval(1_800))
        let summary = StrengthRules.summary(of: finished, history: [], end: start.addingTimeInterval(1_800), bodyWeightKg: 80)
        #expect(summary.totalVolumeKg == 800)
        #expect(!summary.isBodyweightOnlyWithoutWeight)
        #expect(summary.exercises[0].bestEstimatedOneRepMax != nil)
        #expect(ShareCardContent(summary: summary, unit: .kilograms).volume == 800)
        #expect(StrengthActivity.session(finished, weightKilograms: 80)?.volumeKg == 800)

        let stats = StrengthStats.compute(sessions: [finished], muscleGroups: [:], range: .month,
                                          now: start.addingTimeInterval(3_600), calendar: TestClock.utc, bodyWeightKg: 80)
        #expect(stats.volumeKg.value == 800)
        let records = StrengthStats.personalRecords(sessions: [finished], range: .all, now: start.addingTimeInterval(3_600),
                                                    calendar: TestClock.utc, bodyWeightKg: 80)
        #expect(records.map(\.exerciseId) == [pullUp.id])
    }

    @Test("Without a body weight, BW sets count reps only: no volume, no e1RM, the summary and card say so instead of 0 kg")
    func withoutBodyWeight() throws {
        let set = SetEntry(index: 0, weightKg: nil, reps: 10, isDone: true)
        #expect(set.volumeKg(bodyWeightKg: nil) == 0)
        #expect(StrengthRules.estimatedOneRepMax(set, bodyWeightKg: nil) == nil)

        let start = try TestClock.date(2026, 12, 10, 15)
        let finished = try session(end: start.addingTimeInterval(1_800))
        let summary = StrengthRules.summary(of: finished, history: [], end: start.addingTimeInterval(1_800), bodyWeightKg: nil)
        #expect(summary.setCount == 1)
        #expect(summary.isBodyweightOnlyWithoutWeight)
        #expect(summary.exercises[0].bestSet?.reps == 10, "the best set is the one with the most reps")
        let card = ShareCardContent(summary: summary, unit: .kilograms)
        #expect(card.volume == nil)
        #expect(StrengthShareCard.volume(card) == "—")
    }
}

@Suite("Strength session engine")
struct StrengthEngineTests {
    private let bench = StrengthExercise(id: "bench-press", name: "Bench press", muscleGroup: .chest, equipment: .barbell, isBodyweight: false, isCustom: false)
    private let pullUp = StrengthExercise(id: "pull-up", name: "Pull-up", muscleGroup: .back, equipment: .bodyweight, isBodyweight: true, isCustom: false)

    /// A finished Monday session: a 40 × 10 warm-up, then 70 × 8, 70 × 8, 70 × 7.
    private func seedLastSession(in store: LocalStore) throws -> Date {
        let start = try TestClock.date(2026, 12, 7, 18)
        var exercise = WorkoutExercise(exercise: bench)
        exercise.sets = [
            SetEntry(index: 0, weightKg: 40, reps: 10, isDone: true, isWarmup: true),
            SetEntry(index: 1, weightKg: 70, reps: 8, isDone: true),
            SetEntry(index: 2, weightKg: 70, reps: 8, isDone: true),
            SetEntry(index: 3, weightKg: 70, reps: 7, isDone: true),
        ]
        try store.save(WorkoutSession(title: "Upper body", start: start, end: start.addingTimeInterval(3_600), exercises: [exercise]))
        return start
    }

    private func makeEngine(_ store: LocalStore, at date: Date) -> StrengthSessionEngine {
        StrengthSessionEngine(store: store, now: { date })
    }

    @Test("Adding an exercise prefills last time's sets, and Previous matches warm-ups and working sets by position")
    func previousLookup() throws {
        let store = try LocalStore.inMemory()
        let last = try seedLastSession(in: store)
        let engine = makeEngine(store, at: last.addingTimeInterval(3 * 86_400))
        engine.start(title: "Upper body")
        engine.addExercise(bench)

        let exercise = try #require(engine.session?.exercises.first)
        #expect(exercise.sets.map(\.reps) == [10, 8, 8, 7])
        #expect(exercise.sets.map(\.isDone) == [false, false, false, false])
        #expect(exercise.sets.map(\.index) == [0, 1, 2, 3])
        #expect(engine.previous(setID: exercise.sets[0].id, exerciseID: exercise.id)?.weightKg == 40)
        #expect(engine.previous(setID: exercise.sets[3].id, exerciseID: exercise.id)?.reps == 7)

        engine.addSet(exerciseID: exercise.id)
        let added = try #require(engine.exercise(id: exercise.id)?.sets.last)
        #expect(added.weightKg == 70 && added.reps == 7 && !added.isDone && added.index == 4)
        #expect(engine.previous(setID: added.id, exerciseID: exercise.id) == nil)
    }

    @Test("With no history, an exercise gets three empty sets and no Previous")
    func noHistory() throws {
        let store = try LocalStore.inMemory()
        let engine = makeEngine(store, at: try TestClock.date(2026, 12, 7, 18))
        engine.start(title: "Strength")
        engine.addExercise(pullUp)
        let exercise = try #require(engine.session?.exercises.first)
        #expect(exercise.sets.count == 3)
        #expect(engine.previous(setID: exercise.sets[0].id, exerciseID: exercise.id) == nil)
    }

    @Test("A set beating the best e1RM is a new best; warm-ups never are; a later, lower set isn't")
    func newBest() throws {
        let store = try LocalStore.inMemory()
        let last = try seedLastSession(in: store)
        let engine = makeEngine(store, at: last.addingTimeInterval(3 * 86_400))
        engine.start(title: "Upper body")
        engine.addExercise(bench)
        let exercise = try #require(engine.session?.exercises.first)
        let ids = exercise.sets.map(\.id)
        // Best before: 70 × 8 = 88.67 kg.
        #expect(engine.historyBest(exerciseId: bench.id)?.isApproximately(88.667, tolerance: 0.001) == true)

        engine.setWeight(200, setID: ids[0], exerciseID: exercise.id) // a heavy warm-up
        #expect(engine.toggleDone(setID: ids[0], exerciseID: exercise.id) == .done(isNewBest: false))

        engine.setWeight(72.5, setID: ids[1], exerciseID: exercise.id)
        #expect(engine.toggleDone(setID: ids[1], exerciseID: exercise.id) == .done(isNewBest: true))   // 91.8

        engine.setWeight(72.5, setID: ids[2], exerciseID: exercise.id)
        engine.setReps(9, setID: ids[2], exerciseID: exercise.id)
        #expect(engine.toggleDone(setID: ids[2], exerciseID: exercise.id) == .done(isNewBest: true))   // 94.25

        engine.setWeight(72.5, setID: ids[3], exerciseID: exercise.id)
        #expect(engine.toggleDone(setID: ids[3], exerciseID: exercise.id) == .done(isNewBest: false))  // 89.4

        #expect(engine.toggleDone(setID: ids[3], exerciseID: exercise.id) == .undone)
        #expect(engine.restEndsAt == nil)

        // Clearing the reps of a done set un-checks it.
        engine.setReps(0, setID: ids[2], exerciseID: exercise.id)
        #expect(engine.exercise(id: exercise.id)?.sets[2].isDone == false)
    }

    @Test("Deleting a set renumbers the rest")
    func deleteSet() throws {
        let store = try LocalStore.inMemory()
        let last = try seedLastSession(in: store)
        let engine = makeEngine(store, at: last.addingTimeInterval(86_400))
        engine.start(title: "Upper body")
        engine.addExercise(bench)
        let exercise = try #require(engine.session?.exercises.first)
        engine.deleteSet(id: exercise.sets[1].id, exerciseID: exercise.id)
        #expect(engine.exercise(id: exercise.id)?.sets.map(\.index) == [0, 1, 2])
        #expect(engine.exercise(id: exercise.id)?.sets.map(\.reps) == [10, 8, 7])
    }

    @Test("Long-press warm-up toggles; a warm-up's e1RM is ignored")
    func warmup() throws {
        let store = try LocalStore.inMemory()
        let last = try seedLastSession(in: store)
        let engine = makeEngine(store, at: last.addingTimeInterval(86_400))
        engine.start(title: "Upper body")
        engine.addExercise(bench)
        let exercise = try #require(engine.session?.exercises.first)
        let set = exercise.sets[1]
        engine.toggleWarmup(setID: set.id, exerciseID: exercise.id)
        #expect(engine.exercise(id: exercise.id)?.sets[1].isWarmup == true)
        engine.setWeight(150, setID: set.id, exerciseID: exercise.id)
        #expect(engine.toggleDone(setID: set.id, exerciseID: exercise.id) == .done(isNewBest: false))
    }

    @Test("A set needs reps, and a weight unless it is bodyweight")
    func doneNeedsValues() throws {
        let store = try LocalStore.inMemory()
        let engine = makeEngine(store, at: try TestClock.date(2026, 12, 7, 18))
        engine.start(title: "Strength")
        engine.addExercise(bench)
        engine.addExercise(pullUp)
        let benchID = try #require(engine.session?.exercises[0].id)
        let pullID = try #require(engine.session?.exercises[1].id)
        let benchSet = try #require(engine.exercise(id: benchID)?.sets[0].id)
        let pullSet = try #require(engine.exercise(id: pullID)?.sets[0].id)

        engine.setReps(8, setID: benchSet, exerciseID: benchID)
        #expect(engine.toggleDone(setID: benchSet, exerciseID: benchID) == nil)
        engine.setReps(10, setID: pullSet, exerciseID: pullID)
        #expect(engine.toggleDone(setID: pullSet, exerciseID: pullID) == .done(isNewBest: false))
        #expect(engine.restEndsAt != nil)
    }

    @Test("The session survives a relaunch: a new engine on the same store resumes it, notes included")
    func survivesRelaunch() throws {
        let url = URL.temporaryDirectory.appending(path: "strength-\(UUID().uuidString).store")
        defer { try? FileManager.default.removeItem(at: url) }
        let now = try TestClock.date(2026, 12, 8, 18)
        let sessionID: UUID
        do {
            let store = try LocalStore.onDisk(at: url)
            let engine = makeEngine(store, at: now)
            engine.start(title: "Upper body")
            engine.addExercise(bench)
            let exercise = try #require(engine.session?.exercises.first)
            engine.setWeight(72.5, setID: exercise.sets[0].id, exerciseID: exercise.id)
            engine.setReps(8, setID: exercise.sets[0].id, exerciseID: exercise.id)
            engine.toggleDone(setID: exercise.sets[0].id, exerciseID: exercise.id)
            engine.setNote("  Pause at the bottom ", exerciseID: exercise.id)
            engine.setSessionNote("Slept badly")
            sessionID = try #require(engine.session?.id)
        }
        let relaunched = try LocalStore.onDisk(at: url)
        let engine = makeEngine(relaunched, at: now.addingTimeInterval(600))
        #expect(engine.resume())
        let session = try #require(engine.session)
        #expect(session.id == sessionID)
        #expect(session.note == "Slept badly")
        #expect(session.exercises[0].note == "Pause at the bottom")
        #expect(session.exercises[0].sets[0].isDone && session.exercises[0].sets[0].weightKg == 72.5)

        // Starting again resumes rather than opening a second session.
        engine.start(title: "Another")
        #expect(engine.session?.id == sessionID)
    }

    @Test("Finish keeps done sets, ends the session and summarises it; with none done it saves nothing")
    func finish() throws {
        let store = try LocalStore.inMemory()
        let last = try seedLastSession(in: store)
        let now = last.addingTimeInterval(86_400)
        let engine = makeEngine(store, at: now)
        engine.start(title: "Upper body")
        engine.addExercise(bench)
        engine.addExercise(pullUp)
        #expect(try engine.finish() == nil)
        #expect(engine.isActive)

        let exercise = try #require(engine.session?.exercises.first)
        engine.setWeight(72.5, setID: exercise.sets[1].id, exerciseID: exercise.id)
        engine.setReps(9, setID: exercise.sets[1].id, exerciseID: exercise.id)
        engine.toggleDone(setID: exercise.sets[1].id, exerciseID: exercise.id)

        let open = try #require(engine.session)
        let workingSets = open.exercises.flatMap(\.sets).filter { !$0.isWarmup }.count
        #expect(workingSets > 1, "undone working sets are part of the total")
        let summary = try #require(try engine.finish())
        #expect(!engine.isActive && store.activeWorkoutSession == nil)
        #expect(summary.sessionId == open.id)
        #expect(summary.totalSetCount == workingSets, "the total counts the working sets before Finish trimmed the undone ones")
        #expect(summary.title == "Upper body" && summary.date == now)
        #expect(summary.setCount == 1 && summary.totalVolumeKg == 652.5)
        #expect(summary.exercises.map(\.name) == ["Bench press"])
        #expect(summary.exercises[0].bestSet?.reps == 9)
        #expect(summary.newBests.map(\.exerciseId) == [bench.id])

        let saved = try #require(store.finishedWorkoutSessions.first)
        #expect(saved.exercises.count == 1 && saved.exercises[0].sets.count == 1 && saved.exercises[0].sets[0].index == 0)
        #expect(saved.id == summary.sessionId)
    }

    @Test("Discarding deletes the open session")
    func discard() throws {
        let store = try LocalStore.inMemory()
        let engine = makeEngine(store, at: try TestClock.date(2026, 12, 7, 18))
        engine.start(title: "Strength")
        #expect(store.activeWorkoutSession != nil)
        try engine.discard()
        #expect(store.activeWorkoutSession == nil && !engine.isActive)
    }

    @Test("Add › Workout › Strength: Start creates one active session; a second tap, from a title or a template, resumes it")
    func addSheetStartResumes() throws {
        let store = try LocalStore.inMemory()
        let now = try TestClock.date(2026, 12, 7, 18)
        let engine = makeEngine(store, at: now)
        #expect(!engine.isActive)

        engine.start(title: "Strength")
        let first = try #require(engine.session)
        #expect(engine.isActive && store.activeWorkoutSession?.id == first.id)

        // Another tap on "Continue workout", and a template row: the same session.
        engine.start(title: "Strength")
        let template = WorkoutTemplate(name: "Upper", exercises: [
            TemplateExercise(exerciseId: bench.id, exerciseName: bench.name, isBodyweight: false, targetSets: 3, restSeconds: 90)
        ], createdAt: now)
        engine.start(from: template)
        #expect(engine.session?.id == first.id && engine.session?.exercises.isEmpty == true)

        // After a relaunch the tap still resumes it.
        let relaunched = makeEngine(store, at: now)
        relaunched.start(title: "Strength")
        #expect(relaunched.session?.id == first.id)

        // Discarding leaves nothing open: there was never a second session.
        // (`finish()` keeps an empty session open and returns nil.)
        try relaunched.discard()
        #expect(store.activeWorkoutSession == nil)
        #expect(store.finishedWorkoutSessions.isEmpty, "an empty session saves nothing")
    }

    @Test("Repeat last starts with the last session's exercises, prefilled")
    func repeatLast() throws {
        let store = try LocalStore.inMemory()
        let last = try seedLastSession(in: store)
        let engine = makeEngine(store, at: last.addingTimeInterval(86_400))
        engine.repeatLast()
        #expect(engine.session?.title == "Upper body")
        #expect(engine.session?.exercises.map(\.exerciseId) == [bench.id])
        #expect(engine.session?.exercises.first?.sets.map(\.reps) == [10, 8, 8, 7])
    }

    @Test("Move, replace and remove an exercise")
    func editExercises() throws {
        let store = try LocalStore.inMemory()
        let engine = makeEngine(store, at: try TestClock.date(2026, 12, 7, 18))
        engine.start(title: "Strength")
        engine.addExercise(bench)
        engine.addExercise(pullUp)
        let pullID = try #require(engine.session?.exercises[1].id)
        engine.moveExercise(id: pullID, by: -1)
        #expect(engine.session?.exercises.map(\.exerciseId) == [pullUp.id, bench.id])
        let chinUp = StrengthExercise(id: "chin-up", name: "Chin-up", muscleGroup: .back, equipment: .bodyweight, isBodyweight: true, isCustom: false)
        engine.replaceExercise(id: pullID, with: chinUp)
        #expect(engine.exercise(id: pullID)?.exerciseName == "Chin-up")
        engine.setRest(seconds: 90, exerciseID: pullID)
        #expect(engine.exercise(id: pullID)?.restSeconds == 90)
        engine.removeExercise(id: pullID)
        #expect(engine.session?.exercises.map(\.exerciseId) == [bench.id])
        #expect(store.activeWorkoutSession?.exercises.count == 1)
    }
}

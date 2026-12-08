import Foundation
import Testing
@testable import VESS

@Suite("Rest timer")
struct RestTimerTests {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func timer(_ seconds: Int = 120) -> RestTimer {
        RestTimer(exerciseID: UUID(), setID: UUID(), startedAt: start, seconds: seconds)
    }

    @Test("It counts down on wall-clock time and is over at its end")
    func countsDown() {
        let rest = timer()
        #expect(rest.remaining(at: start) == 120)
        #expect(rest.remaining(at: start.addingTimeInterval(48)) == 72)
        #expect(rest.fractionLeft(at: start.addingTimeInterval(60)) == 0.5)
        #expect(!rest.isOver(at: start.addingTimeInterval(119)))
        #expect(rest.isOver(at: start.addingTimeInterval(120)))
        #expect(rest.remaining(at: start.addingTimeInterval(500)) == 0)
    }

    @Test("+15 s and −15 s move the end and the total")
    func adjusts() {
        var rest = timer()
        rest.adjust(by: RestTimer.step, now: start.addingTimeInterval(10))
        #expect(rest.duration == 135)
        #expect(rest.remaining(at: start.addingTimeInterval(10)) == 125)
        rest.adjust(by: -RestTimer.step, now: start.addingTimeInterval(10))
        rest.adjust(by: -RestTimer.step, now: start.addingTimeInterval(10))
        #expect(rest.duration == 105)
    }

    @Test("−15 s with less than 15 s left ends the rest now, never in the past")
    func minusClampsToNow() {
        var rest = timer()
        let now = start.addingTimeInterval(110)
        rest.adjust(by: -RestTimer.step, now: now)
        #expect(rest.endsAt == now)
        #expect(rest.isOver(at: now))
    }

    @Test("A rest that is over doesn't change")
    func overIsFinal() {
        var rest = timer()
        rest.adjust(by: RestTimer.step, now: start.addingTimeInterval(200))
        #expect(rest.duration == 120)
    }

    @Test("A rest time of zero is over at once; a negative one is zero")
    func zero() {
        #expect(timer(0).isOver(at: start))
        #expect(timer(-5).duration == 0)
    }
}

@MainActor
@Suite("Rest timer in the session")
struct StrengthRestEngineTests {
    private let bench = StrengthExercise(id: "bench-press", name: "Bench press", muscleGroup: .chest, equipment: .barbell, isBodyweight: false, isCustom: false)
    private let row = StrengthExercise(id: "barbell-row", name: "Barbell row", muscleGroup: .back, equipment: .barbell, isBodyweight: false, isCustom: false)

    /// A session with bench press (3 sets of 70 × 8, rest 90 s) and rows (2 sets).
    private func started(_ store: LocalStore, clock: @escaping () -> Date) throws -> (StrengthSessionEngine, WorkoutExercise) {
        let engine = StrengthSessionEngine(store: store, now: clock)
        engine.start(title: "Upper body")
        engine.addExercise(bench, targetSets: 3, restSeconds: 90)
        engine.addExercise(row, targetSets: 2)
        for exercise in engine.session?.exercises ?? [] {
            for set in exercise.sets {
                engine.setWeight(70, setID: set.id, exerciseID: exercise.id)
                engine.setReps(8, setID: set.id, exerciseID: exercise.id)
            }
        }
        return (engine, try #require(engine.session?.exercises.first))
    }

    @Test("Checking a set starts the exercise's rest; checking the next one restarts it")
    func startsOnCheck() throws {
        let store = try LocalStore.inMemory()
        var now = try TestClock.date(2026, 12, 8, 18)
        let (engine, exercise) = try started(store) { now }
        #expect(engine.rest == nil)

        engine.toggleDone(setID: exercise.sets[0].id, exerciseID: exercise.id)
        let first = try #require(engine.rest)
        #expect(first.setID == exercise.sets[0].id)
        #expect(first.duration == 90)
        #expect(first.endsAt == now.addingTimeInterval(90))

        now = now.addingTimeInterval(30)
        engine.toggleDone(setID: exercise.sets[1].id, exerciseID: exercise.id)
        #expect(engine.rest?.setID == exercise.sets[1].id)
        #expect(engine.rest?.endsAt == now.addingTimeInterval(90))
    }

    @Test("A rest time of 0 starts no rest")
    func noRest() throws {
        let store = try LocalStore.inMemory()
        let now = try TestClock.date(2026, 12, 8, 18)
        let (engine, exercise) = try started(store) { now }
        engine.setRest(seconds: 0, exerciseID: exercise.id)
        engine.toggleDone(setID: exercise.sets[0].id, exerciseID: exercise.id)
        #expect(engine.rest == nil)
    }

    @Test("Un-checking the set that started the rest stops it; un-checking another set doesn't")
    func uncheckStops() throws {
        let store = try LocalStore.inMemory()
        let now = try TestClock.date(2026, 12, 8, 18)
        let (engine, exercise) = try started(store) { now }
        engine.toggleDone(setID: exercise.sets[0].id, exerciseID: exercise.id)
        engine.toggleDone(setID: exercise.sets[1].id, exerciseID: exercise.id)
        engine.toggleDone(setID: exercise.sets[0].id, exerciseID: exercise.id)
        #expect(engine.rest?.setID == exercise.sets[1].id)
        engine.toggleDone(setID: exercise.sets[1].id, exerciseID: exercise.id)
        #expect(engine.rest == nil)
    }

    @Test("+15 s, −15 s and Skip")
    func adjustAndSkip() throws {
        let store = try LocalStore.inMemory()
        var now = try TestClock.date(2026, 12, 8, 18)
        let (engine, exercise) = try started(store) { now }
        engine.toggleDone(setID: exercise.sets[0].id, exerciseID: exercise.id)
        let end = try #require(engine.restEndsAt)

        engine.adjustRest(by: RestTimer.step)
        #expect(engine.restEndsAt == end.addingTimeInterval(15))
        engine.adjustRest(by: -RestTimer.step)
        engine.adjustRest(by: -RestTimer.step)
        #expect(engine.restEndsAt == end.addingTimeInterval(-15))

        now = now.addingTimeInterval(10)
        engine.skipRest()
        #expect(engine.rest == nil)
        #expect(store.activeWorkoutSession?.rest == nil)
    }

    @Test("At zero the rest ends once, so the haptic plays once")
    func endsOnce() throws {
        let store = try LocalStore.inMemory()
        var now = try TestClock.date(2026, 12, 8, 18)
        let (engine, exercise) = try started(store) { now }
        engine.toggleDone(setID: exercise.sets[0].id, exerciseID: exercise.id)

        now = now.addingTimeInterval(89)
        #expect(!engine.endRestIfOver())
        #expect(engine.rest != nil)
        now = now.addingTimeInterval(1)
        #expect(engine.endRestIfOver())
        #expect(engine.rest == nil)
        #expect(!engine.endRestIfOver())
    }

    @Test("A running rest survives a relaunch with the same end; one that ran out while closed is dropped")
    func relaunch() throws {
        let store = try LocalStore.inMemory()
        var now = try TestClock.date(2026, 12, 8, 18)
        let (engine, exercise) = try started(store) { now }
        engine.toggleDone(setID: exercise.sets[0].id, exerciseID: exercise.id)
        engine.adjustRest(by: RestTimer.step)
        let saved = try #require(engine.rest)

        // Killed 40 s in, relaunched.
        now = now.addingTimeInterval(40)
        let relaunched = StrengthSessionEngine(store: store, now: { now })
        #expect(relaunched.resume())
        #expect(relaunched.rest == saved)
        #expect(relaunched.rest?.remaining(at: now) == 65)

        // Killed again, relaunched after the end.
        now = now.addingTimeInterval(120)
        let late = StrengthSessionEngine(store: store, now: { now })
        #expect(late.resume())
        #expect(late.rest == nil)
        #expect(store.activeWorkoutSession?.rest == nil)
        #expect(late.session?.exercises.first?.sets.first?.isDone == true)
    }

    @Test("Finish and Discard end the rest; a finished session keeps none")
    func finishAndDiscard() throws {
        let store = try LocalStore.inMemory()
        let now = try TestClock.date(2026, 12, 8, 18)
        let (engine, exercise) = try started(store) { now }
        engine.toggleDone(setID: exercise.sets[0].id, exerciseID: exercise.id)
        try engine.finish()
        #expect(engine.rest == nil)
        #expect(store.finishedWorkoutSessions.first?.rest == nil)

        let (other, otherExercise) = try started(store) { now }
        other.toggleDone(setID: otherExercise.sets[0].id, exerciseID: otherExercise.id)
        try other.discard()
        #expect(other.rest == nil)
        #expect(store.activeWorkoutSession == nil)
    }

    @Test("Next set: the rest's exercise first, then the ones after it, then from the top")
    func nextSet() throws {
        let store = try LocalStore.inMemory()
        let now = try TestClock.date(2026, 12, 8, 18)
        let (engine, bench) = try started(store) { now }
        let rows = try #require(engine.session?.exercises.last)

        engine.toggleDone(setID: bench.sets[0].id, exerciseID: bench.id)
        #expect(engine.nextSet?.set.id == bench.sets[1].id)

        engine.toggleDone(setID: bench.sets[1].id, exerciseID: bench.id)
        engine.toggleDone(setID: bench.sets[2].id, exerciseID: bench.id)
        #expect(engine.nextSet?.exercise.id == rows.id)
        #expect(engine.nextSet?.set.id == rows.sets[0].id)

        // Rows done first, bench left: wraps to the top.
        let (wrap, wrapBench) = try started(try LocalStore.inMemory()) { now }
        let wrapRows = try #require(wrap.session?.exercises.last)
        for set in wrapRows.sets { wrap.toggleDone(setID: set.id, exerciseID: wrapRows.id) }
        #expect(wrap.nextSet?.set.id == wrapBench.sets[0].id)

        for set in wrapBench.sets { wrap.toggleDone(setID: set.id, exerciseID: wrapBench.id) }
        #expect(wrap.nextSet == nil)
    }

    @Test("Undo puts a deleted set and a removed exercise back where they were, as they were")
    func undoDelete() throws {
        let store = try LocalStore.inMemory()
        let now = try TestClock.date(2026, 12, 8, 18)
        let (engine, bench) = try started(store) { now }
        engine.toggleDone(setID: bench.sets[1].id, exerciseID: bench.id)
        let done = try #require(engine.exercise(id: bench.id)?.sets[1])

        let removedSet = try #require(engine.deleteSet(id: done.id, exerciseID: bench.id))
        #expect(engine.exercise(id: bench.id)?.sets.count == 2)
        engine.restoreSet(removedSet, exerciseID: bench.id)
        #expect(engine.exercise(id: bench.id)?.sets.map(\.id) == bench.sets.map(\.id))
        #expect(engine.exercise(id: bench.id)?.sets[1].isDone == true)
        #expect(engine.exercise(id: bench.id)?.sets.map(\.index) == [0, 1, 2])
        // A second Undo adds nothing.
        engine.restoreSet(removedSet, exerciseID: bench.id)
        #expect(engine.exercise(id: bench.id)?.sets.count == 3)

        let removedExercise = try #require(engine.removeExercise(id: bench.id))
        #expect(engine.session?.exercises.count == 1)
        engine.restoreExercise(removedExercise)
        #expect(engine.session?.exercises.first?.id == bench.id)
        #expect(store.activeWorkoutSession?.exercises.count == 2)
    }

    @Test("Undo after the session ended doesn't reach into the next one")
    func undoAfterFinish() throws {
        let store = try LocalStore.inMemory()
        let now = try TestClock.date(2026, 12, 8, 18)
        let (engine, bench) = try started(store) { now }
        let removed = try #require(engine.removeExercise(id: bench.id))
        try engine.discard()
        engine.start(title: "Legs")
        engine.restoreExercise(removed)
        #expect(engine.session?.exercises.isEmpty == true)
    }
}

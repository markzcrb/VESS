import Foundation
import Observation
import OSLog

/// The strength session in progress (W01): its state, every edit, and
/// persistence. Each change is saved at once, so the session survives the app
/// being closed or killed and `resume()` picks it up on the next launch.
///
/// The finished sessions are read once when a session starts or resumes;
/// "Previous" and new bests are computed from that snapshot.
@Observable
final class StrengthSessionEngine {
    /// What checking a set did, for the view's haptic and the rest timer.
    enum SetCheck: Equatable {
        case done(isNewBest: Bool)
        case undone
    }

    /// Notes are the user's own words; this only stops a runaway paste.
    static let noteLimit = 1_000

    private let store: LocalStore
    private let now: () -> Date
    private let logger = Logger(subsystem: AppLog.subsystem, category: "Strength")

    private(set) var session: WorkoutSession?
    /// Whether launch has looked for a session left open: until then, no
    /// session doesn't yet mean none (the Live Activity waits for it).
    private(set) var hasLookedForOpenSession = false

    private var history: [WorkoutSession] = []
    private var bestByExercise: [String: Double] = [:]
    private var lastByExercise: [String: WorkoutExercise] = [:]
    /// `lastFinishedSession` as of a store change: views read it on every redraw.
    @ObservationIgnored private var lastFinishedCache: (change: Int, session: WorkoutSession?)?

    init(store: LocalStore, now: @escaping () -> Date = { AppClock.now }) {
        self.store = store
        self.now = now
    }

    var isActive: Bool { session != nil }

    /// The profile's body weight: the load of bodyweight sets in volume and e1RM.
    var bodyWeightKg: Double? { store.profile?.weightKilograms }

    var doneSetCount: Int { session.map(StrengthRules.doneSetCount) ?? 0 }

    var totalSetCount: Int { session?.exercises.reduce(0) { $0 + $1.sets.count } ?? 0 }

    /// The rest running now (W02); saved with the session.
    var rest: RestTimer? { session?.rest }

    /// When the current rest ends: the header pill.
    var restEndsAt: Date? { rest?.endsAt }

    // MARK: Start and resume

    /// Picks up the session left open by an earlier launch. `false` if there is none.
    @discardableResult
    func resume() -> Bool {
        hasLookedForOpenSession = true
        guard session == nil else { return true }
        guard var open = store.activeWorkoutSession else { return false }
        loadHistory()
        // A rest that ran out while the app was closed is over: no late haptic.
        if open.rest?.isOver(at: now()) == true {
            open.rest = nil
            session = open
            persist()
        } else {
            session = open
        }
        return true
    }

    /// Starts an empty session, or resumes the open one: there is never more than one.
    func start(title: String, templateId: UUID? = nil) {
        guard !resume() else { return }
        loadHistory()
        session = WorkoutSession(title: title, start: now(), templateId: templateId)
        persist()
    }

    /// The last finished session, for "Repeat last". Fetched again only after
    /// the store changes; reading `changeCount` keeps views observing it.
    var lastFinishedSession: WorkoutSession? {
        let change = store.changeCount
        if let cache = lastFinishedCache, cache.change == change { return cache.session }
        let last = store.lastFinishedWorkoutSession
        lastFinishedCache = (change, last)
        return last
    }

    /// A new session with the last one's exercises, prefilled from it.
    func repeatLast() {
        guard let last = lastFinishedSession else { return }
        start(title: last.title, templateId: last.templateId)
        guard session?.exercises.isEmpty == true else { return }
        for exercise in last.exercises {
            let library = store.strengthExercise(id: exercise.exerciseId) ?? snapshot(of: exercise)
            addExercise(library, restSeconds: exercise.restSeconds)
        }
    }

    /// A new session from a template (Plan › Week, R07): its name and
    /// exercises with their target sets and rest, prefilled from last time
    /// as `addExercise` does. An open session is resumed instead.
    func start(from template: WorkoutTemplate) {
        start(title: template.name, templateId: template.id)
        guard session?.templateId == template.id, session?.exercises.isEmpty == true else { return }
        for exercise in template.exercises {
            let library = store.strengthExercise(id: exercise.exerciseId)
                ?? StrengthExercise(id: exercise.exerciseId, name: exercise.exerciseName, muscleGroup: .fullBody,
                                    equipment: .other, isBodyweight: exercise.isBodyweight, isCustom: true)
            addExercise(library, targetSets: exercise.targetSets, restSeconds: exercise.restSeconds)
        }
    }

    // MARK: Exercises

    /// Adds an exercise with last time's sets prefilled (Previous), topped up
    /// to `targetSets` working sets; with no history, `targetSets` or 3 empty sets.
    func addExercise(_ exercise: StrengthExercise, targetSets: Int? = nil, restSeconds: Int? = nil) {
        guard session != nil else { return }
        let last = lastByExercise[exercise.id]
        var added = WorkoutExercise(exercise: exercise, restSeconds: restSeconds ?? last?.restSeconds ?? WorkoutExercise.defaultRestSeconds)
        if let last {
            added.sets = Self.prefilled(from: last)
            let working = added.sets.filter { !$0.isWarmup }.count
            if let targetSets, targetSets > working {
                let model = added.sets.last { !$0.isWarmup }
                added.sets += (working..<targetSets).map { _ in SetEntry(index: 0, weightKg: model?.weightKg, reps: model?.reps ?? 0) }
            }
        } else {
            added.sets = (0..<max(1, targetSets ?? 3)).map { _ in SetEntry(index: 0) }
        }
        Self.reindex(&added)
        session?.exercises.append(added)
        persist()
    }

    /// What a delete took out, so Undo can put it back where it was.
    struct Removed<Item> {
        let sessionID: UUID
        let item: Item
        let index: Int
    }

    /// Removes the exercise and its sets; returns them for Undo.
    @discardableResult
    func removeExercise(id: UUID) -> Removed<WorkoutExercise>? {
        guard let session, let index = session.exercises.firstIndex(where: { $0.id == id }) else { return nil }
        let removed = Removed(sessionID: session.id, item: session.exercises[index], index: index)
        self.session?.exercises.remove(at: index)
        persist()
        return removed
    }

    /// Undo: puts the exercise back at its place, in the same session only.
    func restoreExercise(_ removed: Removed<WorkoutExercise>) {
        guard var exercises = session?.exercises, session?.id == removed.sessionID,
              !exercises.contains(where: { $0.id == removed.item.id }) else { return }
        exercises.insert(removed.item, at: min(removed.index, exercises.count))
        session?.exercises = exercises
        persist()
    }

    /// Moves an exercise up (`-1`) or down (`+1`).
    func moveExercise(id: UUID, by offset: Int) {
        guard var exercises = session?.exercises, let from = exercises.firstIndex(where: { $0.id == id }) else { return }
        let to = min(max(0, from + offset), exercises.count - 1)
        guard to != from else { return }
        exercises.insert(exercises.remove(at: from), at: to)
        session?.exercises = exercises
        persist()
    }

    /// Swaps the exercise. Done sets stay; with none, the sets are prefilled
    /// from the new exercise's Previous (or emptied).
    func replaceExercise(id: UUID, with exercise: StrengthExercise) {
        let last = lastByExercise[exercise.id]
        update(exerciseID: id) { old in
            let done = old.sets.filter(\.isDone)
            var replaced = WorkoutExercise(id: old.id, exercise: exercise, restSeconds: old.restSeconds, note: old.note, sets: done)
            if done.isEmpty {
                replaced.sets = last.map(Self.prefilled) ?? old.sets.map { SetEntry(index: 0, isWarmup: $0.isWarmup) }
            }
            old = replaced
        }
    }

    func setRest(seconds: Int, exerciseID: UUID) {
        update(exerciseID: exerciseID) { $0.restSeconds = max(0, seconds) }
    }

    func setNote(_ note: String, exerciseID: UUID) {
        update(exerciseID: exerciseID) { $0.note = Self.cleaned(note) }
    }

    func setSessionNote(_ note: String) {
        session?.note = Self.cleaned(note)
        persist()
    }

    func setTitle(_ title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        session?.title = trimmed
        persist()
    }

    // MARK: Sets

    /// Copies the last set's weight and reps into a new, undone set.
    func addSet(exerciseID: UUID) {
        update(exerciseID: exerciseID) { exercise in
            let last = exercise.sets.last
            exercise.sets.append(SetEntry(index: exercise.sets.count, weightKg: last?.weightKg, reps: last?.reps ?? 0))
        }
    }

    /// Deletes the set; returns it for Undo.
    @discardableResult
    func deleteSet(id: UUID, exerciseID: UUID) -> Removed<SetEntry>? {
        guard let sessionID = session?.id, let exercise = exercise(id: exerciseID),
              let index = exercise.sets.firstIndex(where: { $0.id == id }) else { return nil }
        let removed = Removed(sessionID: sessionID, item: exercise.sets[index], index: index)
        update(exerciseID: exerciseID) { $0.sets.remove(at: index) }
        return removed
    }

    /// Undo: puts the set back at its place, as it was (done or not), in the
    /// same session and exercise only. It doesn't restart a rest.
    func restoreSet(_ removed: Removed<SetEntry>, exerciseID: UUID) {
        guard session?.id == removed.sessionID,
              let exercise = exercise(id: exerciseID), !exercise.sets.contains(where: { $0.id == removed.item.id }) else { return }
        update(exerciseID: exerciseID) { $0.sets.insert(removed.item, at: min(removed.index, $0.sets.count)) }
    }

    /// The weight "Add warm-up sets" builds toward (`StrengthRules`), or
    /// `nil` when the card isn't offered.
    func warmUpWorkingWeight(exerciseID: UUID, unit: WeightUnit) -> Double? {
        guard let exercise = exercise(id: exerciseID) else { return nil }
        return StrengthRules.warmUpWorkingWeight(for: exercise, last: lastByExercise[exercise.exerciseId], unit: unit)
    }

    /// Puts the two warm-up sets before the working sets.
    func addWarmUpSets(exerciseID: UUID, unit: WeightUnit) {
        guard let weight = warmUpWorkingWeight(exerciseID: exerciseID, unit: unit) else { return }
        update(exerciseID: exerciseID) { $0.sets.insert(contentsOf: StrengthRules.warmUpSets(workingWeightKg: weight, unit: unit), at: 0) }
    }

    func toggleWarmup(setID: UUID, exerciseID: UUID) {
        updateSet(setID, exerciseID: exerciseID) { $0.isWarmup.toggle() }
    }

    /// Kilograms; `nil` clears it (bodyweight). A done set that no longer
    /// qualifies (see `toggleDone`) is un-checked.
    func setWeight(_ kilograms: Double?, setID: UUID, exerciseID: UUID) {
        let isBodyweight = exercise(id: exerciseID)?.isBodyweight ?? false
        updateSet(setID, exerciseID: exerciseID) {
            $0.weightKg = kilograms.map { max(0, $0) }
            Self.uncheckIfIncomplete(&$0, isBodyweight: isBodyweight)
        }
    }

    func setReps(_ reps: Int, setID: UUID, exerciseID: UUID) {
        let isBodyweight = exercise(id: exerciseID)?.isBodyweight ?? false
        updateSet(setID, exerciseID: exerciseID) {
            $0.reps = max(0, reps)
            Self.uncheckIfIncomplete(&$0, isBodyweight: isBodyweight)
        }
    }

    /// Marks a set done (starting the rest) or not done. A set needs reps, and
    /// a weight unless the exercise is bodyweight; `nil` when it can't be done yet.
    @discardableResult
    func toggleDone(setID: UUID, exerciseID: UUID) -> SetCheck? {
        guard let exercise = exercise(id: exerciseID), let set = exercise.sets.first(where: { $0.id == setID }) else { return nil }
        if set.isDone {
            updateSet(setID, exerciseID: exerciseID) {
                $0.isDone = false
                $0.completedAt = nil
            }
            // Un-checking the set that started the rest stops it.
            if rest?.setID == setID {
                session?.rest = nil
                persist()
            }
            return .undone
        }
        guard Self.isComplete(set, isBodyweight: exercise.isBodyweight) else { return nil }
        let date = now()
        // Set before the save in `updateSet`, so the set and its rest are saved together.
        session?.rest = exercise.restSeconds > 0
            ? RestTimer(exerciseID: exerciseID, setID: setID, startedAt: date, seconds: exercise.restSeconds)
            : nil
        updateSet(setID, exerciseID: exerciseID) {
            $0.isDone = true
            $0.completedAt = date
        }
        return .done(isNewBest: isNewBest(setID: setID, exerciseID: exerciseID))
    }

    // MARK: Rest

    /// −15 s (`-RestTimer.step`) or +15 s.
    func adjustRest(by seconds: TimeInterval) {
        guard var rest = session?.rest else { return }
        rest.adjust(by: seconds, now: now())
        session?.rest = rest
        persist()
    }

    func skipRest() {
        guard session?.rest != nil else { return }
        session?.rest = nil
        persist()
    }

    /// Clears the rest once it is over. `true` only for the call that ended
    /// it, so the zero haptic plays once.
    @discardableResult
    func endRestIfOver() -> Bool {
        guard let rest = session?.rest, rest.isOver(at: now()) else { return false }
        session?.rest = nil
        persist()
        return true
    }

    /// The set to do after the rest: the next undone set of the exercise
    /// that started it, else the first undone set after it.
    var nextSet: (exercise: WorkoutExercise, set: SetEntry)? {
        guard let session else { return nil }
        return StrengthRules.nextSet(in: session, after: session.rest?.exerciseID)
    }

    // MARK: Reading

    func exercise(id: UUID) -> WorkoutExercise? {
        session?.exercises.first { $0.id == id }
    }

    /// The same set in the last session of that exercise.
    func previous(setID: UUID, exerciseID: UUID) -> SetEntry? {
        guard let exercise = exercise(id: exerciseID), let set = exercise.sets.first(where: { $0.id == setID }) else { return nil }
        return StrengthRules.previous(for: set, in: exercise, last: lastByExercise[exercise.exerciseId])
    }

    /// The best e1RM before this session.
    func historyBest(exerciseId: String) -> Double? {
        bestByExercise[exerciseId]
    }

    func isNewBest(setID: UUID, exerciseID: UUID) -> Bool {
        guard let exercise = exercise(id: exerciseID), let set = exercise.sets.first(where: { $0.id == setID }) else { return false }
        return StrengthRules.isNewBest(set, in: exercise, historyBest: bestByExercise[exercise.exerciseId], bodyWeightKg: bodyWeightKg)
    }

    // MARK: Finish

    /// Ends and saves the session (done sets only). `nil` with no done
    /// working set (warm-ups alone are nothing to save): the view asks first
    /// and calls `discard()`. Throws if the save fails; the session then
    /// stays open, as it is.
    @discardableResult
    func finish() throws -> WorkoutSummary? {
        guard let open = session, StrengthRules.doneSetCount(open) > 0 else { return nil }
        var finished = StrengthRules.trimmedForFinish(open)
        guard !finished.exercises.isEmpty else { return nil }
        let end = now()
        finished.end = end
        finished.rest = nil
        try store.save(finished)
        session = nil
        return StrengthRules.summary(of: finished, history: history, end: end,
                                     totalSetCount: StrengthRules.workingSetCount(open), bodyWeightKg: bodyWeightKg)
    }

    /// Deletes the open session. Throws if the delete fails; it then stays open.
    func discard() throws {
        guard let id = session?.id else { return }
        try store.deleteWorkoutSession(id: id)
        session = nil
    }

    /// Delete all data: drops the session from memory without saving it.
    func forget() {
        session = nil
    }

    // MARK: Helpers

    private func loadHistory() {
        history = store.finishedWorkoutSessions
        bestByExercise = [:]
        lastByExercise = [:]
        // Newest first, so the first exercise seen is the last performance.
        for finished in history {
            for exercise in finished.exercises {
                if lastByExercise[exercise.exerciseId] == nil { lastByExercise[exercise.exerciseId] = exercise }
                if let best = exercise.sets.compactMap({ StrengthRules.estimatedOneRepMax($0, bodyWeightKg: bodyWeightKg) }).max() {
                    bestByExercise[exercise.exerciseId] = max(best, bestByExercise[exercise.exerciseId] ?? 0)
                }
            }
        }
    }

    private func update(exerciseID: UUID, _ change: (inout WorkoutExercise) -> Void) {
        guard var exercises = session?.exercises, let index = exercises.firstIndex(where: { $0.id == exerciseID }) else { return }
        change(&exercises[index])
        Self.reindex(&exercises[index])
        session?.exercises = exercises
        persist()
    }

    private func updateSet(_ setID: UUID, exerciseID: UUID, _ change: (inout SetEntry) -> Void) {
        update(exerciseID: exerciseID) { exercise in
            guard let index = exercise.sets.firstIndex(where: { $0.id == setID }) else { return }
            change(&exercise.sets[index])
        }
    }

    private func persist() {
        guard let session else { return }
        do {
            try store.save(session)
        } catch {
            // Kept in memory; the next change tries again.
            logger.error("Saving the session failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// For "Repeat last" when the exercise is gone from the library: only its
    /// id, name and bodyweight flag are used, so the rest are placeholders.
    private func snapshot(of exercise: WorkoutExercise) -> StrengthExercise {
        StrengthExercise(id: exercise.exerciseId, name: exercise.exerciseName, muscleGroup: .fullBody,
                         equipment: .other, isBodyweight: exercise.isBodyweight, isCustom: true)
    }

    /// Last time's sets as new, undone sets with the same weight and reps.
    nonisolated private static func prefilled(from last: WorkoutExercise) -> [SetEntry] {
        last.sets.enumerated().map { SetEntry(index: $0.offset, weightKg: $0.element.weightKg, reps: $0.element.reps, isWarmup: $0.element.isWarmup) }
    }

    /// Reps, and a weight unless the exercise is bodyweight.
    private static func isComplete(_ set: SetEntry, isBodyweight: Bool) -> Bool {
        set.reps > 0 && (isBodyweight || (set.weightKg ?? 0) > 0)
    }

    private static func uncheckIfIncomplete(_ set: inout SetEntry, isBodyweight: Bool) {
        guard set.isDone, !isComplete(set, isBodyweight: isBodyweight) else { return }
        set.isDone = false
        set.completedAt = nil
    }

    private static func reindex(_ exercise: inout WorkoutExercise) {
        for index in exercise.sets.indices { exercise.sets[index].index = index }
    }

    private static func cleaned(_ note: String) -> String? {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : String(trimmed.prefix(noteLimit))
    }
}

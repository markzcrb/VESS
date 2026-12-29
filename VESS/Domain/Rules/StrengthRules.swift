import Foundation

/// Deterministic strength rules: the estimated one-rep max, the "Previous"
/// column, new bests and the finished-session summary. No persistence, no UI.
nonisolated enum StrengthRules {
    /// Epley (1985) is used for sets of 1–12 reps only; beyond that it overestimates.
    static let e1RMRepRange = 1...12

    /// Epley: `load × (1 + reps / 30)`; a bodyweight set's load is `bodyWeightKg`.
    /// `nil` for warm-ups, undone sets, sets without a load, and reps outside `e1RMRepRange`.
    static func estimatedOneRepMax(_ set: SetEntry, bodyWeightKg: Double?) -> Double? {
        guard set.isDone, !set.isWarmup, let weight = set.loadKg(bodyWeightKg: bodyWeightKg), weight > 0,
              e1RMRepRange.contains(set.reps) else { return nil }
        return weight * (1 + Double(set.reps) / 30)
    }

    /// "Previous": the same set in the last session of that exercise. Warm-ups
    /// match warm-ups and working sets match working sets, by position.
    static func previous(for set: SetEntry, in exercise: WorkoutExercise, last: WorkoutExercise?) -> SetEntry? {
        guard let last else { return nil }
        let sameKind = exercise.sets.filter { $0.isWarmup == set.isWarmup }
        guard let position = sameKind.firstIndex(where: { $0.id == set.id }) else { return nil }
        let lastSameKind = last.sets.filter { $0.isWarmup == set.isWarmup }
        return position < lastSameKind.count ? lastSameKind[position] : nil
    }

    /// Whether a set beats every e1RM before it: the exercise's history and
    /// the sets above it in this session (by position, as the table reads). Needs some history, so the first
    /// session of an exercise doesn't mark every set. Warm-ups never count.
    static func isNewBest(_ set: SetEntry, in exercise: WorkoutExercise, historyBest: Double?, bodyWeightKg: Double?) -> Bool {
        guard let historyBest, let value = estimatedOneRepMax(set, bodyWeightKg: bodyWeightKg),
              let position = exercise.sets.firstIndex(where: { $0.id == set.id }) else { return false }
        let earlier = exercise.sets[..<position].compactMap { estimatedOneRepMax($0, bodyWeightKg: bodyWeightKg) }.max() ?? 0
        return value > max(historyBest, earlier)
    }

    /// What a finished session keeps: done sets, and exercises with at least one.
    static func trimmedForFinish(_ session: WorkoutSession) -> WorkoutSession {
        var trimmed = session
        trimmed.exercises = session.exercises.compactMap { exercise in
            var exercise = exercise
            exercise.sets = exercise.sets.filter(\.isDone)
            for index in exercise.sets.indices { exercise.sets[index].index = index }
            return exercise.sets.isEmpty ? nil : exercise
        }
        return trimmed
    }

    /// The next undone set: in `exerciseID` from its first undone set on,
    /// then in the exercises after it, then from the top. `nil` when every
    /// set is done.
    static func nextSet(in session: WorkoutSession, after exerciseID: UUID?) -> (exercise: WorkoutExercise, set: SetEntry)? {
        let start = session.exercises.firstIndex { $0.id == exerciseID } ?? 0
        let ordered = session.exercises[start...] + session.exercises[..<start]
        for exercise in ordered {
            if let set = exercise.sets.first(where: { !$0.isDone }) { return (exercise, set) }
        }
        return nil
    }

    static func doneSetCount(_ session: WorkoutSession) -> Int {
        session.exercises.reduce(0) { $0 + $1.sets.filter(\.isDone).count }
    }

    /// The best done working set: highest e1RM, else (bodyweight) the most
    /// reps; `nil` before one is done. The summary's and W01's card's.
    static func bestSet(of exercise: WorkoutExercise, bodyWeightKg: Double?) -> SetEntry? {
        let e1RM = { (set: SetEntry) in estimatedOneRepMax(set, bodyWeightKg: bodyWeightKg) }
        return exercise.sets.filter { $0.isDone && !$0.isWarmup }
            .max { (e1RM($0) ?? 0, $0.reps) < (e1RM($1) ?? 0, $1.reps) }
    }

    /// Working sets (warm-ups left out), done or not: the summary's "of y".
    static func workingSetCount(_ session: WorkoutSession) -> Int {
        session.exercises.reduce(0) { $0 + $1.sets.filter { !$0.isWarmup }.count }
    }

    /// The finished-session summary and, later, the share card (Figma R08).
    /// `history` holds the sessions before this one. `totalSetCount` is the
    /// working sets before Finish trimmed the undone ones; without it, the
    /// session's own. `bodyWeightKg` is the profile's: bodyweight sets count it
    /// in volume and e1RM; without it they count reps only.
    static func summary(of session: WorkoutSession, history: [WorkoutSession], end: Date,
                        totalSetCount: Int? = nil, bodyWeightKg: Double?) -> WorkoutSummary {
        let e1RM = { (set: SetEntry) in estimatedOneRepMax(set, bodyWeightKg: bodyWeightKg) }
        let exercises = session.exercises.compactMap { exercise -> WorkoutSummary.ExerciseLine? in
            let done = exercise.sets.filter(\.isDone)
            guard !done.isEmpty else { return nil }
            let working = done.filter { !$0.isWarmup }
            guard !working.isEmpty else { return nil }
            let best = bestSet(of: exercise, bodyWeightKg: bodyWeightKg)
            let historyBest = history.filter(\.isFinished)
                .flatMap { $0.exercises.filter { $0.exerciseId == exercise.exerciseId }.flatMap(\.sets) }
                .compactMap(e1RM).max()
            let newBest = working.contains { isNewBest($0, in: exercise, historyBest: historyBest, bodyWeightKg: bodyWeightKg) }
            return .init(exerciseId: exercise.exerciseId, name: exercise.exerciseName, setCount: working.count,
                         bestSet: best, bestEstimatedOneRepMax: best.flatMap(e1RM), isNewBest: newBest)
        }
        let sets = exercises.reduce(0) { $0 + $1.setCount }
        let volume = session.exercises.flatMap(\.sets).reduce(0) { $0 + $1.volumeKg(bodyWeightKg: bodyWeightKg) }
        return WorkoutSummary(sessionId: session.id, title: session.title, date: session.start,
                              duration: max(0, end.timeIntervalSince(session.start)), totalVolumeKg: volume, setCount: sets,
                              totalSetCount: max(sets, totalSetCount ?? workingSetCount(session)), exercises: exercises)
    }
}

/// A finished session in numbers: the Finish sheet now, the share card later.
nonisolated struct WorkoutSummary: Hashable, Sendable {
    struct ExerciseLine: Hashable, Sendable {
        let exerciseId: String
        let name: String
        let setCount: Int
        let bestSet: SetEntry?
        let bestEstimatedOneRepMax: Double?
        let isNewBest: Bool
    }

    /// The saved session's id: the summary can delete it.
    let sessionId: UUID
    let title: String
    let date: Date
    let duration: TimeInterval
    let totalVolumeKg: Double
    /// Done working sets; warm-ups are left out, as they are from volume and bests.
    let setCount: Int
    /// Working sets in the session, done or not ("7 of 9").
    let totalSetCount: Int
    let exercises: [ExerciseLine]

    var newBests: [ExerciseLine] { exercises.filter(\.isNewBest) }

    /// Done sets but no volume: every set was bodyweight and no body weight is
    /// set. Volume then reads "—", never "0 kg".
    var isBodyweightOnlyWithoutWeight: Bool { setCount > 0 && totalVolumeKg == 0 }
}

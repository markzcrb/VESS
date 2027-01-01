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

    /// Done working sets (warm-ups left out): W01's "x of y sets", and
    /// whether there's anything to save. Only warm-ups done is like none.
    static func doneSetCount(_ session: WorkoutSession) -> Int {
        session.exercises.reduce(0) { $0 + $1.sets.filter { $0.isDone && !$0.isWarmup }.count }
    }

    // MARK: Warm-up

    /// "Add warm-up sets": about half the working weight for 8, then about
    /// 70 % for 5, before the working sets. They never count in volume,
    /// bests or set counts.
    static let warmUpSteps: [(share: Double, reps: Int)] = [(0.5, 8), (0.7, 5)]

    /// The weight warm-ups build toward: the first working set's weight, else
    /// the top set of last time's. `nil` for a bodyweight exercise, one that
    /// already has warm-ups, without any weight to go by, or at two plate
    /// steps or less in `unit` (5 kg, 10 lb), where lighter sets say nothing.
    static func warmUpWorkingWeight(for exercise: WorkoutExercise, last: WorkoutExercise?, unit: WeightUnit) -> Double? {
        guard !exercise.isBodyweight, !exercise.sets.contains(where: \.isWarmup) else { return nil }
        let weight: Double?
        if let first = exercise.sets.first(where: { !$0.isWarmup })?.weightKg, first > 0 {
            weight = first
        } else {
            weight = last?.sets.filter { !$0.isWarmup }.compactMap(\.weightKg).max()
        }
        guard let weight, unit.display(fromKilograms: weight) > 2 * plateStep(unit) + 1e-9 else { return nil }
        return weight
    }

    /// The warm-up sets for `workingWeightKg`, undone, each weight rounded to
    /// the nearest plate step in the display unit (2.5 kg or 5 lb), at least
    /// one step and never above the working weight.
    static func warmUpSets(workingWeightKg: Double, unit: WeightUnit) -> [SetEntry] {
        warmUpSteps.map { step in
            SetEntry(index: 0, weightKg: roundedToPlateStep(workingWeightKg * step.share, unit: unit, cap: workingWeightKg),
                     reps: step.reps, isWarmup: true)
        }
    }

    // MARK: Editing a finished session's times

    /// The shortest and longest a finished session may be set to.
    static let minEditedDuration: TimeInterval = 60
    static let maxEditedDuration: TimeInterval = 12 * 60 * 60

    /// Why a start and duration can't be saved, or `nil` when they can: the
    /// start not after now, between a minute and 12 hours, ending by now.
    /// Moving only the start keeps the session's own length, whatever it
    /// is, so `checksLength` is then `false` and only the two ends count.
    static func timeEditError(start: Date, duration: TimeInterval, now: Date, checksLength: Bool = true) -> WorkoutTimeError? {
        if start > now { return .startInFuture }
        if checksLength, duration < minEditedDuration { return .tooShort }
        if checksLength, duration > maxEditedDuration { return .tooLong }
        if start.addingTimeInterval(duration) > now { return .endsInFuture }
        return nil
    }

    /// The plate step in the display unit: 2.5 kg or 5 lb.
    static func plateStep(_ unit: WeightUnit) -> Double {
        unit == .kilograms ? 2.5 : 5
    }

    /// `kilograms` rounded to the nearest plate step as the unit shows it,
    /// back in kilograms; at least one step, at most `cap`.
    static func roundedToPlateStep(_ kilograms: Double, unit: WeightUnit, cap: Double) -> Double {
        let step = plateStep(unit)
        let shown = max((unit.display(fromKilograms: kilograms) / step).rounded() * step, step)
        return min(unit.kilograms(fromDisplay: shown), cap)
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

/// Why an edited start and duration can't be saved (`StrengthRules.timeEditError`).
nonisolated enum WorkoutTimeError: Error, Hashable, Sendable {
    case startInFuture, tooShort, tooLong, endsInFuture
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

    /// The same summary with an edited start and duration.
    func retimed(start: Date, duration: TimeInterval) -> WorkoutSummary {
        WorkoutSummary(sessionId: sessionId, title: title, date: start, duration: duration, totalVolumeKg: totalVolumeKg,
                       setCount: setCount, totalSetCount: totalSetCount, exercises: exercises)
    }

    /// Done sets but no volume: every set was bodyweight and no body weight is
    /// set. Volume then reads "—", never "0 kg".
    var isBodyweightOnlyWithoutWeight: Bool { setCount > 0 && totalVolumeKg == 0 }
}

import Foundation

/// What the workout share card (Figma R08) shows: only what was done.
/// The date, title, minutes, volume, sets, exercises (each with its done
/// sets and best set) and, when there is one, a new best. No energy, notes or health claims. Weights are in the
/// profile's unit.
nonisolated struct ShareCardContent: Equatable, Sendable {
    struct NewBest: Equatable, Sendable {
        let exerciseName: String
        /// In `unit`.
        let weight: Double
        let reps: Int
    }

    /// One exercise line: "3 × Bench press", its best set on the right.
    struct Exercise: Equatable, Sendable {
        let name: String
        let setCount: Int
        /// In kilograms, as logged; `nil` with no done working set.
        let bestSet: SetEntry?
    }

    /// The card lists at most this many lines, so the fixed-size image never clips.
    static let maxExerciseLines = 5

    let date: Date
    let title: String
    let minutes: Int
    /// Done working sets × load, in `unit`; `nil` when only bodyweight sets
    /// were done and no body weight is set (the card shows "—", never 0).
    let volume: Double?
    let unit: WeightUnit
    let setCount: Int
    let exerciseCount: Int
    let exercises: [Exercise]
    /// The new best with the highest estimated 1RM, and its best set.
    let newBest: NewBest?

    init(summary: WorkoutSummary, unit: WeightUnit) {
        date = summary.date
        title = summary.title
        minutes = Int((summary.duration / 60).rounded())
        volume = summary.isBodyweightOnlyWithoutWeight ? nil : unit.display(fromKilograms: summary.totalVolumeKg)
        self.unit = unit
        setCount = summary.setCount
        exerciseCount = summary.exercises.count
        exercises = summary.exercises.map { Exercise(name: $0.name, setCount: $0.setCount, bestSet: $0.bestSet) }
        newBest = summary.newBests
            .max { ($0.bestEstimatedOneRepMax ?? 0) < ($1.bestEstimatedOneRepMax ?? 0) }
            .flatMap { line in
                guard let set = line.bestSet, let kilograms = set.weightKg else { return nil }
                return NewBest(exerciseName: line.name, weight: unit.display(fromKilograms: kilograms), reps: set.reps)
            }
    }

    /// All exercises when they fit; else one line fewer, which goes to "N more exercises".
    var listedExercises: [Exercise] {
        exercises.count <= Self.maxExerciseLines ? exercises : Array(exercises.prefix(Self.maxExerciseLines - 1))
    }

    /// The exercises left off the card.
    var moreExerciseCount: Int { exercises.count - listedExercises.count }
}

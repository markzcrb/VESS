import Foundation

/// What the workout share card (Figma R08) shows: only what was done.
/// The date, title, minutes, volume, sets, exercises and, when there is
/// one, a new best. No energy, notes or health claims. Weights are in the
/// profile's unit.
nonisolated struct ShareCardContent: Equatable, Sendable {
    struct NewBest: Equatable, Sendable {
        let exerciseName: String
        /// In `unit`.
        let weight: Double
        let reps: Int
    }

    let date: Date
    let title: String
    let minutes: Int
    /// Done working sets × load, in `unit`; `nil` when only bodyweight sets
    /// were done and no body weight is set (the card shows "—", never 0).
    let volume: Double?
    let unit: WeightUnit
    let setCount: Int
    let exerciseCount: Int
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
        newBest = summary.newBests
            .max { ($0.bestEstimatedOneRepMax ?? 0) < ($1.bestEstimatedOneRepMax ?? 0) }
            .flatMap { line in
                guard let set = line.bestSet, let kilograms = set.weightKg else { return nil }
                return NewBest(exerciseName: line.name, weight: unit.display(fromKilograms: kilograms), reps: set.reps)
            }
    }
}

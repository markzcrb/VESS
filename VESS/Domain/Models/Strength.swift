import Foundation

// Strength workouts (1.1): an exercise library, sessions with their sets, and
// templates. Stored on this iPhone only. The 1.0 `Workout` entries (type
// `.strength` included) are untouched and keep showing in Activity.

/// An exercise from the bundled library or one the user added. Named
/// `StrengthExercise` because `Exercise` is the 1.0 `Workout` component.
nonisolated struct StrengthExercise: Identifiable, Codable, Hashable, Sendable {
    /// Stable across builds: a slug for library exercises ("bench-press"),
    /// `custom-<UUID>` for the user's own.
    let id: String
    var name: String
    var muscleGroup: MuscleGroup
    var equipment: Equipment
    var isBodyweight: Bool
    var isCustom: Bool

    static func custom(name: String, muscleGroup: MuscleGroup, equipment: Equipment, isBodyweight: Bool) -> StrengthExercise {
        StrengthExercise(id: "custom-\(UUID().uuidString)", name: name, muscleGroup: muscleGroup, equipment: equipment,
                         isBodyweight: isBodyweight, isCustom: true)
    }
}

nonisolated enum MuscleGroup: String, Codable, CaseIterable, Sendable {
    case chest, back, legs, shoulders, arms, core
    case fullBody = "full_body"
}

nonisolated enum Equipment: String, Codable, CaseIterable, Sendable {
    case barbell, dumbbell, machine, cable, bodyweight, kettlebell, other
}

/// A strength session. While `end` is `nil` it is the session in progress,
/// saved on every change so it survives the app being killed.
nonisolated struct WorkoutSession: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    var title: String
    var start: Date
    var end: Date?
    /// The user's own note. Stays on this iPhone; never sent to Coach.
    var note: String?
    var templateId: UUID?
    /// In the order they are done.
    var exercises: [WorkoutExercise]
    /// The rest running now (W02), saved with the session so it survives a
    /// kill. Only on the open session; `nil` once it is finished.
    var rest: RestTimer?

    init(id: UUID = UUID(), title: String, start: Date, end: Date? = nil, note: String? = nil,
         templateId: UUID? = nil, exercises: [WorkoutExercise] = []) {
        self.id = id
        self.title = title
        self.start = start
        self.end = end
        self.note = note
        self.templateId = templateId
        self.exercises = exercises
    }

    var isFinished: Bool { end != nil }
}

/// One exercise in a session; its position in `WorkoutSession.exercises` is its order.
nonisolated struct WorkoutExercise: Identifiable, Codable, Hashable, Sendable {
    static let defaultRestSeconds = 120

    let id: UUID
    var exerciseId: String
    /// A snapshot, so history reads the same after a custom exercise is renamed.
    var exerciseName: String
    var isBodyweight: Bool
    var restSeconds: Int
    /// Shown under the name in the session and in history. Never sent to Coach.
    var note: String?
    var sets: [SetEntry]

    init(id: UUID = UUID(), exercise: StrengthExercise, restSeconds: Int = Self.defaultRestSeconds, note: String? = nil, sets: [SetEntry] = []) {
        self.id = id
        exerciseId = exercise.id
        exerciseName = exercise.name
        isBodyweight = exercise.isBodyweight
        self.restSeconds = restSeconds
        self.note = note
        self.sets = sets
    }
}

/// One set. `index` is its position in the exercise, kept in step by the session engine.
nonisolated struct SetEntry: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    var index: Int
    /// Stored in kilograms; `nil` for bodyweight sets with no added weight.
    var weightKg: Double?
    var reps: Int
    var isDone: Bool
    var isWarmup: Bool
    var rpe: Double?
    var completedAt: Date?

    init(id: UUID = UUID(), index: Int, weightKg: Double? = nil, reps: Int = 0, isDone: Bool = false,
         isWarmup: Bool = false, rpe: Double? = nil, completedAt: Date? = nil) {
        self.id = id
        self.index = index
        self.weightKg = weightKg
        self.reps = reps
        self.isDone = isDone
        self.isWarmup = isWarmup
        self.rpe = rpe
        self.completedAt = completedAt
    }

    /// The load the set moved: its weight, or `bodyWeightKg` for a bodyweight
    /// set (no weight). `nil` for a bodyweight set without a body weight.
    func loadKg(bodyWeightKg: Double?) -> Double? {
        weightKg ?? bodyWeightKg
    }

    /// Load × reps for done working sets; warm-ups add nothing, nor does a
    /// bodyweight set without a body weight (only its reps count then).
    func volumeKg(bodyWeightKg: Double?) -> Double {
        guard isDone, !isWarmup, let load = loadKg(bodyWeightKg: bodyWeightKg) else { return 0 }
        return load * Double(reps)
    }
}

/// A saved session layout: "Save as template", "Start from template", and
/// (a later stage) the unit of the weekly plan, so its `id` never changes.
nonisolated struct WorkoutTemplate: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    var name: String
    /// A few characters for tight places such as the plan week ("Upper").
    var shortName: String
    var exercises: [TemplateExercise]
    var createdAt: Date

    init(id: UUID = UUID(), name: String, shortName: String? = nil, exercises: [TemplateExercise], createdAt: Date) {
        self.id = id
        self.name = name
        self.shortName = shortName ?? Self.defaultShortName(for: name)
        self.exercises = exercises
        self.createdAt = createdAt
    }

    static let shortNameLimit = 12

    /// The name if it is short, otherwise its first word, at most `shortNameLimit` characters.
    static func defaultShortName(for name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > shortNameLimit else { return trimmed }
        let first = trimmed.split(separator: " ").first.map(String.init) ?? trimmed
        return String(first.prefix(shortNameLimit))
    }
}

nonisolated struct TemplateExercise: Codable, Hashable, Sendable {
    var exerciseId: String
    var exerciseName: String
    var isBodyweight: Bool
    var targetSets: Int
    var restSeconds: Int
}

/// The weight unit for display; values are always stored in kilograms.
nonisolated enum WeightUnit: String, Codable, CaseIterable, Sendable {
    case kilograms, pounds

    static let poundsPerKilogram = 2.204_622_621_8

    func display(fromKilograms kg: Double) -> Double {
        self == .kilograms ? kg : kg * Self.poundsPerKilogram
    }

    func kilograms(fromDisplay value: Double) -> Double {
        self == .kilograms ? value : value / Self.poundsPerKilogram
    }
}

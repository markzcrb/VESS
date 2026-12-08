import Foundation
import OSLog

/// The bundled strength exercises (`exercise-library.json`, 124 entries).
/// Small, so it is read once on first use. The user's own exercises live in
/// `LocalStore` and are merged in by `LocalStore.strengthExercises`.
nonisolated enum ExerciseLibrary {
    static let bundled: [StrengthExercise] = {
        do {
            guard let url = Bundle.main.url(forResource: "exercise-library", withExtension: "json") else {
                throw CocoaError(.fileNoSuchFile)
            }
            return try decode(Data(contentsOf: url))
        } catch {
            Logger(subsystem: AppLog.subsystem, category: "Strength").fault("Reading exercise-library.json failed: \(error.localizedDescription, privacy: .public)")
            return []
        }
    }()

    private static let byID = Dictionary(bundled.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

    static func exercise(id: String) -> StrengthExercise? {
        byID[id]
    }

    static func decode(_ data: Data) throws -> [StrengthExercise] {
        try JSONDecoder().decode([Entry].self, from: data).map {
            StrengthExercise(id: $0.id, name: $0.name, muscleGroup: $0.muscleGroup, equipment: $0.equipment,
                             isBodyweight: $0.isBodyweight, isCustom: false)
        }
    }

    /// The file format; kept apart from `StrengthExercise`, whose stored form belongs to the app.
    private struct Entry: Decodable {
        let id: String
        let name: String
        let muscleGroup: MuscleGroup
        let equipment: Equipment
        let isBodyweight: Bool
    }
}

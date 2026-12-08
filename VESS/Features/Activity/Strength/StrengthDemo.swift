#if DEBUG
import Foundation
import OSLog

/// `-strengthDemo` (DEBUG only, with an in-memory store such as
/// `-uiTesting -seedSampleData`): W01 as in Figma (274:7160). Two finished
/// sessions (an older 72,5 × 8 bench, so the best e1RM reads 92 kg, and last
/// time's 70 × 8, 70 × 8, 70 × 7 and pull-ups BW × 9, BW × 8), and an open
/// "Upper body" session 32:15 in: bench sets 1–2 done at 72,5 × 8 and
/// 72,5 × 9 (set 2 a new best), set 3 not done; pull-up set 1 done BW × 10,
/// set 2 not done; 1:12 of rest left.
///
/// `-strengthRestDemo` too: W02 as in Figma (275:72) over it: the pull-up
/// set not done, 1:12 left of a 2:00 rest after bench set 2.
enum StrengthDemo {
    static var opensRest: Bool { ProcessInfo.processInfo.arguments.contains("-strengthRestDemo") }

    static func seed(store: LocalStore, engine: StrengthSessionEngine) {
        guard let bench = ExerciseLibrary.exercise(id: "bench-press"),
              let pullUp = ExerciseLibrary.exercise(id: "pull-up") else { return }
        let now = AppClock.now
        let day: TimeInterval = 86_400
        do {
            try store.save(WorkoutSession(
                title: "Upper body", start: now.addingTimeInterval(-10 * day), end: now.addingTimeInterval(-10 * day + 3_000),
                exercises: [WorkoutExercise(exercise: bench, sets: [SetEntry(index: 0, weightKg: 72.5, reps: 8, isDone: true)])]
            ))
            try store.save(WorkoutSession(
                title: "Upper body", start: now.addingTimeInterval(-3 * day), end: now.addingTimeInterval(-3 * day + 3_300),
                exercises: [
                    WorkoutExercise(exercise: bench, sets: [
                        SetEntry(index: 0, weightKg: 70, reps: 8, isDone: true),
                        SetEntry(index: 1, weightKg: 70, reps: 8, isDone: true),
                        SetEntry(index: 2, weightKg: 70, reps: 7, isDone: true),
                    ]),
                    WorkoutExercise(exercise: pullUp, sets: [
                        SetEntry(index: 0, reps: 9, isDone: true),
                        SetEntry(index: 1, reps: 8, isDone: true),
                    ]),
                ]
            ))
            let pullUpSet = SetEntry(index: 0, reps: 10)
            let pullUpExercise = WorkoutExercise(exercise: pullUp, restSeconds: 72, sets: [pullUpSet, SetEntry(index: 1)])
            let benchSet = SetEntry(index: 1, weightKg: 72.5, reps: 9, isDone: true, completedAt: now.addingTimeInterval(-48))
            let benchExercise = WorkoutExercise(exercise: bench, sets: [
                SetEntry(index: 0, weightKg: 72.5, reps: 8, isDone: true, completedAt: now.addingTimeInterval(-400)),
                benchSet,
                SetEntry(index: 2, weightKg: 72.5, reps: 8),
            ])
            var open = WorkoutSession(title: "Upper body", start: now.addingTimeInterval(-(32 * 60 + 15)),
                                      exercises: [benchExercise, pullUpExercise])
            if opensRest {
                open.rest = RestTimer(exerciseID: benchExercise.id, setID: benchSet.id, startedAt: now.addingTimeInterval(-48), seconds: 120)
            }
            try store.save(open)
            engine.resume()
            guard !opensRest else { return }
            // Checked through the engine, so the rest pill runs (72 s).
            engine.toggleDone(setID: pullUpSet.id, exerciseID: pullUpExercise.id)
        } catch {
            Logger(subsystem: AppLog.subsystem, category: "Strength").error("Strength demo failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}
#endif

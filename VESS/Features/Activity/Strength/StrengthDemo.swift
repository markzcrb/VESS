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

    /// `-strengthStatsDemo`: six months of finished sessions for W03 and W04
    /// (bench press e1RM rising from about 80 to 94 kg). `-strengthScreen w03`
    /// or `w04` opens that screen over the app, for captures.
    static var screen: String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-strengthScreen"), index + 1 < arguments.count else { return nil }
        return arguments[index + 1]
    }

    /// `-strengthStatsScroll <id>`: W04 scrolls to that card or section.
    static var statsScroll: String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-strengthStatsScroll"), index + 1 < arguments.count else { return nil }
        return arguments[index + 1]
    }

    static func seedHistory(store: LocalStore) {
        // `-strengthUnit lb`: the profile shows pounds.
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-strengthUnit"), index + 1 < arguments.count, arguments[index + 1] == "lb",
           var profile = store.profile {
            profile.strengthWeightUnit = .pounds
            try? store.saveProfile(profile)
        }
        let ids = ["bench-press", "barbell-row", "overhead-press", "barbell-curl", "back-squat", "deadlift", "romanian-deadlift", "pull-up"]
        let library = ids.compactMap { ExerciseLibrary.exercise(id: $0) }
        func exercise(_ id: String) -> StrengthExercise? { library.first { $0.id == id } }
        let now = AppClock.now
        let day: TimeInterval = 86_400
        func sets(_ weight: Double?, _ reps: [Int]) -> [SetEntry] {
            reps.enumerated().map { SetEntry(index: $0.offset, weightKg: weight, reps: $0.element, isDone: true) }
        }
        func round(_ value: Double) -> Double { (value / 2.5).rounded() * 2.5 }
        do {
            for i in 0..<50 {
                let progress = Double(i) / 49
                let start = now.addingTimeInterval(-(0.25 * day) - Double(49 - i) * 3.5 * day)
                let isUpper = i % 2 == 0
                var exercises: [WorkoutExercise] = []
                func add(_ id: String, _ weight: Double?, _ reps: [Int]) {
                    if let found = exercise(id) { exercises.append(WorkoutExercise(exercise: found, sets: sets(weight, reps))) }
                }
                if isUpper {
                    add("bench-press", round(62.5 + progress * 10), i % 4 == 0 ? [8, 9, 8] : [9, 8, 7])
                    add("barbell-row", round(55 + progress * 10), [10, 9, 8])
                    add("overhead-press", round(37.5 + progress * 7.5), [8, 8, 7])
                    add("pull-up", nil, [8, 8, 7])
                    add("barbell-curl", round(25 + progress * 5), [10, 10, 9])
                } else {
                    add("back-squat", round(80 + progress * 20), [8, 8, 7])
                    add("deadlift", round(100 + progress * 20), [6, 6, 5])
                    add("romanian-deadlift", round(70 + progress * 15), [10, 10, 9])
                }
                try store.save(WorkoutSession(title: isUpper ? "Upper body" : "Lower body", start: start,
                                              end: start.addingTimeInterval((52 + 12 * progress) * 60), exercises: exercises))
            }
        } catch {
            Logger(subsystem: AppLog.subsystem, category: "Strength").error("Strength history demo failed: \(error.localizedDescription, privacy: .public)")
        }
    }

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

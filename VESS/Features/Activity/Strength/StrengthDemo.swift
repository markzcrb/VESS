#if DEBUG
import Foundation
import OSLog
import SwiftUI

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
    /// `-strengthWarmUpDemo` with `-strengthDemo`: an overhead press first,
    /// its sets not started, so W01 shows the muscle map and the warm-up card.
    static var showsWarmUp: Bool { ProcessInfo.processInfo.arguments.contains("-strengthWarmUpDemo") }

    /// `-strengthSessionScroll <0…1>`: W01 (and the summary) open scrolled to that anchor.
    static var sessionScrollAnchor: UnitPoint? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-strengthSessionScroll"), index + 1 < arguments.count,
              let y = Double(arguments[index + 1]) else { return nil }
        return UnitPoint(x: 0.5, y: y)
    }
    /// `-strengthRestEnding` with `-strengthRestDemo`: 0:07 left, W02 in
    /// its last 10 s (pulse and ticks), for captures.
    static var restIsEnding: Bool { ProcessInfo.processInfo.arguments.contains("-strengthRestEnding") }

    /// `-strengthFoldDemo`: W01's first exercise card shows folded (its
    /// summary only), for captures.
    static var foldsFirstCard: Bool { ProcessInfo.processInfo.arguments.contains("-strengthFoldDemo") }

    /// `-strengthShareDemo`: R08's Share workout sheet over the app, with
    /// its demo session (`ShareCardContent.demo`).
    static var opensShare: Bool { ProcessInfo.processInfo.arguments.contains("-strengthShareDemo") }

    /// `-strengthSummaryDemo`: the workout summary over the app, for
    /// captures: "Upper body", 52 min, bench press a new best.
    static var opensSummary: Bool { ProcessInfo.processInfo.arguments.contains("-strengthSummaryDemo") }

    /// `-strengthTimeEditDemo` with `-strengthSummaryDemo`: the summary opens
    /// its Start sheet at 10 minutes ago, so the sheet shows its message.
    static var editsTime: Bool { ProcessInfo.processInfo.arguments.contains("-strengthTimeEditDemo") }

    /// `-strengthInfoDemo` with `-strengthSummaryDemo`: the summary opens
    /// How we count.
    static var opensInfo: Bool { ProcessInfo.processInfo.arguments.contains("-strengthInfoDemo") }

    static func summary(now: Date) -> WorkoutSummary {
        WorkoutSummary(sessionId: UUID(), title: "Upper body", date: now.addingTimeInterval(-52 * 60), duration: 52 * 60,
                       totalVolumeKg: 2_016, setCount: 7, totalSetCount: 9,
                       exercises: [
                        .init(exerciseId: "bench-press", name: "Bench press", setCount: 3,
                              bestSet: SetEntry(index: 1, weightKg: 72.5, reps: 9, isDone: true),
                              bestEstimatedOneRepMax: 94.25, isNewBest: true),
                        .init(exerciseId: "pull-up", name: "Pull-up", setCount: 2,
                              bestSet: SetEntry(index: 0, reps: 10, isDone: true),
                              bestEstimatedOneRepMax: nil, isNewBest: false),
                        .init(exerciseId: "overhead-press", name: "Overhead press", setCount: 2,
                              bestSet: SetEntry(index: 0, weightKg: 42.5, reps: 8, isDone: true),
                              bestEstimatedOneRepMax: nil, isNewBest: false),
                       ])
    }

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

    /// `-strengthPlanDemo`: R07's training week. Templates Upper body (6
    /// exercises), Lower body (5) and Full body (7), each with sessions in
    /// earlier weeks for their "~N min"; Upper body done on this week's
    /// Monday (when that is before today); the plan: Monday Upper body,
    /// today Lower body, Friday Full body, Sunday Easy walk 40 min.
    static func seedPlan(store: LocalStore) {
        let calendar = Calendar.current
        let now = AppClock.now
        let today = calendar.startOfDay(for: now)
        func exercises(_ ids: [String]) -> [StrengthExercise] { ids.compactMap { ExerciseLibrary.exercise(id: $0) } }
        func template(_ name: String, _ ids: [String], sets: Int) -> WorkoutTemplate {
            WorkoutTemplate(name: name, exercises: exercises(ids).map {
                TemplateExercise(exerciseId: $0.id, exerciseName: $0.name, isBodyweight: $0.isBodyweight, targetSets: sets,
                                 restSeconds: WorkoutExercise.defaultRestSeconds)
            }, createdAt: now.addingTimeInterval(-60 * 86_400))
        }
        let upper = template("Upper body", ["bench-press", "barbell-row", "pull-up", "overhead-press", "lat-pulldown", "barbell-curl"], sets: 3)
        let lower = template("Lower body", ["back-squat", "romanian-deadlift", "walking-lunge", "leg-press", "leg-extension"], sets: 3)
        let full = template("Full body", ["deadlift", "bench-press", "back-squat", "pull-up", "overhead-press", "barbell-row", "walking-lunge"], sets: 3)
        func session(_ template: WorkoutTemplate, start: Date, minutes: Double) -> WorkoutSession {
            WorkoutSession(title: template.name, start: start, end: start.addingTimeInterval(minutes * 60), templateId: template.id,
                           exercises: exercises(template.exercises.map(\.exerciseId)).map { exercise in
                               WorkoutExercise(exercise: exercise, sets: (0..<3).map {
                                   SetEntry(index: $0, weightKg: exercise.isBodyweight ? nil : 60, reps: 8, isDone: true)
                               })
                           })
        }
        func weekday(_ number: Int) -> Date? {
            TrainingWeek.days(weekStart: calendar.startOfWeek(for: now), calendar: calendar)
                .first { calendar.component(.weekday, from: $0) == number }
        }
        do {
            for template in [upper, lower, full] { try store.save(template) }
            // Earlier weeks: Lower body 54 and 56 min (~55), Full body 60 min, Upper body 50 min.
            for (template, minutes, daysAgo) in [(lower, 54.0, 9), (lower, 56.0, 16), (full, 60.0, 12), (upper, 50.0, 14)] {
                let start = today.addingTimeInterval(-Double(daysAgo) * 86_400 + 7 * 3_600)
                try store.save(session(template, start: start, minutes: minutes))
            }
            if let monday = weekday(2), monday < today {
                try store.save(session(upper, start: monday.addingTimeInterval(7.5 * 3_600), minutes: 52))
            }
            var plan = TrainingPlan()
            plan.set(.template(upper.id), on: 2)
            plan.set(.template(full.id), on: 6)
            plan.set(.activity(name: "Easy walk", minutes: 40), on: 1)
            plan.set(.template(lower.id), on: calendar.component(.weekday, from: today))
            try store.save(plan)
        } catch {
            Logger(subsystem: AppLog.subsystem, category: "Strength").error("Strength plan demo failed: \(error.localizedDescription, privacy: .public)")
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
            if showsWarmUp, let press = ExerciseLibrary.exercise(id: "overhead-press") {
                open.exercises.insert(WorkoutExercise(exercise: press, sets: (0..<3).map { SetEntry(index: $0, weightKg: 42.5, reps: 8) }), at: 0)
            }
            if opensRest {
                open.rest = RestTimer(exerciseID: benchExercise.id, setID: benchSet.id,
                                      startedAt: now.addingTimeInterval(restIsEnding ? -113 : -48), seconds: 120)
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

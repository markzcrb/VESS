import Foundation
import SwiftData
import Testing
@testable import VESS

@MainActor
@Suite("Strength model")
struct StrengthModelTests {
    private let bench = StrengthExercise(id: "bench-press", name: "Bench press", muscleGroup: .chest, equipment: .barbell, isBodyweight: false, isCustom: false)

    @Test("The bundled library has about 120 exercises with unique ids, every muscle group and no custom ones")
    func library() {
        let library = ExerciseLibrary.bundled
        #expect((110...140).contains(library.count))
        #expect(Set(library.map(\.id)).count == library.count)
        #expect(Set(library.map(\.muscleGroup)) == Set(MuscleGroup.allCases))
        #expect(library.allSatisfy { !$0.isCustom && !$0.name.isEmpty })
        #expect(ExerciseLibrary.exercise(id: "pull-up")?.isBodyweight == true)
    }

    @Test("A session with notes, warm-ups and a bodyweight set survives a JSON round trip")
    func roundTrip() throws {
        let start = try TestClock.date(2026, 12, 7, 18, 4)
        var exercise = WorkoutExercise(exercise: bench, note: "Pause at the bottom")
        exercise.sets = [
            SetEntry(index: 0, weightKg: 40, reps: 10, isDone: true, isWarmup: true, completedAt: start),
            SetEntry(index: 1, weightKg: 72.5, reps: 8, isDone: true, rpe: 8, completedAt: start),
            SetEntry(index: 2, weightKg: nil, reps: 0),
        ]
        let session = WorkoutSession(title: "Upper body", start: start, note: "Felt strong", templateId: UUID(), exercises: [exercise])
        let decoded = try JSONDecoder().decode(WorkoutSession.self, from: JSONEncoder().encode(session))
        #expect(decoded == session)
        #expect(decoded.exercises[0].restSeconds == WorkoutExercise.defaultRestSeconds)
    }

    @Test("Volume counts done working sets only")
    func volume() {
        #expect(SetEntry(index: 0, weightKg: 72.5, reps: 8, isDone: true).volumeKg(bodyWeightKg: nil) == 580)
        #expect(SetEntry(index: 0, weightKg: 72.5, reps: 8, isDone: false).volumeKg(bodyWeightKg: nil) == 0)
        #expect(SetEntry(index: 0, weightKg: 40, reps: 10, isDone: true, isWarmup: true).volumeKg(bodyWeightKg: nil) == 0)
        #expect(SetEntry(index: 0, weightKg: nil, reps: 10, isDone: true).volumeKg(bodyWeightKg: nil) == 0)
    }

    @Test("The best set is the done working set with the highest e1RM, warm-ups and open sets left out")
    func bestSet() {
        var exercise = WorkoutExercise(exercise: bench)
        exercise.sets = [
            SetEntry(index: 0, weightKg: 100, reps: 10, isDone: true, isWarmup: true),
            SetEntry(index: 1, weightKg: 72.5, reps: 8, isDone: true),
            SetEntry(index: 2, weightKg: 72.5, reps: 9, isDone: true),
            SetEntry(index: 3, weightKg: 90, reps: 8),
        ]
        #expect(StrengthRules.bestSet(of: exercise, bodyWeightKg: nil)?.index == 2)
        exercise.sets = exercise.sets.map { var set = $0; set.isDone = false; return set }
        #expect(StrengthRules.bestSet(of: exercise, bodyWeightKg: nil) == nil)
    }

    @Test("Pounds are a display unit; kilograms are stored")
    func units() {
        #expect(WeightUnit.pounds.display(fromKilograms: 100).isApproximately(220.462, tolerance: 0.001))
        #expect(WeightUnit.pounds.kilograms(fromDisplay: 220.4622621848).isApproximately(100))
        #expect(WeightUnit.kilograms.display(fromKilograms: 72.5) == 72.5)
    }

    @Test("A template keeps its id and gets a short display name")
    func templateNames() throws {
        let template = WorkoutTemplate(name: "Upper body strength", exercises: [], createdAt: .now)
        #expect(template.shortName == "Upper")
        #expect(WorkoutTemplate(name: "Legs", exercises: [], createdAt: .now).shortName == "Legs")
        #expect(WorkoutTemplate(name: "Hypertrophy-focused upper", exercises: [], createdAt: .now).shortName.count == WorkoutTemplate.shortNameLimit)
        let decoded = try JSONDecoder().decode(WorkoutTemplate.self, from: JSONEncoder().encode(template))
        #expect(decoded.id == template.id)
    }

    @Test("The store keeps the active session apart from finished ones")
    func activeAndFinished() throws {
        let store = try LocalStore.inMemory()
        let start = try TestClock.date(2026, 12, 7, 18)
        let finished = WorkoutSession(title: "Legs", start: start, end: start.addingTimeInterval(3_600))
        let active = WorkoutSession(title: "Upper body", start: start.addingTimeInterval(86_400))
        try store.save(finished)
        try store.save(active)
        #expect(store.finishedWorkoutSessions.map(\.id) == [finished.id])
        #expect(store.activeWorkoutSession?.id == active.id)

        var ended = active
        ended.end = active.start.addingTimeInterval(1_800)
        try store.save(ended)
        #expect(store.activeWorkoutSession == nil)
        #expect(store.finishedWorkoutSessions.map(\.id) == [ended.id, finished.id])
    }

    @Test("A profile from 1.0 decodes with kilograms as the strength unit")
    func profileUnit() throws {
        var profile = MockData(now: .now, calendar: TestClock.utc).profile
        profile.strengthWeightUnit = nil
        let decoded = try JSONDecoder().decode(UserProfile.self, from: JSONEncoder().encode(profile))
        #expect(decoded.strengthWeightUnit == nil)
    }

    @Test("A store from 1.0 opens with its Strength workouts unchanged, and takes sessions")
    func migratesFrom10() throws {
        let url = URL.temporaryDirectory.appending(path: "store-1.0-\(UUID().uuidString).store")
        defer { try? FileManager.default.removeItem(at: url) }
        let schema10 = Schema([
            StoredProfile.self, StoredFoodLogEntry.self, StoredHydrationLog.self, StoredFood.self,
            StoredInventoryItem.self, StoredPlannedMeal.self, StoredGroceryItem.self, StoredWorkout.self, StoredSupplement.self,
            StoredCycleDay.self, StoredHabit.self, StoredHabitCheck.self,
            StoredSupplementLog.self, StoredCoachMessage.self, StoredRecipe.self,
            StoredSoberTracker.self, StoredSoberEvent.self,
        ])
        let done = try TestClock.date(2026, 11, 20, 19)
        let old = Workout(id: UUID(), name: "Strength", type: .strength, durationMinutes: 45, exercises: [],
                          scheduledDate: nil, completedAt: done, notes: nil, templateID: nil, effort: .moderate, source: .entered)
        do {
            let context = ModelContext(try ModelContainer(for: schema10, configurations: ModelConfiguration(url: url)))
            context.insert(StoredWorkout(id: old.id, completedAt: done, payload: try JSONEncoder().encode(old)))
            try context.save()
        }
        let store = try LocalStore.onDisk(at: url)
        #expect(store.workouts == [old])
        try store.save(WorkoutSession(title: "Upper body", start: done, end: done.addingTimeInterval(1_800)))
        #expect(store.finishedWorkoutSessions.count == 1)
        #expect(store.workouts == [old])
    }

    @Test("Delete all data removes sessions, templates and custom exercises; export includes them")
    func deleteAndExport() throws {
        let store = try LocalStore.inMemory()
        let start = try TestClock.date(2026, 12, 7, 18)
        let custom = StrengthExercise.custom(name: "Zercher squat", muscleGroup: .legs, equipment: .barbell, isBodyweight: false)
        try store.save(customExercise: custom)
        try store.save(WorkoutSession(title: "Upper body", start: start, end: start.addingTimeInterval(3_600), note: "Private note"))
        try store.save(WorkoutSession(title: "In progress", start: start.addingTimeInterval(7_200)))
        try store.save(WorkoutTemplate(name: "Upper body", exercises: [], createdAt: start))
        #expect(store.strengthExercise(id: custom.id) == custom)

        let export = try #require(String(data: store.exportData(now: start), encoding: .utf8))
        #expect(export.contains("strengthSessions") && export.contains("Private note") && export.contains("Zercher squat"))

        try store.deleteAllData()
        #expect(store.finishedWorkoutSessions.isEmpty)
        #expect(store.activeWorkoutSession == nil)
        #expect(store.workoutTemplates.isEmpty)
        #expect(store.customExercises.isEmpty)
        #expect(store.strengthExercises.count == ExerciseLibrary.bundled.count)
    }
}

import Foundation
import SwiftUI
import Testing
@testable import VESS

/// Undo after a swipe delete: it runs once, never after the toast is gone,
/// and puts the record back with the same ID in the same place.
@MainActor
@Suite("Swipe delete and Undo")
struct SwipeUndoTests {
    private let calendar = TestClock.utc

    private func seeded() throws -> (LocalStore, MockData, Date) {
        let store = try LocalStore.inMemory()
        let now = try TestClock.date(2026, 3, 10, 18)
        let data = MockData(now: now, calendar: calendar)
        try store.seed(data)
        return (store, data, now)
    }

    // MARK: The toast

    @Test("Tapping Undo twice restores the entry once, with its ID, meal and time")
    func doubleUndo() throws {
        let (store, _, now) = try seeded()
        let before = store.foodEntries(on: now, calendar: calendar)
        let entry = try #require(before.dropFirst().first)
        let undo = FoodLogUndo()

        try store.deleteFoodEntry(id: entry.id)
        undo.showDeleted(entry)
        try undo.undo(in: store)
        try undo.undo(in: store)

        let after = store.foodEntries(on: now, calendar: calendar)
        #expect(after.map(\.id) == before.map(\.id), "Same entries, same order")
        #expect(after.first { $0.id == entry.id } == entry, "Same meal, time and data")
        #expect(undo.item == nil)
    }

    @Test("After the toast times out, Undo does nothing")
    func expiry() async throws {
        let (store, data, _) = try seeded()
        let log = try #require(data.hydrationLog.first)
        let undo = FoodLogUndo(duration: .milliseconds(50))

        try store.deleteHydrationLog(id: log.id)
        undo.showDeleted(Text("Deleted")) { try $0.restore(log) }
        // The main actor is shared with the other suites: wait for the
        // timeout to land rather than a fixed time.
        for _ in 0..<100 where undo.item != nil { try await Task.sleep(for: .milliseconds(50)) }

        #expect(undo.item == nil)
        try undo.undo(in: store)
        #expect(!store.hydrationLogs(from: .distantPast, to: .distantFuture).contains { $0.id == log.id })
    }

    @Test("Every toast lasts four seconds")
    func duration() {
        #expect(VESSMotion.undoDuration == .seconds(4))
    }

    @Test("With VoiceOver on the toast stays long enough to reach Undo; off, four seconds")
    func voiceOverDuration() async throws {
        let (store, data, _) = try seeded()
        let log = try #require(data.hydrationLog.first)
        let spoken = FoodLogUndo(duration: .milliseconds(50), voiceOverDuration: .seconds(60), isVoiceOverRunning: { true })
        try store.deleteHydrationLog(id: log.id)
        spoken.showDeleted(Text("Deleted")) { try $0.restore(log) }
        try await Task.sleep(for: .milliseconds(300))
        #expect(spoken.item != nil, "Still offered with VoiceOver")
        try spoken.undo(in: store)
        #expect(store.hydrationLogs(from: .distantPast, to: .distantFuture).contains { $0.id == log.id })
        #expect(VESSMotion.undoDurationVoiceOver > VESSMotion.undoDuration)
    }

    @Test("An Undo that fails comes back, so it can be tried again; then it runs once")
    func failedUndoRetries() async throws {
        struct SaveFailed: Error {}
        let store = try LocalStore.inMemory()
        let undo = FoodLogUndo(duration: .milliseconds(1))
        var attempts = 0
        undo.showDeleted(Text("Deleted")) { _ in
            attempts += 1
            if attempts == 1 { throw SaveFailed() }
        }
        #expect(throws: SaveFailed.self) { try undo.undo(in: store) }
        // Longer than the toast's own timeout: the re-offered one doesn't expire.
        try await Task.sleep(for: .milliseconds(200))
        #expect(undo.item != nil, "Offered again after the failure, without a timeout")
        try undo.undo(in: store)
        try undo.undo(in: store)
        #expect(attempts == 2)
        #expect(undo.item == nil)
    }

    @Test("Deletes don't count as logs (no success haptic); logs do")
    func haptics() {
        let undo = FoodLogUndo()
        undo.showDeleted(Text("Deleted")) { _ in }
        #expect(undo.loggedCount == 0)
        undo.show(Text("Added")) { _ in }
        #expect(undo.loggedCount == 1)
    }

    @Test("A withdrawn Undo (the editor closed) never runs")
    func withdraw() throws {
        let store = try LocalStore.inMemory()
        let undo = FoodLogUndo()
        var draft = ["Salmon fillet", "Lemon"]
        let removed = draft.remove(at: 0)
        let id = undo.showDeleted(Text("Removed")) { _ in draft.insert(removed, at: 0) }

        undo.withdraw(id)
        try undo.undo(in: store)
        #expect(draft == ["Lemon"])
    }

    @Test("Withdrawing an older toast leaves a newer one")
    func withdrawOnlyOwn() {
        let undo = FoodLogUndo()
        let old = undo.showDeleted(Text("Removed")) { _ in }
        let new = undo.showDeleted(Text("Deleted")) { _ in }
        undo.withdraw(old)
        #expect(undo.item?.id == new)
    }

    // MARK: Restores

    @Test("A restore never duplicates, even called twice")
    func idempotent() throws {
        let (store, data, now) = try seeded()
        let entry = try #require(data.foodLog.first)
        let log = try #require(data.hydrationLog.first)
        try store.restore(entry)
        try store.restore(log)
        try store.deleteHydrationLog(id: log.id)
        try store.restore(log)
        try store.restore(log)
        #expect(store.foodEntries(on: now, calendar: calendar).count { $0.id == entry.id } == 1)
        #expect(store.hydrationLogs(from: .distantPast, to: .distantFuture).count { $0.id == log.id } == 1)
    }

    @Test("Drinks logged at the same minute keep their order after Undo")
    func drinkTies() throws {
        let store = try LocalStore.inMemory()
        let now = try TestClock.date(2026, 3, 10, 8)
        let logs = ["Water", "Sencha", "Sparkling water"].map {
            DrinkPreset.water.drink(name: $0).log(userID: UUID(), volumeMilliliters: 250, at: now)
        }
        for log in logs { try store.add(log) }
        let before = store.hydrationLogs(on: now, calendar: calendar).map(\.id)
        let first = try #require(store.hydrationLogs(on: now, calendar: calendar).first)

        try store.deleteHydrationLog(id: first.id)
        try store.restore(first)
        try store.restore(first)

        #expect(store.hydrationLogs(on: now, calendar: calendar).map(\.id) == before)
    }

    @Test("A pantry item comes back with its data, in the same place")
    func pantry() throws {
        let (store, _, _) = try seeded()
        let before = store.inventory
        let item = try #require(before.dropFirst().first)
        try store.deleteInventoryItem(id: item.id)
        try store.restore(item)
        try store.restore(item)
        #expect(store.inventory == before)
    }

    @Test("An entered workout comes back the same")
    func workout() throws {
        let (store, data, _) = try seeded()
        let before = store.workouts
        let workout = try #require(data.workouts.first { !$0.isRecorded })
        try store.deleteWorkout(id: workout.id)
        try store.restore(workout)
        #expect(store.workouts == before)
    }

    @Test("A saved drink goes back at its index")
    func savedDrink() throws {
        let (store, _, _) = try seeded()
        var profile = try #require(store.profile)
        let drinks = ["Oat flat white", "Sencha", "Kombucha"].map {
            SavedDrink(id: UUID(), name: $0, basedOn: .water, volumeMilliliters: 250,
                       hydrationContributionPercent: 100, caffeineMilligrams: 0)
        }
        profile.savedDrinks = drinks
        try store.saveProfile(profile)

        profile.savedDrinks = [drinks[0], drinks[2]]
        try store.saveProfile(profile)
        try store.restore(drinks[1], at: 1)
        try store.restore(drinks[1], at: 1)
        #expect(store.profile?.savedDrinks == drinks)
    }

    @Test("A habit comes back with every tick and its place in the list")
    func habit() throws {
        let (store, _, now) = try seeded()
        try MockData.seedHabits(into: store, now: now, calendar: calendar)
        let before = store.habits
        let habit = try #require(before.dropFirst().first)
        try store.setHabit(habit.id, done: true, on: now, calendar: calendar)
        try store.setHabit(habit.id, done: true, on: now.addingTimeInterval(-86_400), calendar: calendar)
        let checks = store.habitChecks(for: habit.id)
        #expect(checks.count >= 2)

        try store.deleteHabit(id: habit.id)
        #expect(store.habitChecks(for: habit.id).isEmpty)
        try store.restore(habit, checks: checks)
        try store.restore(habit, checks: checks)

        #expect(store.habits == before)
        #expect(Set(store.habitChecks(for: habit.id)) == Set(checks))
    }

    @Test("A supplement comes back with every time it was taken")
    func supplement() throws {
        let (store, data, _) = try seeded()
        let supplement = try #require(data.supplements.first { s in data.supplementLog.contains { $0.supplementID == s.id } })
        let before = store.supplements
        let logs = store.supplementLogs(for: supplement.id)
        #expect(!logs.isEmpty)

        try store.deleteSupplement(id: supplement.id)
        try store.restore(supplement, logs: logs)
        try store.restore(supplement, logs: logs)

        #expect(store.supplements == before)
        #expect(Set(store.supplementLogs(for: supplement.id)) == Set(logs))
    }

    @Test("A recipe comes back exactly: data, photo bytes and dates")
    func recipe() throws {
        let (store, _, now) = try seeded()
        try MockData.seedRecipes(into: store, now: now, calendar: calendar)
        let recipe = try #require(store.userRecipes.first)
        let photo = Data((0..<2048).map { UInt8($0 % 251) })
        try store.save(recipe, photo: photo)
        let before = store.userRecipes
        let snapshot = try #require(store.recipeSnapshot(id: recipe.id))

        try store.deleteRecipe(id: recipe.id)
        #expect(store.recipePhoto(id: recipe.id) == nil)
        try store.restore(snapshot)
        try store.restore(snapshot)

        #expect(store.userRecipes == before)
        #expect(store.recipePhoto(id: recipe.id) == photo)
        #expect(store.recipeSnapshot(id: recipe.id)?.updatedAt == snapshot.updatedAt)
    }
}

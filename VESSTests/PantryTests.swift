import Foundation
import Testing
@testable import VESS

@Suite("Pantry")
struct PantryTests {
    private func item(_ name: String, expiresIn days: Int?, _ location: StorageLocation, now: Date, status: InventoryStatus = .available) -> InventoryItem {
        InventoryItem(
            id: UUID(), name: name, quantity: 1, unit: .piece, purchaseDate: nil,
            expirationDate: days.flatMap { TestClock.utc.date(byAdding: .day, value: $0, to: now) },
            category: .other, location: location, notes: nil, status: status, reminderSnoozedUntil: nil
        )
    }

    @Test("Use soon holds items within three days, soonest first; the rest group by location")
    func overview() throws {
        let now = try TestClock.date(2026, 10, 6, 18, 40)
        let items = [
            item("Rice", expiresIn: nil, .pantry, now: now),
            item("Bok choy", expiresIn: 2, .fridge, now: now),
            item("Hummus", expiresIn: 4, .fridge, now: now),
            item("Spinach", expiresIn: 1, .fridge, now: now),
            item("Old milk", expiresIn: -1, .fridge, now: now),
            item("Peas", expiresIn: nil, .freezer, now: now),
            item("Eaten", expiresIn: 1, .fridge, now: now, status: .consumed),
        ]
        let overview = PantryOverview(items: items, now: now, calendar: TestClock.utc)

        #expect(overview.useSoon.map(\.name) == ["Old milk", "Spinach", "Bok choy"])
        #expect(overview.groups.map(\.location) == [.fridge, .freezer, .pantry])
        #expect(overview.groups.first?.items.map(\.name) == ["Hummus"])
        #expect(overview.totalCount == 6, "Used-up items are not at home")
    }

    @Test("Expiry presets set the start of a day and are recognised again")
    func presets() throws {
        let now = try TestClock.date(2026, 10, 6, 18, 40)
        let calendar = TestClock.utc
        let week = try #require(ExpiryPreset.inAWeek.date(from: now, calendar: calendar))
        #expect(week == (try TestClock.date(2026, 10, 13, 0, 0)))
        #expect(ExpiryPreset.matching(week, now: now, calendar: calendar) == .inAWeek)
        #expect(ExpiryPreset.matching(nil, now: now, calendar: calendar) == .noDate)
        #expect(ExpiryPreset.matching(try TestClock.date(2026, 10, 11), now: now, calendar: calendar) == nil)
    }

    @MainActor
    @Test("Pantry items persist; used up or thrown away items leave the pantry")
    func persistence() throws {
        let store = try LocalStore.inMemory()
        let now = try TestClock.date(2026, 10, 6, 18, 40)
        var spinach = item("Spinach", expiresIn: 1, .fridge, now: now)
        let rice = item("Rice", expiresIn: nil, .pantry, now: now)
        try store.save(spinach)
        try store.save(rice)
        #expect(store.inventory.map(\.name) == ["Spinach", "Rice"])

        spinach.quantity = 2
        try store.save(spinach)
        #expect(store.inventoryItem(id: spinach.id)?.quantity == 2)

        spinach.status = .discarded
        try store.save(spinach)
        #expect(store.inventory.map(\.name) == ["Rice"])
        #expect(store.inventoryItem(id: spinach.id)?.status == .discarded, "Kept for food-waste insights")

        try store.deleteInventoryItem(id: rice.id)
        #expect(store.inventory.isEmpty)
    }

    @MainActor
    @Test("Remove all empties the pantry, keeps used-up items, and Undo restores every field")
    func removeAllAndRestore() throws {
        let store = try LocalStore.inMemory()
        let now = try TestClock.date(2026, 10, 6, 18, 40)
        var salmon = item("Salmon", expiresIn: 2, .fridge, now: now)
        salmon.quantity = 350
        salmon.unit = .gram
        salmon.purchaseDate = now
        salmon.notes = "Wild"
        salmon.reminderSnoozedUntil = now
        salmon.genericFoodID = "15076"
        let rice = item("Rice", expiresIn: nil, .pantry, now: now)
        let eaten = item("Eaten", expiresIn: 1, .fridge, now: now, status: .consumed)
        for each in [salmon, rice, eaten] { try store.save(each) }

        let removed = try store.deleteAllInventory()
        #expect(store.inventory.isEmpty)
        #expect(Set(removed) == [salmon, rice])
        #expect(store.inventoryItem(id: eaten.id) == eaten, "Kept for food-waste insights")

        try store.restore(removed)
        #expect(Set(store.inventory) == [salmon, rice])
        #expect(store.inventoryItem(id: salmon.id) == salmon)
    }

    @MainActor
    @Test("A picked date (no preset) survives save and reload, and puts the item in Use soon when it's near")
    func customDate() throws {
        let url = URL.temporaryDirectory.appending(path: "pantry-\(UUID().uuidString).store")
        defer { try? FileManager.default.removeItem(at: url) }
        let calendar = TestClock.utc
        let now = try TestClock.date(2026, 10, 6, 18, 40)
        // 2 days ahead: no preset ("In 3 days" is the nearest), inside Use soon.
        let picked = try TestClock.date(2026, 10, 8)
        #expect(ExpiryPreset.matching(picked, now: now, calendar: calendar) == nil)
        var milk = item("Oat milk", expiresIn: nil, .fridge, now: now)
        milk.expirationDate = picked
        do {
            let store = try LocalStore.onDisk(at: url)
            try store.save(milk)
        }

        let reopened = try LocalStore.onDisk(at: url)
        let saved = try #require(reopened.inventoryItem(id: milk.id))
        #expect(saved.expirationDate == picked)
        let overview = PantryOverview(items: reopened.inventory, now: now, calendar: calendar)
        #expect(overview.useSoon.map(\.name) == ["Oat milk"])

        // 12 days ahead: kept, but not Use soon.
        milk.expirationDate = try TestClock.date(2026, 10, 18)
        try reopened.save(milk)
        #expect(PantryOverview(items: reopened.inventory, now: now, calendar: calendar).useSoon.isEmpty)
    }
}

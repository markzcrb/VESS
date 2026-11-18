import Foundation
import SwiftUI
import Testing
import UIKit
@testable import VESS

/// A full swipe hides the row first and runs its delete after the collapse
/// (`VESSSwipePendingActions`): the delete runs exactly once, whichever of
/// the collapse, the deadline or the app leaving the foreground comes first,
/// and Undo still restores exactly.
@MainActor
@Suite("Swipe delete after the collapse")
struct SwipePendingActionsTests {
    private let calendar = TestClock.utc

    /// A notification centre of its own, so other suites' notifications
    /// can't flush these.
    private func pending(deadline: Duration = .seconds(60)) -> (VESSSwipePendingActions, NotificationCenter) {
        let center = NotificationCenter()
        return (VESSSwipePendingActions(notificationCenter: center, deadline: deadline), center)
    }

    private func seeded() throws -> (LocalStore, Date) {
        let store = try LocalStore.inMemory()
        let now = try TestClock.date(2026, 3, 10, 18)
        try store.seed(MockData(now: now, calendar: calendar))
        return (store, now)
    }

    @Test("The collapse's end runs the action once; later calls do nothing")
    func runsOnce() {
        let (actions, center) = pending()
        var runs = 0
        let id = actions.add { runs += 1 }
        #expect(runs == 0, "Nothing runs while the row moves")
        actions.run(id)
        actions.run(id)
        actions.flush()
        center.post(name: UIApplication.willResignActiveNotification, object: nil)
        #expect(runs == 1)
        #expect(actions.count == 0)
    }

    @Test("If the collapse never ends (the row went away), the deadline runs it once")
    func deadline() async throws {
        let (actions, _) = pending(deadline: .milliseconds(50))
        var runs = 0
        let id = actions.add { runs += 1 }
        // The main actor is shared with other suites: wait for it to land.
        for _ in 0..<100 where runs == 0 { try await Task.sleep(for: .milliseconds(20)) }
        actions.run(id)
        #expect(runs == 1)
    }

    @Test("Leaving the foreground mid-animation runs every pending delete at once, oldest first, each once")
    func backgroundFlush() throws {
        let (store, now) = try seeded()
        let (actions, center) = pending()
        let entries = store.foodEntries(on: now, calendar: calendar)
        let first = try #require(entries.first)
        let second = try #require(entries.dropFirst().first)
        var order: [UUID] = []
        let a = actions.add { try? store.deleteFoodEntry(id: first.id); order.append(first.id) }
        // A second row deleted during the first one's animation.
        let b = actions.add { try? store.deleteFoodEntry(id: second.id); order.append(second.id) }

        center.post(name: UIApplication.willResignActiveNotification, object: nil)
        // The collapses end later, in the background or on return.
        actions.run(a)
        actions.run(b)

        #expect(order == [first.id, second.id])
        let left = store.foodEntries(on: now, calendar: calendar).map(\.id)
        #expect(!left.contains(first.id) && !left.contains(second.id))
        #expect(left.count == entries.count - 2, "Nothing else deleted")
    }

    @Test("Killed before the delete ran: nothing was written, so the row is still there")
    func killedBeforeDelete() throws {
        let (store, now) = try seeded()
        let entry = try #require(store.foodEntries(on: now, calendar: calendar).first)
        var actions: VESSSwipePendingActions? = VESSSwipePendingActions(notificationCenter: NotificationCenter())
        _ = actions?.add { try? store.deleteFoodEntry(id: entry.id) }
        // The process ends: the pending action goes with it, unrun.
        actions = nil
        #expect(store.foodEntries(on: now, calendar: calendar).contains { $0.id == entry.id })
    }

    @Test("Undo isn't offered until the delete ran, then restores the entry exactly, once")
    func undoAfterDeferredDelete() throws {
        let (store, now) = try seeded()
        let (actions, _) = pending()
        let undo = FoodLogUndo()
        let before = store.foodEntries(on: now, calendar: calendar)
        let entry = try #require(before.dropFirst().first)
        let id = actions.add {
            try? store.deleteFoodEntry(id: entry.id)
            undo.showDeleted(entry)
        }

        // While the row slides and collapses: no toast, so no Undo to tap,
        // and the entry is still stored.
        #expect(undo.item == nil)
        #expect(store.foodEntries(on: now, calendar: calendar).map(\.id) == before.map(\.id))

        actions.run(id)
        #expect(undo.item != nil)
        try undo.undo(in: store)
        try undo.undo(in: store)
        actions.run(id)

        let after = store.foodEntries(on: now, calendar: calendar)
        #expect(after.map(\.id) == before.map(\.id), "Same entries, same order")
        #expect(after.first { $0.id == entry.id } == entry, "Same meal, time and data")
    }

    @Test("Undo of an earlier delete while a second row's delete is pending restores only the first")
    func undoWhileAnotherPending() throws {
        let (store, now) = try seeded()
        let (actions, _) = pending()
        let undo = FoodLogUndo()
        let before = store.foodEntries(on: now, calendar: calendar)
        let first = try #require(before.first)
        let second = try #require(before.dropFirst().first)

        let a = actions.add { try? store.deleteFoodEntry(id: first.id); undo.showDeleted(first) }
        actions.run(a)
        let b = actions.add { try? store.deleteFoodEntry(id: second.id); undo.showDeleted(second) }
        // The first toast's Undo, tapped while the second row collapses.
        try undo.undo(in: store)
        actions.run(b)

        let ids = store.foodEntries(on: now, calendar: calendar).map(\.id)
        #expect(ids.contains(first.id))
        #expect(!ids.contains(second.id))
        #expect(ids.count == before.count - 1)
        #expect(undo.item != nil, "The second delete offers its own Undo")
    }
}

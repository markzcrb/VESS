import SwiftUI

/// The last thing logged (foods from the Add sheet, a drink, a workout) or
/// deleted (a swiped row), so the screen behind can offer Undo for four
/// seconds (`VESSMotion.undoDuration`) after the sheet or push closes
/// (MOTION.md: logging).
///
/// Undo runs at most once: the toast is cleared before its closure runs, so
/// a second tap, or a tap after it timed out or was replaced, does nothing.
@Observable
final class FoodLogUndo {
    struct Item: Identifiable {
        let id = UUID()
        let message: Text
        let undo: (LocalStore) throws -> Void
    }

    private(set) var item: Item?
    /// Counts every log, so the light haptic fires each time. Deletes don't
    /// count: they play their own warning.
    private(set) var loggedCount = 0
    private var dismissal: Task<Void, Never>?
    private let duration: Duration
    private let voiceOverDuration: Duration
    private let isVoiceOverRunning: () -> Bool

    /// With VoiceOver on, the toast stays `voiceOverDuration`, so there is
    /// time to hear it and reach Undo.
    init(duration: Duration = VESSMotion.undoDuration,
         voiceOverDuration: Duration = VESSMotion.undoDurationVoiceOver,
         isVoiceOverRunning: @escaping () -> Bool = { UIAccessibility.isVoiceOverRunning }) {
        self.duration = duration
        self.voiceOverDuration = voiceOverDuration
        self.isVoiceOverRunning = isVoiceOverRunning
    }

    /// "Added 2 items to Dinner", undone by deleting the entries.
    func show(_ entries: [FoodLogEntry], meal: MealType) {
        show(Text("Added ^[\(entries.count) item](inflect: true) to \(Text(meal.title))")) { store in
            for entry in entries {
                try store.deleteFoodEntry(id: entry.id)
            }
        }
    }

    /// "Deleted Oat porridge", undone by putting the entry back as it was:
    /// same ID, meal, time and data.
    func showDeleted(_ entry: FoodLogEntry) {
        showDeleted(Text("Deleted \(entry.foodName)")) { store in
            try store.restore(entry)
        }
    }

    /// Offers Undo after something was logged.
    @discardableResult
    func show(_ message: Text, undo: @escaping (LocalStore) throws -> Void) -> Item.ID {
        loggedCount += 1
        return present(message, undo: undo)
    }

    /// Offers Undo after something was deleted; no success haptic.
    @discardableResult
    func showDeleted(_ message: Text, undo: @escaping (LocalStore) throws -> Void) -> Item.ID {
        present(message, undo: undo)
    }

    /// Takes the toast down early if it's still `id`'s: for an Undo whose
    /// target goes away (a draft in an editor that closed or saved).
    func withdraw(_ id: Item.ID) {
        #if DEBUG
        SwipeTrace.event("toast.withdraw")
        #endif
        if item?.id == id { clear() }
    }

    /// Drops the toast without running its Undo: Delete all data, so an
    /// Undo can't write erased data back.
    func discard() {
        clear()
    }

    /// Reverses the last log or delete, once. If it fails (nothing was
    /// changed), the toast comes back without a timeout, so Undo can be
    /// tried again after the error alert, however long that takes.
    func undo(in store: LocalStore) throws {
        guard let item else { return }
        clear()
        do {
            try item.undo(store)
        } catch {
            present(item.message, undo: item.undo, expires: false)
            throw error
        }
    }

    @discardableResult
    private func present(_ message: Text, undo: @escaping (LocalStore) throws -> Void, expires: Bool = true) -> Item.ID {
        dismissal?.cancel()
        let item = Item(message: message, undo: undo)
        self.item = item
        let voiceOver = isVoiceOverRunning()
        let duration = voiceOver ? voiceOverDuration : duration
        // Once per toast, from here rather than the views: a toast can be
        // drawn on a sheet and on the screen behind it at the same time.
        if voiceOver {
            AccessibilityNotification.Announcement(String(localized: "Undo available")).post()
        }
        guard expires else {
            dismissal = nil
            return item.id
        }
        dismissal = Task { [weak self] in
            try? await Task.sleep(for: duration)
            guard !Task.isCancelled else { return }
            self?.withdraw(item.id)
        }
        return item.id
    }

    private func clear() {
        dismissal?.cancel()
        item = nil
    }
}

extension View {
    /// Shows "Added 2 items to Dinner · Undo" (or "Deleted …") above the
    /// bottom edge after something is logged or deleted.
    func vessFoodUndoToast() -> some View {
        modifier(FoodUndoToastModifier())
    }
}

private struct FoodUndoToastModifier: ViewModifier {
    @Environment(LocalStore.self) private var store
    @Environment(FoodLogUndo.self) private var undo
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showError = false

    func body(content: Content) -> some View {
        #if DEBUG
        let _ = SwipeTrace.event("toast.modifier.body")
        #endif
        content
            // Over the page, not a safe-area inset: an inset re-laid out
            // the whole tab (and moved a page scrolled to its end) in the
            // frame the toast came in, right after a swipe-delete.
            .overlay(alignment: .bottom) {
                ZStack {
                    if let item = undo.item {
                        VESSUndoToast(message: item.message) {
                            do { try restore() } catch { showError = true }
                        }
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .animation(reduceMotion ? VESSMotion.reducedCrossfade : VESSMotion.toast, value: undo.item?.id)
            }
            // A failed Undo is offered again; Try again retries it.
            .vessErrorAlert(isPresented: $showError, retry: undo.item == nil ? nil : {
                do { try restore() } catch { showError = true }
            })
            #if DEBUG
            // The swipe clip (`-swipeDemo`): Undo, two seconds in
            // (`-swipeDemoNoUndo`: the toast times out instead).
            .task(id: undo.item?.id) {
                guard SwipeDemo.isOn, undo.item != nil,
                      !ProcessInfo.processInfo.arguments.contains("-swipeDemoNoUndo") else { return }
                await SwipeDemo.wait(2)
                guard !Task.isCancelled else { return }
                try? restore()
            }
            #endif
    }

    /// Undo, animated as the delete in reverse: a restored swipe row opens
    /// its height on the collapse's curve, then its content fades in
    /// (`VESSSwipeActions`), and the totals count back up with it. Reduce
    /// Motion: a short cross-fade.
    private func restore() throws {
        VESSSwipeRestore.begin()
        try withAnimation(reduceMotion ? VESSMotion.swipeReduced : VESSMotion.swipeRestore) {
            try undo.undo(in: store)
        }
    }
}

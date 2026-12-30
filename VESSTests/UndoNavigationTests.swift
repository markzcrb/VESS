import SwiftUI
import Testing
@testable import VESS

/// The Undo toast goes when the screen changes, but not when the sheet or
/// page that logged closes right after logging.
@MainActor
@Suite("Undo toast and navigation")
struct UndoNavigationTests {
    @Test("Navigation after the grace takes the toast down without running Undo")
    func navigationDismisses() {
        let undo = FoodLogUndo(navigationGrace: .zero)
        var undone = false
        undo.show(Text("Added to Dinner")) { _ in undone = true }

        undo.dismissForNavigation()

        #expect(undo.item == nil)
        #expect(!undone)
    }

    @Test("The sheet or page that logged closing keeps the toast")
    func graceKeepsToast() {
        let undo = FoodLogUndo(navigationGrace: .seconds(60))
        undo.show(Text("Added to Dinner")) { _ in }

        undo.dismissForNavigation()

        #expect(undo.item != nil)
    }

    @Test("The grace is one second")
    func grace() {
        #expect(VESSMotion.undoNavigationGrace == .seconds(1))
    }
}

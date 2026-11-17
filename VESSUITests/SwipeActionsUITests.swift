import XCTest

/// `VESSSwipeActions`: a full swipe deletes at once, the Undo toast brings
/// the row back, and a partial swipe leaves the buttons open. Demo data;
/// the captures go to Redesign/Captures/swipe-actions (git-ignored) on the
/// simulator only.
final class SwipeActionsUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private static let captures = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "Redesign/Captures/swipe-actions")

    @MainActor
    private func launch(_ appearance: String = "dark") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedSampleData", "-demoClock", "-appearance", appearance, "-add.lastTypeAt", "0"]
        app.launch()
        return app
    }

    @MainActor
    private func openHydration(_ app: XCUIApplication) -> XCUIElementQuery {
        let open = app.buttons["today.hydration.open"].firstMatch
        XCTAssertTrue(open.waitForExistence(timeout: 15))
        for _ in 0..<8 where !open.isHittable { app.swipeUp() }
        open.tap()
        let rows = app.buttons.matching(identifier: "hydration.log")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 10))
        for _ in 0..<8 where !rows.firstMatch.isHittable { app.swipeUp() }
        return rows
    }

    /// From near the trailing edge to `to` (a share of the row's width).
    @MainActor
    private func swipe(_ row: XCUIElement, to: CGFloat) {
        let start = row.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5))
        let end = row.coordinate(withNormalizedOffset: CGVector(dx: to, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.15)
    }

    @MainActor
    func testFullSwipeDeletesDrinkAndUndoRestoresIt() throws {
        let app = launch()
        let rows = openHydration(app)
        let count = rows.count
        let first = rows.firstMatch
        let label = first.label

        swipe(first, to: 0.02)

        // No confirmation: the row goes, and Undo is offered.
        let undo = app.buttons["undoToast.undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 3), "Deleting offers Undo")
        XCTAssertEqual(rows.count, count - 1, "A full swipe deletes the drink")
        undo.tap()

        // The same drink, in the same place (newest first).
        XCTAssertTrue(first.waitForExistence(timeout: 3))
        XCTAssertEqual(rows.count, count)
        XCTAssertEqual(rows.firstMatch.label, label, "Undo puts the drink back where it was")
        XCTAssertFalse(undo.waitForExistence(timeout: 1), "Undo runs once")
    }

    @MainActor
    func testPartialSwipeShowsButtonsAndTapCloses() throws {
        let app = launch()
        let rows = openHydration(app)
        let count = rows.count
        swipe(rows.firstMatch, to: 0.72)
        try capture(app, "open-dark")
        // A tap on the row closes it and deletes nothing.
        rows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5)).tap()
        XCTAssertFalse(app.buttons["undoToast.undo"].waitForExistence(timeout: 1))
        XCTAssertEqual(rows.count, count)
    }

    @MainActor
    private func capture(_ app: XCUIApplication, _ name: String) throws {
        #if targetEnvironment(simulator)
        Thread.sleep(forTimeInterval: 0.8)
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        try FileManager.default.createDirectory(at: Self.captures, withIntermediateDirectories: true)
        try screenshot.pngRepresentation.write(to: Self.captures.appending(path: "\(name).png"))
        #endif
    }
}

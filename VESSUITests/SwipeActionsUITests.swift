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

    /// Today's drinks (Add › Drink › Today) with one drink left: a full
    /// swipe deletes it, the empty state and the Undo toast keep the
    /// sheet's full width, and Undo brings the drink back. Captures go to
    /// Redesign/Captures/swipe-actions/last-item (simulator only).
    @MainActor
    func testDeletingLastDrinkKeepsFullWidthAndUndoRestoresIt() throws {
        for look in ["dark", "light"] {
            let app = XCUIApplication()
            app.launchArguments = ["-uiTesting", "-seedSampleData", "-demoClock", "-appearance", look,
                                   "-add.lastType", "drink", "-add.lastTypeAt", Self.demoMoment]
            app.launch()
            let add = app.tabBars.buttons["Add"]
            XCTAssertTrue(add.waitForExistence(timeout: 15))
            add.tap()
            let today = app.buttons["addDrink.today"]
            XCTAssertTrue(today.waitForExistence(timeout: 15))
            for _ in 0..<8 where !today.isHittable { app.swipeUp() }
            today.tap()

            let rows = app.buttons.matching(identifier: "drinks.log")
            XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 10))
            // The demo day has four drinks: down to one first (each delete
            // makes the one before it permanent).
            while rows.count > 1 {
                let count = rows.count
                swipe(rows.firstMatch, to: 0.02)
                XCTAssertTrue(waitFor(rows, count: count - 1), "A full swipe deletes the drink")
            }
            // The screen behind the sheet shows the same toast: the
            // sheet's is the last.
            let toasts = app.buttons.matching(identifier: "undoToast.undo")
            XCTAssertTrue(toasts.firstMatch.waitForNonExistence(timeout: 8), "The earlier toasts have gone")
            let label = rows.firstMatch.label
            try capture(app, "last-item/one-\(look)", settle: 0.3)

            swipe(rows.firstMatch, to: 0.02)
            // The toast lasts four seconds: read the frames first, capture
            // once, then Undo while it's there (slow simulators included).
            XCTAssertTrue(toasts.firstMatch.waitForExistence(timeout: 3), "Deleting offers Undo")
            let undo = toasts.element(boundBy: toasts.count - 1)
            let undoFrame = undo.frame
            let window = app.windows.firstMatch.frame
            let page = app.scrollViews["drinks.day"]
            let empty = app.staticTexts["No drinks yet"]
            let pageWidth = page.frame.width, emptyMinX = empty.frame.minX
            XCTAssertTrue(undo.isHittable)
            try capture(app, "last-item/toast-\(look)", settle: 0)
            // The page as wide as the sheet (not a column centred in it),
            // the empty state at its leading margin.
            XCTAssertEqual(pageWidth, window.width, accuracy: 2, "The page keeps the sheet's width")
            XCTAssertLessThan(emptyMinX, window.minX + window.width / 4, "The empty state sits at the leading margin, not centred")
            // The toast across the sheet, Undo on one line at its end.
            XCTAssertGreaterThan(undoFrame.maxX, window.maxX - 60, "The toast is as wide as the sheet")
            XCTAssertLessThanOrEqual(undoFrame.height, 50, "Undo is one line")
            XCTAssertGreaterThanOrEqual(undoFrame.width, 44)

            undo.tap()
            XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 3), "Undo brings the drink back")
            XCTAssertEqual(rows.count, 1)
            XCTAssertEqual(rows.firstMatch.label, label)
            XCTAssertTrue(empty.waitForNonExistence(timeout: 2), "The empty state goes")
            try capture(app, "last-item/undone-\(look)", settle: 0.8)
            XCTAssertEqual(page.frame.width, window.width, accuracy: 2)
            app.terminate()
        }
    }

    /// Hydration with every drink of the day deleted: the page keeps its
    /// width, and Undo brings the last one back. Captures only.
    @MainActor
    func testDeletingLastDrinkOnHydration() throws {
        let app = launch()
        let rows = openHydration(app)
        let toasts = app.buttons.matching(identifier: "undoToast.undo")
        while rows.count > 0 {
            let count = rows.count
            swipe(rows.firstMatch, to: 0.02)
            XCTAssertTrue(waitFor(rows, count: count - 1), "A full swipe deletes the drink")
        }
        XCTAssertTrue(toasts.firstMatch.waitForExistence(timeout: 3))
        let window = app.windows.firstMatch.frame
        XCTAssertGreaterThan(toasts.firstMatch.frame.maxX, window.maxX - 60, "The toast is as wide as the screen")
        try capture(app, "last-item/hydration-toast-dark", settle: 0)
        toasts.firstMatch.tap()
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 3), "Undo brings the drink back")
        try capture(app, "last-item/hydration-undone-dark")
    }

    /// The demo clock's moment (`AppClock.demoMoment`): Add opens on Drink.
    private static var demoMoment: String {
        let date = Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: 6, hour: 18, minute: 40)) ?? .now
        return String(date.timeIntervalSince1970)
    }

    @MainActor
    private func waitFor(_ query: XCUIElementQuery, count: Int, timeout: TimeInterval = 3) -> Bool {
        let end = Date().addingTimeInterval(timeout)
        while Date() < end {
            if query.count == count { return true }
            Thread.sleep(forTimeInterval: 0.1)
        }
        return query.count == count
    }

    @MainActor
    private func capture(_ app: XCUIApplication, _ name: String, settle: TimeInterval = 0.8) throws {
        #if targetEnvironment(simulator)
        Thread.sleep(forTimeInterval: settle)
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        let file = Self.captures.appending(path: "\(name).png")
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try screenshot.pngRepresentation.write(to: file)
        #endif
    }
}

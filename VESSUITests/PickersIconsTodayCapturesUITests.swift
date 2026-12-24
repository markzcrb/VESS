import XCTest

/// Captures for the pickers / icons / Today rows round, into
/// Redesign/Captures/pickers-icons-today/<screen>-<look>.png: Today
/// scrolled to its metric rows, and the drink time picker opened.
/// Light, Dark and Dark at AX5. Move them into before/ or after/ by hand.
final class PickersIconsTodayCapturesUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private static let folder = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "Redesign/Captures/pickers-icons-today")

    private static let looks: [(name: String, appearance: String, size: String)] = [
        ("dark", "dark", "UICTContentSizeCategoryL"),
        ("light", "light", "UICTContentSizeCategoryL"),
        ("ax5", "dark", "UICTContentSizeCategoryAccessibilityXXXL"),
    ]

    @MainActor
    private func launch(_ look: (name: String, appearance: String, size: String), _ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedSampleData", "-demoClock", "-appearance", look.appearance,
                               "-add.lastTypeAt", "0", "-UIPreferredContentSizeCategoryName", look.size] + extra
        app.launch()
        return app
    }

    private func shot(_ name: String, _ look: String) throws {
        try FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
        Thread.sleep(forTimeInterval: 1.5)
        try XCUIScreen.main.screenshot().pngRepresentation
            .write(to: Self.folder.appending(path: "\(name)-\(look).png"))
    }

    /// Today, scrolled until the Fibre row sits in the upper part of the screen.
    @MainActor
    func testTodayRows() throws {
        for look in Self.looks {
            let app = launch(look)
            let fibre = app.buttons["today.breakdown.fibre"].firstMatch
            XCTAssertTrue(fibre.waitForExistence(timeout: 25))
            for _ in 0..<8 where fibre.frame.minY > app.frame.height * 0.35 { app.swipeUp(velocity: .slow) }
            try shot("today-rows", look.name)
            app.terminate()
        }
    }

    /// Today's Habits and Cycle rows, which show only with habits
    /// (`-habitsDemo`) and cycle tracking on (`-cycleOn`).
    @MainActor
    func testTodayHabitsCycle() throws {
        for look in Self.looks {
            let app = launch(look, ["-habitsDemo", "-cycleOn"])
            let cycle = app.buttons["today.cycle"].firstMatch
            XCTAssertTrue(app.buttons["today.breakdown.fibre"].firstMatch.waitForExistence(timeout: 25))
            for _ in 0..<12 where !cycle.exists || cycle.frame.maxY > app.frame.height * 0.75 { app.swipeUp(velocity: .slow) }
            XCTAssertTrue(app.buttons["today.habits"].firstMatch.exists)
            try shot("today-habits-cycle", look.name)
            app.terminate()
        }
    }

    /// Add › Drink, the time row tapped: the inline wheel before, the sheet after.
    @MainActor
    func testDrinkTime() throws {
        for look in Self.looks {
            let app = launch(look, ["-captureAddDrink"])
            let row = app.buttons["addDrink.time"].firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 25))
            for _ in 0..<6 where !row.isHittable { app.swipeUp(velocity: .slow) }
            row.tap()
            try shot("drink-time", look.name)
            app.terminate()
        }
    }
}

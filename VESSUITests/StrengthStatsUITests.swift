import XCTest

/// W03 (exercise detail) and W04 (strength statistics): the three ways in, and
/// pounds. Sample data plus the DEBUG demo history (`-strengthStatsDemo`: 50
/// finished sessions), in memory. The screens are found by their identifiers
/// (`strength.detail.chart`, `strength.stats.headline`).
final class StrengthStatsUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedSampleData", "-strengthStatsDemo", "-demoClock", "-appearance", "dark",
                               "-add.lastTypeAt", "0"] + extra
        app.launch()
        return app
    }

    /// Today › Steps ring › Activity.
    @MainActor
    private func openActivity(_ app: XCUIApplication) {
        let steps = app.buttons["today.ring.steps"]
        XCTAssertTrue(steps.waitForExistence(timeout: 15), "Missing \(steps)")
        for _ in 0..<3 where !steps.isHittable {
            app.buttons["today.ring.energy"].firstMatch.swipeLeft()
        }
        steps.tap()
    }

    @MainActor
    private func scrollTo(_ element: XCUIElement, in app: XCUIApplication) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "Missing \(element)")
        for _ in 0..<8 where !element.isHittable { app.swipeUp() }
    }

    /// W01 over the tabs, with the picker open and "Bench press" searched.
    @MainActor
    private func openPicker(_ app: XCUIApplication) {
        openActivity(app)
        let start = app.buttons["activity.startStrength"]
        scrollTo(start, in: app)
        start.tap()
        let addExercise = app.buttons["strength.addExercise"]
        XCTAssertTrue(addExercise.waitForExistence(timeout: 5), "W01 opens")
        addExercise.tap()
        let search = app.textFields["strength.picker.search"]
        XCTAssertTrue(search.waitForExistence(timeout: 5), "The picker opens")
        search.tap()
        search.typeText("Bench press")
    }

    /// The W03 chart is one element; its identifier sits on a static text.
    @MainActor
    private func waitForW03(_ app: XCUIApplication, timeout: TimeInterval = 15) -> Bool {
        app.staticTexts["strength.detail.chart"].waitForExistence(timeout: timeout)
            || app.otherElements["strength.detail.chart"].waitForExistence(timeout: 2)
    }

    @MainActor
    func testActivityRowOpensStatistics() throws {
        let app = launch()
        openActivity(app)
        let row = app.buttons["activity.strengthStats"]
        scrollTo(row, in: app)
        row.tap()
        XCTAssertTrue(app.staticTexts["strength.stats.headline"].waitForExistence(timeout: 10), "W04 opens from the Activity row")
        XCTAssertTrue(app.navigationBars.staticTexts["Strength"].exists || app.staticTexts["Strength"].exists, "and is titled Strength")
        XCTAssertTrue(app.otherElements["strength.stats.card.volume"].exists, "with its stat cards")
    }

    @MainActor
    func testSessionMenuHistoryOpensExerciseDetail() throws {
        let app = launch()
        openPicker(app)
        let bench = app.buttons["strength.picker.bench-press"]
        XCTAssertTrue(bench.waitForExistence(timeout: 5), "Bench press is listed")
        bench.tap()
        let menu = app.buttons["strength.menu.0"]
        XCTAssertTrue(menu.waitForExistence(timeout: 5), "The exercise's menu")
        menu.tap()
        // "History" also matches SwiftUI's copy of the item inside the session, so look in
        // the open menu (a collection view) first; the identifier is the fallback.
        let inMenu = app.collectionViews.buttons["History"]
        let history = inMenu.waitForExistence(timeout: 5)
            ? inMenu
            : app.descendants(matching: .any).matching(identifier: "strength.menu.history").firstMatch
        XCTAssertTrue(history.waitForExistence(timeout: 5), "History is in the menu")
        history.tap()
        XCTAssertTrue(waitForW03(app), "W03 opens from the session menu")
        XCTAssertTrue(app.staticTexts["Bench press"].exists, "titled with the exercise")
    }

    @MainActor
    func testPickerChartButtonOpensExerciseDetailWithoutPicking() throws {
        let app = launch()
        openPicker(app)
        let chart = app.buttons["strength.picker.history.bench-press"]
        XCTAssertTrue(chart.waitForExistence(timeout: 5), "The row has a chart button")
        chart.tap()
        XCTAssertTrue(waitForW03(app), "W03 opens from the picker")
        XCTAssertTrue(app.staticTexts["Bench press"].exists, "titled with the exercise")
        // Back to the picker: nothing was picked.
        app.swipeDown(velocity: .fast)
        XCTAssertTrue(app.buttons["strength.picker.bench-press"].waitForExistence(timeout: 5), "The picker is still open")
        XCTAssertFalse(app.buttons["strength.menu.0"].exists, "and the exercise was not added")
    }

    /// No element's label or value may say kg with the profile in pounds.
    @MainActor
    private func assertNoKilograms(_ app: XCUIApplication, _ screen: String, file: StaticString = #filePath, line: UInt = #line) {
        let kg = NSPredicate(format: "label CONTAINS[c] 'kg' OR value CONTAINS[c] 'kg'")
        for pass in 0..<4 {
            let found = app.descendants(matching: .any).matching(kg).allElementsBoundByIndex.map(\.label)
            XCTAssertTrue(found.isEmpty, "\(screen) still says kg (after \(pass) scrolls): \(found)", file: file, line: line)
            app.swipeUp()
        }
    }

    @MainActor
    func testPoundsShowNoKilogramsOnExerciseDetailAndStatistics() throws {
        let w03 = launch(["-strengthUnit", "lb", "-strengthScreen", "w03"])
        XCTAssertTrue(waitForW03(w03, timeout: 20), "W03 opens")
        assertNoKilograms(w03, "W03")
        w03.terminate()

        let w04 = launch(["-strengthUnit", "lb", "-strengthScreen", "w04"])
        XCTAssertTrue(w04.staticTexts["strength.stats.headline"].waitForExistence(timeout: 20), "W04 opens")
        assertNoKilograms(w04, "W04")
    }
}

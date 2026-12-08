import XCTest

/// W01, the strength session: start from Activity, add Bench press from the
/// picker, fill and check two sets, Finish, Done on the summary. The sheet
/// closes and Activity offers a new workout again. Sample data, in memory.
final class StrengthSessionUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedSampleData", "-demoClock", "-appearance", "dark", "-add.lastTypeAt", "0"]
        app.launch()
        return app
    }

    /// Today › Steps ring › Activity, scrolled to the workout buttons.
    @MainActor
    private func openActivity(_ app: XCUIApplication) -> XCUIElement {
        let steps = app.buttons["today.ring.steps"]
        XCTAssertTrue(steps.waitForExistence(timeout: 15), "Missing \(steps)")
        for _ in 0..<3 where !steps.isHittable {
            app.buttons["today.ring.energy"].firstMatch.swipeLeft()
        }
        steps.tap()
        let start = app.buttons["activity.startStrength"]
        XCTAssertTrue(start.waitForExistence(timeout: 10), "Missing \(start)")
        for _ in 0..<8 where !start.isHittable { app.swipeUp() }
        return start
    }

    @MainActor
    private func replace(_ field: XCUIElement, with text: String, in app: XCUIApplication) {
        XCTAssertTrue(field.waitForExistence(timeout: 5), "Missing \(field)")
        field.tap()
        if let current = field.value as? String, !current.isEmpty {
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count))
        }
        field.typeText(text)
    }

    @MainActor
    private func dismissKeyboard(_ app: XCUIApplication) {
        let done = app.buttons["keyboard.done"]
        if done.waitForExistence(timeout: 2), done.isHittable { done.tap() }
    }

    @MainActor
    func testStartAddCheckAndFinish() throws {
        let app = launch()
        let start = openActivity(app)
        XCTAssertEqual(start.label, "Start strength workout")
        start.tap()

        // W01 opens empty: add Bench press from the picker.
        let addExercise = app.buttons["strength.addExercise"]
        XCTAssertTrue(addExercise.waitForExistence(timeout: 5), "W01 opens")
        addExercise.tap()
        let search = app.textFields["strength.picker.search"]
        XCTAssertTrue(search.waitForExistence(timeout: 5), "The picker opens")
        search.tap()
        search.typeText("Bench press")
        let bench = app.buttons["strength.picker.bench-press"]
        XCTAssertTrue(bench.waitForExistence(timeout: 5), "Bench press is listed")
        bench.tap()

        // Set 1: 60 kg × 8, checked.
        let kg = app.textFields["strength.set.0.0.kg"]
        replace(kg, with: "60", in: app)
        replace(app.textFields["strength.set.0.0.reps"], with: "8", in: app)
        dismissKeyboard(app)
        let check1 = app.buttons["strength.set.0.0.check"]
        XCTAssertTrue(check1.waitForExistence(timeout: 5))
        check1.tap()
        XCTAssertTrue(check1.isSelected, "Set 1 is done")

        // The check starts the rest: the pill opens W02; Skip ends it.
        let rest = app.buttons["strength.rest"]
        XCTAssertTrue(rest.waitForExistence(timeout: 5), "The rest pill appears after a set is checked")
        rest.tap()
        let skip = app.buttons["strength.rest.skip"]
        XCTAssertTrue(skip.waitForExistence(timeout: 5), "The rest timer opens")
        XCTAssertTrue(app.buttons["strength.rest.plus"].exists)
        XCTAssertTrue(app.buttons["strength.rest.minus"].exists)
        skip.tap()
        XCTAssertTrue(skip.waitForNonExistence(timeout: 5), "Skip closes the rest timer")
        XCTAssertTrue(rest.waitForNonExistence(timeout: 5), "and the pill goes")

        // Set 2: the same values, then checked.
        replace(app.textFields["strength.set.0.1.kg"], with: "60", in: app)
        replace(app.textFields["strength.set.0.1.reps"], with: "8", in: app)
        dismissKeyboard(app)
        let check2 = app.buttons["strength.set.0.1.check"]
        check2.tap()
        XCTAssertTrue(check2.isSelected, "Set 2 is done")

        // Finish › summary › Done saves and closes W01.
        app.buttons["strength.finish"].tap()
        let done = app.buttons["strength.summary.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5), "The summary opens")
        done.tap()
        XCTAssertTrue(addExercise.waitForNonExistence(timeout: 5), "W01 closes")

        let startAgain = app.buttons["activity.startStrength"]
        XCTAssertTrue(startAgain.waitForExistence(timeout: 5))
        XCTAssertEqual(startAgain.label, "Start strength workout", "A new workout can start")
        XCTAssertTrue(app.buttons["activity.repeatStrength"].exists, "Repeat last is offered after a finished session")
    }
}

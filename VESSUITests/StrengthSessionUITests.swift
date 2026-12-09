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

    /// "Finish workout?" (sets left unchecked): Finish.
    @MainActor
    private func confirmFinish(_ app: XCUIApplication) {
        // The dialog's button is exposed twice (nested): either one finishes.
        let byID = app.buttons["strength.finish.confirm"].firstMatch
        if byID.waitForExistence(timeout: 3) {
            byID.tap()
            return
        }
        let inSheet = app.sheets.buttons["Finish"]
        XCTAssertTrue(inSheet.waitForExistence(timeout: 3), "Finish asks first while sets are unchecked")
        inSheet.tap()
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

        // Finish saves; the summary takes W01's place (not over it); Done closes it.
        app.buttons["strength.finish"].tap()
        confirmFinish(app)
        let done = app.buttons["strength.summary.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5), "The summary opens")
        XCTAssertFalse(addExercise.exists, "W01 has closed under the summary")
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 5), "The summary closes")

        let startAgain = app.buttons["activity.startStrength"]
        XCTAssertTrue(startAgain.waitForExistence(timeout: 5))
        XCTAssertEqual(startAgain.label, "Start strength workout", "A new workout can start")
        XCTAssertTrue(app.buttons["activity.repeatStrength"].exists, "Repeat last is offered after a finished session")
    }

    /// Add › Workout › Strength: Start workout closes the sheet and opens W01;
    /// "Log without tracking" brings the duration form back. Add opens on
    /// Workout (the type used within the last hour of the demo clock).
    @MainActor
    func testAddSheetStrengthStartsSession() throws {
        let moment = Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: 6, hour: 18, minute: 40)) ?? .now
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedSampleData", "-demoClock", "-appearance", "dark",
                               "-add.lastType", "workout", "-add.lastTypeAt", String(moment.timeIntervalSince1970)]
        app.launch()
        let add = app.tabBars.buttons["Add"]
        XCTAssertTrue(add.waitForExistence(timeout: 15), "Missing \(add)")
        add.tap()

        let strengthTile = app.buttons["addWorkout.type.strength"]
        XCTAssertTrue(strengthTile.waitForExistence(timeout: 10), "Add opens on Workout")
        strengthTile.tap()

        // The other types keep the form; Strength offers the session instead.
        let logWithout = app.buttons["add.workout.strength.logWithoutTracking"]
        XCTAssertTrue(logWithout.waitForExistence(timeout: 5), "Strength offers Log without tracking")
        XCTAssertFalse(app.buttons["addWorkout.save"].exists, "no duration button while tracking")
        logWithout.tap()
        XCTAssertTrue(app.buttons["addWorkout.save"].waitForExistence(timeout: 5), "the duration form is back")
        app.buttons["addWorkout.type.walking"].tap()
        strengthTile.tap()

        let start = app.buttons["add.workout.strength.start"]
        XCTAssertTrue(start.waitForExistence(timeout: 5), "Missing \(start)")
        XCTAssertEqual(start.label, "Start strength workout")
        start.tap()

        let addExercise = app.buttons["strength.addExercise"]
        XCTAssertTrue(addExercise.waitForExistence(timeout: 10), "W01 opens over the app")
        XCTAssertFalse(start.exists, "the Add sheet is gone")
    }

    /// Add › Workout › Strength › Repeat last: after one finished session, the
    /// Add sheet offers it, and W01 opens with that session's exercise.
    @MainActor
    func testAddSheetRepeatLast() throws {
        let moment = Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: 6, hour: 18, minute: 40)) ?? .now
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedSampleData", "-demoClock", "-appearance", "dark",
                               "-add.lastType", "workout", "-add.lastTypeAt", String(moment.timeIntervalSince1970)]
        app.launch()
        let add = app.tabBars.buttons["Add"]
        let tile = app.buttons["addWorkout.type.strength"]
        let start = app.buttons["add.workout.strength.start"]
        let repeatLast = app.buttons["add.workout.strength.repeatLast"]

        // No finished session yet: no Repeat last.
        XCTAssertTrue(add.waitForExistence(timeout: 15), "Missing \(add)")
        add.tap()
        XCTAssertTrue(tile.waitForExistence(timeout: 10), "Add opens on Workout")
        tile.tap()
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        XCTAssertFalse(repeatLast.exists, "nothing to repeat yet")
        start.tap()

        // One set of Bench press, then Finish (sets left unchecked: confirm) › Done.
        let addExercise = app.buttons["strength.addExercise"]
        XCTAssertTrue(addExercise.waitForExistence(timeout: 10), "W01 opens")
        addExercise.tap()
        let search = app.textFields["strength.picker.search"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("Bench press")
        let bench = app.buttons["strength.picker.bench-press"]
        XCTAssertTrue(bench.waitForExistence(timeout: 5))
        bench.tap()
        replace(app.textFields["strength.set.0.0.kg"], with: "60", in: app)
        replace(app.textFields["strength.set.0.0.reps"], with: "8", in: app)
        dismissKeyboard(app)
        app.buttons["strength.set.0.0.check"].tap()
        app.buttons["strength.finish"].tap()
        confirmFinish(app)
        let done = app.buttons["strength.summary.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5), "The summary opens")
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 5))

        // Add › Strength now offers Repeat last; it opens W01 with Bench press.
        add.tap()
        XCTAssertTrue(tile.waitForExistence(timeout: 10))
        tile.tap()
        XCTAssertTrue(repeatLast.waitForExistence(timeout: 5), "Repeat last after a finished session")
        repeatLast.tap()
        XCTAssertTrue(addExercise.waitForExistence(timeout: 10), "W01 opens")
        XCTAssertFalse(repeatLast.exists, "the Add sheet is gone")
        XCTAssertTrue(app.textFields["strength.set.0.0.kg"].waitForExistence(timeout: 5), "Bench press is back, its sets with it")
        XCTAssertTrue(app.staticTexts["Bench press"].exists)
    }

    /// Captures: the Strength state of the Add › Workout sheet, Dark and Light,
    /// into Redesign/Captures/add-strength.
    @MainActor
    func testCaptureAddStrengthState() throws {
        let moment = Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: 6, hour: 18, minute: 40)) ?? .now
        let folder = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Redesign/Captures/add-strength")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for look in ["dark", "light"] {
            let app = XCUIApplication()
            app.launchArguments = ["-uiTesting", "-seedSampleData", "-demoClock", "-appearance", look,
                                   "-add.lastType", "workout", "-add.lastTypeAt", String(moment.timeIntervalSince1970)]
            app.launch()
            let add = app.tabBars.buttons["Add"]
            XCTAssertTrue(add.waitForExistence(timeout: 15), "Missing \(add)")
            add.tap()
            let tile = app.buttons["addWorkout.type.strength"]
            XCTAssertTrue(tile.waitForExistence(timeout: 10), "Add opens on Workout")
            tile.tap()
            XCTAssertTrue(app.buttons["add.workout.strength.start"].waitForExistence(timeout: 5))
            Thread.sleep(forTimeInterval: 1.5)
            try XCUIScreen.main.screenshot().pngRepresentation.write(to: folder.appending(path: "strength-\(look).png"))
            app.terminate()
        }
    }

    /// Captures after the device fixes, Dark, into Redesign/Captures/strength-device-fixes:
    /// Add › Strength, W01, Rest (W02), the summary and the Activity row.
    @MainActor
    func testCaptureDeviceFixes() throws {
        let moment = Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: 6, hour: 18, minute: 40)) ?? .now
        let folder = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Redesign/Captures/strength-device-fixes")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        func shot(_ name: String) throws {
            Thread.sleep(forTimeInterval: 1.5)
            try XCUIScreen.main.screenshot().pngRepresentation.write(to: folder.appending(path: "\(name).png"))
        }
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedSampleData", "-demoClock", "-appearance", "dark",
                               "-add.lastType", "workout", "-add.lastTypeAt", String(moment.timeIntervalSince1970)]
        app.launch()
        let add = app.tabBars.buttons["Add"]
        XCTAssertTrue(add.waitForExistence(timeout: 15), "Missing \(add)")
        add.tap()
        let tile = app.buttons["addWorkout.type.strength"]
        XCTAssertTrue(tile.waitForExistence(timeout: 10), "Add opens on Workout")
        tile.tap()
        let start = app.buttons["add.workout.strength.start"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        try shot("1-add-strength")
        start.tap()

        let addExercise = app.buttons["strength.addExercise"]
        XCTAssertTrue(addExercise.waitForExistence(timeout: 10), "W01 opens")
        addExercise.tap()
        let search = app.textFields["strength.picker.search"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("Bench press")
        let bench = app.buttons["strength.picker.bench-press"]
        XCTAssertTrue(bench.waitForExistence(timeout: 5))
        bench.tap()
        replace(app.textFields["strength.set.0.0.kg"], with: "60", in: app)
        replace(app.textFields["strength.set.0.0.reps"], with: "8", in: app)
        dismissKeyboard(app)
        app.buttons["strength.set.0.0.check"].tap()
        let rest = app.buttons["strength.rest"]
        XCTAssertTrue(rest.waitForExistence(timeout: 5))
        try shot("2-w01")

        rest.tap()
        let skip = app.buttons["strength.rest.skip"]
        XCTAssertTrue(skip.waitForExistence(timeout: 5))
        XCTAssertFalse(rest.exists, "the pill hides while the rest timer is open")
        try shot("3-rest")
        skip.tap()
        XCTAssertTrue(skip.waitForNonExistence(timeout: 5))

        app.buttons["strength.finish"].tap()
        confirmFinish(app)
        let done = app.buttons["strength.summary.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        try shot("4-summary")
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 5))

        let again = openActivity(app)
        XCTAssertTrue(again.exists)
        app.swipeUp()
        try shot("5-activity")
    }
}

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
        let confirm = app.buttons["strength.finish.confirm"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "Finish asks first while sets are unchecked")
        confirm.tap()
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

        // The check starts the rest in the bottom bar, in place of the
        // clock and Add exercise, which moves to the end of the list. Tapping the bar
        // opens W02 and the bar's countdown hides (one timer on screen);
        // Skip ends it.
        let rest = app.descendants(matching: .any)["strength.rest"]
        XCTAssertTrue(rest.waitForExistence(timeout: 5), "The rest bar appears after a set is checked")
        XCTAssertTrue(app.buttons["strength.rest.plus"].exists, "+15 s in the bar")
        XCTAssertTrue(app.buttons["strength.rest.minus"].exists, "−15 s in the bar")
        XCTAssertTrue(addExercise.waitForExistence(timeout: 5), "Add exercise moves to the end of the list during the rest")

        // While a field is edited the dock is gone entirely (no bar riding
        // up with the keyboard); Done brings it back.
        app.textFields["strength.set.0.1.kg"].tap()
        XCTAssertTrue(rest.waitForNonExistence(timeout: 5), "The dock hides while a field is edited")
        dismissKeyboard(app)
        XCTAssertTrue(rest.waitForExistence(timeout: 5), "The dock returns when editing ends")
        rest.tap()
        let restSheet = app.descendants(matching: .any)["strength.restSheet"]
        XCTAssertTrue(restSheet.waitForExistence(timeout: 5), "The rest timer opens")
        XCTAssertTrue(rest.waitForNonExistence(timeout: 5), "the bar's countdown hides while it is open")
        let skip = app.buttons["strength.rest.skip"]
        XCTAssertTrue(skip.exists)
        XCTAssertTrue(app.buttons["strength.rest.plus"].exists)
        XCTAssertTrue(app.buttons["strength.rest.minus"].exists)
        skip.tap()
        XCTAssertTrue(restSheet.waitForNonExistence(timeout: 5), "Skip closes the rest timer")
        XCTAssertFalse(rest.exists, "and the rest is over")
        XCTAssertTrue(addExercise.waitForExistence(timeout: 5), "Add exercise is back in the dock next to the clock")

        // Set 2: the same values, then checked.
        replace(app.textFields["strength.set.0.1.kg"], with: "60", in: app)
        replace(app.textFields["strength.set.0.1.reps"], with: "8", in: app)
        dismissKeyboard(app)
        let check2 = app.buttons["strength.set.0.1.check"]
        check2.tap()
        XCTAssertTrue(check2.isSelected, "Set 2 is done")

        // Skip from the bar itself, without opening W02.
        XCTAssertTrue(rest.waitForExistence(timeout: 5), "The next rest runs in the bar")
        app.buttons["strength.rest.skip"].tap()
        XCTAssertTrue(rest.waitForNonExistence(timeout: 5), "Skip in the bar ends the rest")

        // Finish asks first (sets left unchecked): Keep going closes the sheet
        // and W01 stays; Finish again, then confirm.
        app.buttons["strength.finish"].tap()
        let keepGoing = app.buttons["strength.finish.keepGoing"].firstMatch
        XCTAssertTrue(keepGoing.waitForExistence(timeout: 5), "The confirmation offers Keep going")
        keepGoing.tap()
        XCTAssertTrue(keepGoing.waitForNonExistence(timeout: 5), "Keep going closes the confirmation")
        XCTAssertTrue(app.buttons["strength.minimize"].exists, "W01 stays open")

        // Finish saves; the summary takes W01's place (not over it); Done closes it.
        app.buttons["strength.finish"].tap()
        confirmFinish(app)
        let done = app.buttons["strength.summary.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5), "The summary opens")
        XCTAssertFalse(app.buttons["strength.minimize"].exists, "W01 has closed under the summary")
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 5), "The summary closes")

        let startAgain = app.buttons["activity.startStrength"]
        XCTAssertTrue(startAgain.waitForExistence(timeout: 5))
        XCTAssertEqual(startAgain.label, "Start strength workout", "A new workout can start")
        XCTAssertTrue(app.buttons["activity.repeatStrength"].exists, "Repeat last is offered after a finished session")
    }

    /// Add › Workout: the strength card starts W01 without a tile, and closes
    /// the sheet; the Strength tile only logs a past workout (the duration
    /// form). Add opens on Workout (the type used within the last hour of the demo clock).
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
        let start = app.buttons["add.workout.strength.start"]
        XCTAssertTrue(start.waitForExistence(timeout: 5), "The strength card is there without a tile")
        XCTAssertEqual(start.label, "Start strength workout")

        // The Strength tile logs a past workout, like every other type.
        strengthTile.tap()
        let save = app.buttons["addWorkout.save"]
        XCTAssertTrue(save.waitForExistence(timeout: 5), "Strength shows the duration form")
        XCTAssertTrue(save.label.contains("strength session"), "Got \(save.label)")

        start.tap()

        let addExercise = app.buttons["strength.addExercise"]
        XCTAssertTrue(addExercise.waitForExistence(timeout: 10), "W01 opens over the app")
        XCTAssertFalse(start.exists, "the Add sheet is gone")
    }

    /// Add › Workout › Repeat last: after one finished session, the
    /// Add sheet's strength card offers it, and W01 opens with that session's exercise.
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

        // Add › Workout now offers Repeat last; it opens W01 with Bench press.
        add.tap()
        XCTAssertTrue(tile.waitForExistence(timeout: 10))
        XCTAssertTrue(repeatLast.waitForExistence(timeout: 5), "Repeat last after a finished session")
        repeatLast.tap()
        XCTAssertTrue(addExercise.waitForExistence(timeout: 10), "W01 opens")
        XCTAssertFalse(repeatLast.exists, "the Add sheet is gone")
        XCTAssertTrue(app.textFields["strength.set.0.0.kg"].waitForExistence(timeout: 5), "Bench press is back, its sets with it")
        XCTAssertTrue(app.staticTexts["Bench press"].exists)
    }

    /// Captures: the strength card on the Add › Workout sheet, Dark and Light,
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
            XCTAssertTrue(app.buttons["add.workout.strength.start"].waitForExistence(timeout: 10), "Add opens on Workout")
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
        let start = app.buttons["add.workout.strength.start"]
        XCTAssertTrue(start.waitForExistence(timeout: 10), "Add opens on Workout")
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
        let rest = app.descendants(matching: .any)["strength.rest"]
        XCTAssertTrue(rest.waitForExistence(timeout: 5))
        try shot("2-w01")

        rest.tap()
        let skip = app.buttons["strength.rest.skip"]
        XCTAssertTrue(skip.waitForExistence(timeout: 5))
        XCTAssertTrue(rest.waitForNonExistence(timeout: 5), "the bar's countdown hides while the rest timer is open")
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

    /// Captures of the W01 redesign into Redesign/Captures/strength-redesign:
    /// empty, two exercises, resting (the bar), Rest expanded and the Finish
    /// confirmation; Dark and Light, and Dark at AX3.
    @MainActor
    func testCaptureRedesign() throws {
        let moment = Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: 6, hour: 18, minute: 40)) ?? .now
        let folder = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Redesign/Captures/strength-redesign")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let looks: [(suffix: String, appearance: String, extra: [String])] = [
            ("dark", "dark", []),
            ("light", "light", []),
            ("ax3-dark", "dark", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]),
        ]
        for look in looks {
            func shot(_ name: String) throws {
                Thread.sleep(forTimeInterval: 1.5)
                try XCUIScreen.main.screenshot().pngRepresentation.write(to: folder.appending(path: "\(name)-\(look.suffix).png"))
            }
            let app = XCUIApplication()
            app.launchArguments = ["-uiTesting", "-seedSampleData", "-demoClock", "-appearance", look.appearance,
                                   "-add.lastType", "workout", "-add.lastTypeAt", String(moment.timeIntervalSince1970)] + look.extra
            app.launch()
            let add = app.tabBars.buttons["Add"]
            XCTAssertTrue(add.waitForExistence(timeout: 15), "Missing \(add)")
            let start = app.buttons["add.workout.strength.start"]
            // The first tap can land before the tab bar takes touches.
            for _ in 0..<2 where !start.exists {
                add.tap()
                _ = start.waitForExistence(timeout: 10)
            }
            XCTAssertTrue(start.exists, "Add opens on Workout")
            start.tap()

            let addExercise = app.buttons["strength.addExercise"]
            XCTAssertTrue(addExercise.waitForExistence(timeout: 10), "W01 opens")
            try shot("w01-empty")

            for (query, id) in [("Bench press", "bench-press"), ("Chest dip", "chest-dip")] {
                XCTAssertTrue(addExercise.waitForExistence(timeout: 5))
                addExercise.tap()
                let search = app.textFields["strength.picker.search"]
                XCTAssertTrue(search.waitForExistence(timeout: 5))
                search.tap()
                search.typeText(query)
                let row = app.buttons["strength.picker.\(id)"]
                XCTAssertTrue(row.waitForExistence(timeout: 5), "\(query) is listed")
                row.tap()
            }

            // Element swipes don't scroll this sheet's list: drag by coordinates.
            func drag(_ from: CGFloat, _ to: CGFloat) {
                app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: from))
                    .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: to)))
            }
            /// Scrolls a set's row clear of the header and the docked bar.
            func reveal(_ set: String) {
                let button = app.buttons["strength.set.\(set).check"]
                XCTAssertTrue(button.waitForExistence(timeout: 5))
                let height = app.frame.height
                for _ in 0..<8 {
                    if button.frame.maxY > height * 0.6 {
                        drag(0.6, 0.4)
                    } else if button.frame.minY < height * 0.25 {
                        drag(0.4, 0.6)
                    } else {
                        return
                    }
                }
            }
            func check(_ set: String, kg: String?, reps: String) {
                reveal(set)
                if let kg { replace(app.textFields["strength.set.\(set).kg"], with: kg, in: app) }
                replace(app.textFields["strength.set.\(set).reps"], with: reps, in: app)
                dismissKeyboard(app)
                reveal(set)
                app.buttons["strength.set.\(set).check"].tap()
                let skip = app.buttons["strength.rest.skip"]
                if skip.waitForExistence(timeout: 3) { skip.tap() }
                XCTAssertTrue(app.descendants(matching: .any)["strength.rest"].waitForNonExistence(timeout: 5))
            }
            check("0.0", kg: "60", reps: "8")
            check("0.1", kg: "60", reps: "8")
            check("1.0", kg: nil, reps: "10")
            try shot("w01-exercises")
            // Back to the top: the clock and the Volume · Sets · Exercises tiles.

            // One more set: the rest runs in the bar.
            reveal("0.2")
            replace(app.textFields["strength.set.0.2.kg"], with: "60", in: app)
            replace(app.textFields["strength.set.0.2.reps"], with: "7", in: app)
            dismissKeyboard(app)
            reveal("0.2")
            let check3 = app.buttons["strength.set.0.2.check"]
            check3.tap()
            XCTAssertTrue(check3.isSelected, "Set 3 is done")
            let rest = app.descendants(matching: .any)["strength.rest"]
            XCTAssertTrue(rest.waitForExistence(timeout: 5), "The rest runs in the bar")
            try shot("w01-resting")

            rest.tap()
            let restSheet = app.descendants(matching: .any)["strength.restSheet"]
            XCTAssertTrue(restSheet.waitForExistence(timeout: 5))
            try shot("rest-expanded")
            app.buttons["strength.rest.skip"].tap()
            XCTAssertTrue(restSheet.waitForNonExistence(timeout: 5))

            app.buttons["strength.finish"].tap()
            let keepGoing = app.buttons["strength.finish.keepGoing"].firstMatch
            XCTAssertTrue(keepGoing.waitForExistence(timeout: 5), "Finish asks first while sets are unchecked")
            try shot("finish-confirm")
            app.terminate()
        }
    }

    /// Captures: the workout summary, Dark and Light, into Redesign/Captures/strength-redesign.
    /// No drags: Bench press's first set is on screen as soon as it's added.
    @MainActor
    func testCaptureSummary() throws {
        let moment = Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: 6, hour: 18, minute: 40)) ?? .now
        let folder = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Redesign/Captures/strength-redesign")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for look in ["dark", "light"] {
            let app = XCUIApplication()
            app.launchArguments = ["-uiTesting", "-seedSampleData", "-demoClock", "-appearance", look,
                                   "-add.lastType", "workout", "-add.lastTypeAt", String(moment.timeIntervalSince1970)]
            app.launch()
            let add = app.tabBars.buttons["Add"]
            XCTAssertTrue(add.waitForExistence(timeout: 15), "Missing \(add)")
            add.tap()
            let start = app.buttons["add.workout.strength.start"]
            XCTAssertTrue(start.waitForExistence(timeout: 10))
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
            app.buttons["strength.finish"].tap()
            confirmFinish(app)
            let done = app.buttons["strength.summary.done"]
            XCTAssertTrue(done.waitForExistence(timeout: 5), "The summary opens")
            Thread.sleep(forTimeInterval: 1.5)
            try XCUIScreen.main.screenshot().pngRepresentation.write(to: folder.appending(path: "summary-\(look).png"))
            app.terminate()
        }
    }
}

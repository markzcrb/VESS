import XCTest

/// Pushes from the Drink page of the Add sheet open and stay responsive.
/// On iOS 18 a `dismiss` read inside the sheet's stack changed on every
/// navigation update, so Today's drinks (and Drinks) never finished
/// laying out and every query timed out (see `vessCloseSheet`). A hung app
/// makes XCUI wait a minute or more per query, so each step is timed too.
final class SheetPushHangUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    private func openAddDrink() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedSampleData", "-demoClock", "-appearance", "dark",
                               "-add.lastType", "drink", "-add.lastTypeAt", Self.demoMoment]
        app.launch()
        let add = app.tabBars.buttons["Add"]
        XCTAssertTrue(add.waitForExistence(timeout: 15))
        add.tap()
        XCTAssertTrue(app.buttons["addDrink.submit"].waitForExistence(timeout: 15))
        return app
    }

    /// Fails when `step` takes longer than `limit` (a hang shows as XCUI's
    /// own idle wait of a minute or more).
    @MainActor
    private func within(_ limit: TimeInterval, _ name: String, _ step: () -> Void) {
        let start = Date()
        step()
        let elapsed = Date().timeIntervalSince(start)
        XCTAssertLessThan(elapsed, limit, "\(name) took \(Int(elapsed)) s: the app didn't go idle")
    }

    @MainActor
    func testTodaysDrinksOpensAndResponds() throws {
        let app = openAddDrink()
        let today = app.buttons["addDrink.today"]
        for _ in 0..<8 where !today.isHittable { app.swipeUp() }
        today.tap()

        let rows = app.buttons.matching(identifier: "drinks.log")
        within(15, "Opening Today's drinks") {
            XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 8), "Today's drinks shows the day's drinks")
            XCTAssertTrue(rows.firstMatch.isHittable)
        }
        // A tap edits the drink: the page still takes input.
        within(15, "Editing a drink") {
            rows.firstMatch.tap()
            XCTAssertTrue(app.buttons["editDrink.save"].waitForExistence(timeout: 8), "A tap opens the drink")
        }
        app.swipeDown(velocity: .fast)
        within(15, "Going back") {
            XCTAssertTrue(app.buttons["sheet.back"].firstMatch.waitForExistence(timeout: 8))
            app.buttons["sheet.back"].firstMatch.tap()
            XCTAssertTrue(app.buttons["addDrink.submit"].waitForExistence(timeout: 8), "Back returns to Add drink")
        }
    }

    @MainActor
    func testMoreDrinksOpensAndResponds() throws {
        let app = openAddDrink()
        app.buttons["addDrink.more"].tap()
        within(15, "Opening Drinks") {
            let new = app.buttons["addDrink.new"]
            XCTAssertTrue(new.waitForExistence(timeout: 8), "Drinks shows its list")
            for _ in 0..<8 where !new.isHittable { app.swipeUp() }
            XCTAssertTrue(new.isHittable)
        }
        within(15, "Closing the sheet") {
            app.buttons["sheet.close"].firstMatch.tap()
            XCTAssertTrue(app.buttons["addDrink.submit"].waitForNonExistence(timeout: 8), "✕ closes the sheet")
        }
    }

    /// Add › Supplements › Edit pushes Supplements on the sheet's stack (the
    /// same shape that looped on iOS 18), then ✕ closes the sheet.
    @MainActor
    func testSupplementsEditOpensAndResponds() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedSampleData", "-demoClock", "-appearance", "dark",
                               "-add.lastType", "supplements", "-add.lastTypeAt", Self.demoMoment]
        app.launch()
        let add = app.tabBars.buttons["Add"]
        XCTAssertTrue(add.waitForExistence(timeout: 15))
        add.tap()
        let edit = app.buttons["addSupplements.edit"]
        XCTAssertTrue(edit.waitForExistence(timeout: 15), "Add opens on Supplements, with Edit")
        within(15, "Opening Supplements") {
            edit.tap()
            XCTAssertTrue(app.buttons["supplements.add"].waitForExistence(timeout: 8), "Supplements shows its list")
        }
        within(15, "Closing the sheet") {
            app.buttons["sheet.close"].firstMatch.tap()
            XCTAssertTrue(edit.waitForNonExistence(timeout: 8), "✕ closes the sheet")
        }
    }

    /// The demo clock's moment (`AppClock.demoMoment`): Add opens on Drink.
    private static var demoMoment: String {
        let date = Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: 6, hour: 18, minute: 40)) ?? .now
        return String(date.timeIntervalSince1970)
    }
}

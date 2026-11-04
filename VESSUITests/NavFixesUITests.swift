import XCTest

/// Four taps push real screens: Today's Water ring and Hydration row open
/// W01 Hydration; Nutrition's Favourites and My foods chips open their own
/// screens. Each test checks the destination, then that Back returns.
/// `testCaptureSavedFoods` saves the two new screens, with foods and empty,
/// in light and dark, to Redesign/Captures/nav-fixes.
private extension XCUIElement {
    /// Waits for the selected trait (a segment after its animation).
    func waitForSelection(timeout: TimeInterval = 5) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isSelected == true"), object: self)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}

final class NavFixesUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    private func launch(_ extra: [String] = [], look: String = "light") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedSampleData", "-demoClock", "-appearance", look] + extra
        app.launch()
        return app
    }

    @MainActor
    private func tap(_ element: XCUIElement, in app: XCUIApplication) {
        XCTAssertTrue(element.waitForExistence(timeout: 15), "Missing \(element)")
        for _ in 0..<8 where !element.isHittable { app.swipeUp() }
        element.tap()
    }

    /// Back, then the element that opened the screen is there again.
    @MainActor
    private func back(_ app: XCUIApplication, to origin: XCUIElement) {
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(origin.waitForExistence(timeout: 5), "Back didn't return")
    }

    @MainActor
    func testWaterRingOpensHydration() throws {
        let app = launch()
        let ring = app.buttons["today.ring.water"].firstMatch
        tap(ring, in: app)
        XCTAssertTrue(app.navigationBars["Hydration"].waitForExistence(timeout: 10), "Water didn't open Hydration")
        XCTAssertFalse(app.buttons["addDrink.more"].exists, "The drink sheet opened instead")
        back(app, to: ring)
    }

    @MainActor
    func testBreakdownHydrationOpensHydration() throws {
        let app = launch()
        let row = app.buttons["today.breakdown.hydration"].firstMatch
        tap(row, in: app)
        XCTAssertTrue(app.navigationBars["Hydration"].waitForExistence(timeout: 10), "The Hydration row didn't open Hydration")
        back(app, to: row)
    }

    @MainActor
    func testBreakdownFibreOpensMacros() throws {
        let app = launch()
        let row = app.buttons["today.breakdown.fibre"].firstMatch
        tap(row, in: app)
        XCTAssertTrue(app.navigationBars["Macros"].waitForExistence(timeout: 10), "The Fibre row didn't open Macros")
        back(app, to: row)
    }

    @MainActor
    func testFavouritesChipOpensFavourites() throws {
        let app = launch(["-savedFoodsDemo"])
        tap(app.tabBars.buttons["Nutrition"], in: app)
        let chip = app.buttons["nutrition.favorites"].firstMatch
        tap(chip, in: app)
        XCTAssertTrue(app.descendants(matching: .any)["favourites.list"].waitForExistence(timeout: 10), "Favourites didn't open")
        XCTAssertTrue(app.navigationBars["Favourites"].exists)
        back(app, to: chip)
    }

    @MainActor
    func testMyFoodsChipOpensMyFoods() throws {
        let app = launch(["-savedFoodsDemo"])
        tap(app.tabBars.buttons["Nutrition"], in: app)
        let chip = app.buttons["nutrition.myFoods"].firstMatch
        tap(chip, in: app)
        XCTAssertTrue(app.descendants(matching: .any)["myFoods.list"].waitForExistence(timeout: 10), "My foods didn't open")
        XCTAssertTrue(app.navigationBars["My foods"].exists)
        back(app, to: chip)
    }

    // MARK: Plan segments

    /// Grocery with nothing planned › Plan meals: Week is selected.
    @MainActor
    func testPlanMealsSwitchesToWeek() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedProfileOnly", "-demoClock", "-appearance", "light"]
        app.launch()
        tap(app.tabBars.buttons["Plan"], in: app)
        tap(app.buttons["Grocery"].firstMatch, in: app)
        XCTAssertTrue(app.buttons["Grocery"].firstMatch.waitForSelection())
        tap(app.buttons["Plan meals"].firstMatch, in: app)
        XCTAssertTrue(app.buttons["Week"].firstMatch.waitForSelection(), "Plan meals didn't select Week")
        XCTAssertFalse(app.buttons["Grocery"].firstMatch.isSelected)
    }

    /// Week › Grocery list: Grocery is selected.
    @MainActor
    func testGroceryRowSwitchesToGrocery() throws {
        let app = launch()
        tap(app.tabBars.buttons["Plan"], in: app)
        XCTAssertTrue(app.buttons["Week"].firstMatch.waitForSelection())
        tap(app.buttons["plan.grocery"].firstMatch, in: app)
        XCTAssertTrue(app.buttons["Grocery"].firstMatch.waitForSelection(), "The Grocery list row didn't select Grocery")
        XCTAssertFalse(app.buttons["Week"].firstMatch.isSelected)
    }

    // MARK: Captures

    private static let folder = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "Redesign/Captures/nav-fixes")

    @MainActor
    private func capture(_ name: String) throws {
        Thread.sleep(forTimeInterval: 1.5)
        try FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
        try XCUIScreen.main.screenshot().pngRepresentation.write(to: Self.folder.appending(path: "\(name).png"))
    }

    @MainActor
    func testCaptureSavedFoods() throws {
        #if !targetEnvironment(simulator)
        throw XCTSkip("Captures are written to the Mac's repo folder: simulator only")
        #endif
        for look in ["light", "dark"] {
            for filled in [true, false] {
                for (chip, list, name) in [("nutrition.favorites", "favourites.list", "favourites"), ("nutrition.myFoods", "myFoods.list", "my-foods")] {
                    let app = launch(filled ? ["-savedFoodsDemo"] : [], look: look)
                    tap(app.tabBars.buttons["Nutrition"], in: app)
                    tap(app.buttons[chip].firstMatch, in: app)
                    XCTAssertTrue(app.descendants(matching: .any)[list].waitForExistence(timeout: 10))
                    try capture("\(name)-\(filled ? "data" : "empty")-\(look)")
                }
            }
        }
    }

    /// You › Supplements shows today's state; the circle marks one taken
    /// and, tapped again, not taken.
    @MainActor
    func testSupplementTakenToday() throws {
        let app = launch()
        tap(app.tabBars.buttons["You"], in: app)
        tap(app.buttons["Supplements"].firstMatch, in: app)
        // The sample day has Vitamin D taken at 08:10; Omega-3 isn't taken.
        let vitaminD = app.staticTexts["supplements.state.Vitamin D"]
        XCTAssertTrue(vitaminD.waitForExistence(timeout: 10))
        XCTAssertTrue(vitaminD.label.hasPrefix("Taken"), vitaminD.label)
        let omega = app.staticTexts["supplements.state.Omega-3"]
        XCTAssertTrue(omega.label.hasPrefix("Not"), omega.label)
        let check = app.buttons["supplements.taken.Omega-3"]
        check.tap()
        XCTAssertTrue(omega.waitForLabel(prefix: "Taken"), omega.label)
        check.tap()
        XCTAssertTrue(omega.waitForLabel(prefix: "Not"), omega.label)
    }
}

private extension XCUIElement {
    func waitForLabel(prefix: String, timeout: TimeInterval = 5) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label BEGINSWITH %@", prefix), object: self)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}

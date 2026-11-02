import XCTest

/// Four taps push real screens: Today's Water ring and Hydration row open
/// W01 Hydration; Nutrition's Favourites and My foods chips open their own
/// screens. Each test checks the destination, then that Back returns.
/// `testCaptureSavedFoods` saves the two new screens, with foods and empty,
/// in light and dark, to Redesign/Captures/nav-fixes.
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
}

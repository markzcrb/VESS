import XCTest

/// Sources and methods opens from You › About and from each "How it's
/// calculated" link, at the matching section.
final class SourcesUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedSampleData", "-demoClock", "-appearance", "dark"]
        app.launch()
        return app
    }

    @MainActor
    private func tap(_ element: XCUIElement, in app: XCUIApplication) {
        XCTAssertTrue(element.waitForExistence(timeout: 15), "Missing \(element)")
        for _ in 0..<12 where !element.isHittable { app.swipeUp() }
        element.tap()
    }

    /// Taps the screen's link, checks the page opened at `anchor`, goes back.
    @MainActor
    private func openSources(at anchor: String, in app: XCUIApplication) {
        tap(app.buttons["howCalculated.\(anchor)"], in: app)
        XCTAssertTrue(app.navigationBars["Sources and methods"].waitForExistence(timeout: 10))
        let section = app.descendants(matching: .any)["sources.\(anchor)"].firstMatch
        XCTAssertTrue(section.waitForExistence(timeout: 5), "No \(anchor) section")
        XCTAssertTrue(section.isHittable, "The \(anchor) section is on screen")
        app.navigationBars.buttons.firstMatch.tap()
    }

    @MainActor
    func testOpensFromAboutAndEachLink() throws {
        let app = launch()

        // You › About › Sources and methods, down to the footer.
        tap(app.tabBars.buttons["You"], in: app)
        tap(app.buttons["Sources and methods"].firstMatch, in: app)
        XCTAssertTrue(app.navigationBars["Sources and methods"].waitForExistence(timeout: 10))
        let footer = app.staticTexts["sources.footer"]
        for _ in 0..<15 where !footer.isHittable { app.swipeUp() }
        XCTAssertTrue(footer.isHittable)
        app.navigationBars.buttons.firstMatch.tap()

        // Fuel, Energy and Hydration from Today; Alcohol from Hydration.
        tap(app.tabBars.buttons["Today"], in: app)
        tap(app.buttons["today.fuel"].firstMatch, in: app)
        openSources(at: "energy", in: app)
        app.navigationBars.buttons.firstMatch.tap()

        tap(app.buttons["today.openEnergy"].firstMatch, in: app)
        openSources(at: "energy", in: app)
        app.navigationBars.buttons.firstMatch.tap()

        tap(app.buttons["today.hydration.open"].firstMatch, in: app)
        openSources(at: "hydration", in: app)
        tap(app.buttons["hydration.alcohol"].firstMatch, in: app)
        openSources(at: "alcohol", in: app)
        app.terminate()

        // Nutrients from Nutrition.
        let nutrition = launch()
        tap(nutrition.tabBars.buttons["Nutrition"], in: nutrition)
        tap(nutrition.buttons["nutrition.nutrients"].firstMatch, in: nutrition)
        openSources(at: "nutrients", in: nutrition)
    }
}

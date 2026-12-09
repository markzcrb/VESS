import XCTest

/// R08: Share workout with its demo session (`-strengthShareDemo`: Wednesday,
/// Lower body, 52 min, 8 420 kg, 18 sets, 5 exercises, new best back squat
/// 100 kg × 5), opened over the app on launch.
final class StrengthShareUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedSampleData", "-strengthShareDemo", "-demoClock", "-appearance", "dark",
                               "-add.lastTypeAt", "0"]
        app.launch()
        return app
    }

    @MainActor
    func testCardAndOptions() throws {
        let app = launch()
        let card = app.descendants(matching: .any)["strength.share.card"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 15), "The share sheet opens")
        XCTAssertTrue(card.label.contains("Lower body"), card.label)
        XCTAssertTrue(card.label.contains("52 minutes"), card.label)
        XCTAssertTrue(card.label.contains("18 sets"), card.label)
        XCTAssertTrue(card.label.contains("5 exercises"), card.label)

        let transparent = app.buttons["strength.share.transparent"]
        XCTAssertTrue(transparent.exists, "The Transparent option is there")
        transparent.tap()
        XCTAssertTrue(app.buttons["strength.share.background"].exists)
        XCTAssertTrue(app.buttons["strength.share.save"].exists)
    }

    @MainActor
    func testShareOpensSystemShareSheet() throws {
        let app = launch()
        let share = app.buttons["strength.share.share"]
        XCTAssertTrue(share.waitForExistence(timeout: 15), "The share sheet opens")
        let enabled = NSPredicate(format: "isEnabled == true")
        expectation(for: enabled, evaluatedWith: share)
        waitForExpectations(timeout: 5)
        share.tap()

        let activityView = app.otherElements["ActivityListView"]
        let saveImage = app.cells["Save Image"]
        let copy = app.cells["Copy"]
        let appeared = activityView.waitForExistence(timeout: 10) || saveImage.exists || copy.exists
        XCTAssertTrue(appeared, "The system share sheet appears")
    }
}

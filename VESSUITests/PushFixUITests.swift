import XCTest

/// Pushes inside sheets: the header must not move during or after a push.
/// `testPushesForRecording` drives the pushes while the simulator is
/// recorded from outside; `testHeaderStaysPut` measures the header.
final class PushFixUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private var now: String { String(Date().timeIntervalSince1970) }

    @MainActor
    private func launch(type: String, slow: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedSampleData", "-appearance", "light",
                               "-add.lastType", type, "-add.lastTypeAt", now] + (slow ? ["-slowAnimations"] : [])
        app.launch()
        app.tabBars.buttons["Add"].tap()
        return app
    }

    /// ‹ in the sheet header, or the system back button before the fix.
    @MainActor
    private func back(_ app: XCUIApplication) {
        let header = app.buttons["sheet.back"]
        if header.exists && header.isHittable {
            header.tap()
        } else {
            app.navigationBars.buttons.firstMatch.tap()
        }
    }

    @MainActor
    func testPushesForRecording() throws {
        var app = launch(type: "food")
        XCTAssertTrue(app.buttons["foodSearch.createFood"].waitForExistence(timeout: 15))
        Thread.sleep(forTimeInterval: 2)
        app.buttons["foodSearch.createFood"].tap()
        Thread.sleep(forTimeInterval: 1.5)
        back(app)
        Thread.sleep(forTimeInterval: 1.5)
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'foodRow.'")).firstMatch.tap()
        Thread.sleep(forTimeInterval: 1.5)
        back(app)
        Thread.sleep(forTimeInterval: 1.5)

        app = launch(type: "drink")
        XCTAssertTrue(app.buttons["addDrink.more"].waitForExistence(timeout: 15))
        Thread.sleep(forTimeInterval: 1.5)
        app.buttons["addDrink.more"].tap()
        Thread.sleep(forTimeInterval: 1.5)
        let new = app.buttons["addDrink.new"]
        for _ in 0..<6 where !new.isHittable { app.swipeUp() }
        Thread.sleep(forTimeInterval: 0.8)
        new.tap()
        Thread.sleep(forTimeInterval: 1.5)
        back(app)
        Thread.sleep(forTimeInterval: 1.5)
        back(app)
        Thread.sleep(forTimeInterval: 1.5)
    }
}

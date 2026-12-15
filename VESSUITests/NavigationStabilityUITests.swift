import XCTest

/// Item 8: a pushed screen stays while Apple Health refreshes (every second
/// with `-healthRefreshLoop`); before, Steps › Statistics and Workouts ›
/// History snapped back to Today.
final class NavigationStabilityUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    private func launch(extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedSampleData", "-healthRefreshLoop", "-add.lastTypeAt", "0"] + extra
        app.launch()
        return app
    }

    /// Opens Activity from the Steps ring on Today.
    @MainActor
    private func openActivity(_ app: XCUIApplication) {
        let steps = app.buttons["today.ring.steps"]
        XCTAssertTrue(steps.waitForExistence(timeout: 10))
        for _ in 0..<3 where !steps.isHittable {
            // The strip's Fuel ring is hidden from VoiceOver (the hero reads it).
            app.buttons["today.ring.energy"].firstMatch.swipeLeft()
        }
        steps.tap()
        XCTAssertTrue(app.navigationBars["Activity"].waitForExistence(timeout: 10))
    }

    @MainActor
    private func tapLink(_ label: String, in app: XCUIApplication) {
        let link = app.buttons[label].firstMatch
        for _ in 0..<8 where !link.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(link.isHittable, "Can't reach \(label)")
        link.tap()
    }

    /// The screen is there, and still there 2 s later (two refreshes).
    @MainActor
    private func assertStays(_ title: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let bar = app.navigationBars[title]
        XCTAssertTrue(bar.waitForExistence(timeout: 5), "\(title) didn't open", file: file, line: line)
        Thread.sleep(forTimeInterval: 2)
        XCTAssertTrue(bar.exists, "\(title) snapped back", file: file, line: line)
    }

    /// Today › Steps › Statistics (the Steps ring opens Activity).
    @MainActor
    func testTodayStepsStatistics() throws {
        let app = launch()
        openActivity(app)
        tapLink("Statistics", in: app)
        assertStays("Statistics", in: app)
    }

    /// Activity › Statistics, after a refresh on Activity itself.
    @MainActor
    func testActivityStatistics() throws {
        let app = launch()
        openActivity(app)
        Thread.sleep(forTimeInterval: 1.5)
        tapLink("Statistics", in: app)
        assertStays("Statistics", in: app)
    }

    /// Activity › Workouts › History.
    @MainActor
    func testActivityWorkoutsHistory() throws {
        let app = launch()
        openActivity(app)
        tapLink("History", in: app)
        assertStays("History", in: app)
    }

    /// Steps › See step history (the insight card on Activity).
    /// On the demo clock (Tue 6 Oct, 18:40), where the sample week has the
    /// four earlier Tuesdays the card compares with.
    @MainActor
    func testStepsSeeStepHistory() throws {
        let app = launch(extra: ["-demoClock"])
        openActivity(app)
        // The card's link is in tracked caps.
        tapLink("SEE STEP HISTORY", in: app)
        assertStays("Steps", in: app)
    }

    /// You › Notifications › back, 10 times: the You list stays where it
    /// was, and a tap afterwards opens the row that was tapped. (The sweep
    /// once saw the rows land 49 pt lower after a back, and a tap open Habits
    /// instead of Supplements.) Help is Notifications' neighbour since the
    /// You rows moved into cards.
    @MainActor
    func testYouScrollPositionSurvivesBack() throws {
        let app = launch()
        let youTab = app.tabBars.buttons["You"]
        XCTAssertTrue(youTab.waitForExistence(timeout: 10))
        youTab.tap()
        let notifications = app.buttons["Notifications"].firstMatch
        let help = app.buttons["Help"].firstMatch
        for _ in 0..<8 where !(notifications.isHittable && help.isHittable) {
            app.swipeUp()
        }
        XCTAssertTrue(notifications.isHittable && help.isHittable, "Can't reach the rows")
        let before = help.frame.minY

        for round in 1...10 {
            notifications.tap()
            let bar = app.navigationBars["Notifications"]
            XCTAssertTrue(bar.waitForExistence(timeout: 5), "Notifications didn't open (\(round))")
            bar.buttons.element(boundBy: 0).tap()
            XCTAssertTrue(youTab.waitForExistence(timeout: 5))
            // Let the pop and the tab bar's return settle.
            Thread.sleep(forTimeInterval: 0.6)
            XCTAssertEqual(help.frame.minY, before, accuracy: 1, "The You list moved after back (\(round))")
        }

        help.tap()
        XCTAssertTrue(app.navigationBars["Help"].waitForExistence(timeout: 5), "The tap didn't open Help")
    }
}

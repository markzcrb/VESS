import XCTest

/// The tab bar goes with the push and comes back with the pop: back button,
/// a full swipe back and a swipe back cancelled halfway, 5 times each, for
/// every pushed screen. On the root the bar is always there, never late; on
/// the pushed screen it's never there.
final class TabBarUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedSampleData", "-tabBarTrace", "-add.lastTypeAt", "0"]
        app.launch()
        return app
    }

    private enum Pop: CaseIterable {
        case backButton, fullSwipe, cancelledSwipe
    }

    /// Opens a screen with `open`, checks it's `title`, pops it every way.
    /// `nested`: the screen is pushed from another pushed screen, so after
    /// the pop the bar must still be hidden.
    @MainActor
    private func checkPushes(_ app: XCUIApplication, title: String, root: String, nested: Bool = false, open: () -> Void,
                             file: StaticString = #filePath, line: UInt = #line) {
        let rootTab = app.tabBars.buttons[root]
        if !nested {
            XCTAssertTrue(rootTab.waitForExistence(timeout: 10), "No tab bar on the root", file: file, line: line)
        }
        for pop in Pop.allCases {
            for round in 1...5 {
                open()
                let bar = app.navigationBars[title]
                XCTAssertTrue(bar.waitForExistence(timeout: 5), "\(title) didn't open (\(pop), \(round))", file: file, line: line)
                XCTAssertFalse(rootTab.isHittable, "Tab bar on \(title) (\(pop), \(round))", file: file, line: line)
                switch pop {
                case .backButton:
                    bar.buttons.element(boundBy: 0).tap()
                case .fullSwipe:
                    // On a device the system now and then cancels a
                    // synthesized swipe near its end; the screen must then
                    // be as before (no bar), and the swipe is tried again.
                    for attempt in 1...3 {
                        swipeBack(app, to: 0.95)
                        if wait(for: bar, "exists == false", timeout: 2) { break }
                        XCTAssertFalse(rootTab.isHittable, "Tab bar after a cancelled swipe on \(title) (\(round), try \(attempt))", file: file, line: line)
                        print("TABBAR-RETRY \(title) round \(round) try \(attempt): the system cancelled the swipe")
                    }
                case .cancelledSwipe:
                    swipeBack(app, to: 0.25)
                    // Still on the pushed screen, still without the bar,
                    // and no stray back button: then the real pop.
                    XCTAssertTrue(bar.waitForExistence(timeout: 2), "Cancelled swipe left \(title) (\(round))", file: file, line: line)
                    XCTAssertFalse(rootTab.isHittable, "Tab bar after a cancelled swipe on \(title) (\(round))", file: file, line: line)
                    bar.buttons.element(boundBy: 0).tap()
                }
                XCTAssertTrue(wait(for: bar, "exists == false", timeout: 5), "\(title) didn't close (\(pop), \(round))", file: file, line: line)
                if nested {
                    XCTAssertFalse(rootTab.isHittable, "Tab bar on the screen under \(title) (\(pop), \(round))", file: file, line: line)
                    continue
                }
                // The moment the pop is over, the bar is there.
                XCTAssertTrue(rootTab.isHittable, "Tab bar missing after \(pop) from \(title) (\(round))", file: file, line: line)
                XCTAssertFalse(app.buttons["BackButton"].exists, "Stray back button after \(pop) from \(title) (\(round))", file: file, line: line)
            }
        }
    }

    /// From the leading edge; released at `fraction` of the width. Released
    /// slowly before the middle, the system cancels the pop.
    @MainActor
    private func swipeBack(_ app: XCUIApplication, to fraction: CGFloat) {
        let window = app.windows.firstMatch
        let start = window.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.3))
        let end = window.coordinate(withNormalizedOffset: CGVector(dx: fraction, dy: 0.3))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: fraction < 0.5 ? .slow : .fast, thenHoldForDuration: fraction < 0.5 ? 0.3 : 0)
    }

    private func wait(for element: XCUIElement, _ predicate: String, timeout: TimeInterval) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: predicate), object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    @MainActor
    private func tab(_ app: XCUIApplication, _ name: String) {
        let button = app.tabBars.buttons[name]
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        button.tap()
    }

    @MainActor
    private func scrollTo(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<8 where !element.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(element.isHittable, "Can't reach \(element)")
    }

    /// Steps is the fifth ring, half off screen.
    @MainActor
    private func openActivity(_ app: XCUIApplication) {
        let steps = app.buttons["today.ring.steps"]
        XCTAssertTrue(steps.waitForExistence(timeout: 10))
        for _ in 0..<3 where !steps.isHittable {
            // The strip's Fuel ring is hidden from VoiceOver (the hero reads it).
            app.buttons["today.ring.energy"].firstMatch.swipeLeft()
        }
        steps.tap()
    }

    // MARK: Today

    @MainActor
    func testCoach() throws {
        let app = launch()
        checkPushes(app, title: "Coach", root: "Today") { app.buttons["Coach"].firstMatch.tap() }
    }

    @MainActor
    func testEnergy() throws {
        let app = launch()
        checkPushes(app, title: "Energy", root: "Today") {
            let link = app.buttons["today.openEnergy"]
            scrollTo(link, in: app)
            link.tap()
        }
    }

    @MainActor
    func testActivity() throws {
        let app = launch()
        checkPushes(app, title: "Activity", root: "Today") { openActivity(app) }
    }

    @MainActor
    func testActivityStatisticsAndHistory() throws {
        let app = launch()
        openActivity(app)
        XCTAssertTrue(app.navigationBars["Activity"].waitForExistence(timeout: 10))
        checkPushes(app, title: "Statistics", root: "Today", nested: true) {
            let link = app.buttons["Statistics"].firstMatch
            scrollTo(link, in: app)
            link.tap()
        }
        checkPushes(app, title: "History", root: "Today", nested: true) {
            let link = app.buttons["History"].firstMatch
            scrollTo(link, in: app)
            link.tap()
        }
    }

    /// Meals › Diary switches to the Nutrition tab, on today, even when
    /// Nutrition was left on another day; no pushed DIARY copy.
    @MainActor
    func testDiaryOpensNutritionOnToday() throws {
        let app = XCUIApplication()
        // The demo clock (Tue 6 Oct): the first pill of the week is always
        // an earlier day that can be picked.
        app.launchArguments = ["-uiTesting", "-seedSampleData", "-demoClock", "-add.lastTypeAt", "0"]
        app.launch()
        let days = app.buttons.matching(NSPredicate(format: "label CONTAINS 'October'"))
        let selectedDay = days.matching(NSPredicate(format: "selected == true")).firstMatch

        tab(app, "Nutrition")
        XCTAssertTrue(selectedDay.waitForExistence(timeout: 10))
        let today = selectedDay.label
        days.element(boundBy: 0).tap()
        XCTAssertNotEqual(selectedDay.label, today, "Couldn't pick another day")

        tab(app, "Today")
        let link = app.buttons["Diary"].firstMatch
        scrollTo(link, in: app)
        link.tap()

        XCTAssertTrue(app.navigationBars["Nutrition"].waitForExistence(timeout: 5), "Diary didn't open Nutrition")
        XCTAssertTrue(app.tabBars.buttons["Nutrition"].isSelected)
        XCTAssertFalse(app.navigationBars["Diary"].exists, "A DIARY copy was pushed")
        XCTAssertEqual(selectedDay.label, today, "Nutrition isn't on today")
    }

    // MARK: Nutrition, Plan, You

    @MainActor
    func testCaffeine() throws {
        let app = launch()
        tab(app, "Nutrition")
        checkPushes(app, title: "Caffeine", root: "Nutrition") {
            let link = app.buttons["nutrition.caffeine"]
            scrollTo(link, in: app)
            link.tap()
        }
    }

    @MainActor
    func testPantryAndSuggestions() throws {
        let app = launch()
        tab(app, "Plan")
        checkPushes(app, title: "Pantry", root: "Plan") {
            let link = app.buttons["plan.pantry"]
            scrollTo(link, in: app)
            link.tap()
        }
        // Grocery is a segment on Plan, not a push; Suggestions is.
        checkPushes(app, title: "Suggestions", root: "Plan") {
            let link = app.buttons["plan.suggest"].firstMatch
            scrollTo(link, in: app)
            link.tap()
        }
    }

    @MainActor
    func testHealth() throws {
        let app = launch()
        tab(app, "You")
        checkPushes(app, title: "Health", root: "You") {
            let link = app.buttons["you.health"]
            scrollTo(link, in: app)
            link.tap()
        }
    }
}

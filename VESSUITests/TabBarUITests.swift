import XCTest

/// The tab bar goes with the push and comes back with the pop: the back
/// button, 5 times for every pushed screen. On the root the bar is always
/// there, never late; on the pushed screen it's never there.
/// `testSwipeBack` checks the interactive pop on one screen: a full swipe
/// back and one cancelled halfway, each tried again when the simulator
/// doesn't carry out the synthesized swipe as asked.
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

    /// Opens a screen with `open`, checks it's `title`, pops it with the
    /// back button. `nested`: the screen is pushed from another pushed
    /// screen, so after the pop the bar must still be hidden.
    @MainActor
    private func checkPushes(_ app: XCUIApplication, title: String, root: String, nested: Bool = false, open: () -> Void,
                             file: StaticString = #filePath, line: UInt = #line) {
        let rootTab = app.tabBars.buttons[root]
        if !nested {
            XCTAssertTrue(rootTab.waitForExistence(timeout: 10), "No tab bar on the root", file: file, line: line)
        }
        for round in 1...5 {
            open()
            let bar = app.navigationBars[title]
            XCTAssertTrue(bar.waitForExistence(timeout: 5), "\(title) didn't open (\(round))", file: file, line: line)
            XCTAssertFalse(rootTab.isHittable, "Tab bar on \(title) (\(round))", file: file, line: line)
            bar.buttons.element(boundBy: 0).tap()
            XCTAssertTrue(wait(for: bar, "exists == false", timeout: 5), "\(title) didn't close (\(round))", file: file, line: line)
            checkRoot(app, rootTab, after: "back from \(title) (\(round))", nested: nested, file: file, line: line)
        }
    }

    /// After a pop: the bar is there the moment it's over, with no stray
    /// back button; under a nested screen it stays hidden.
    @MainActor
    private func checkRoot(_ app: XCUIApplication, _ rootTab: XCUIElement, after what: String, nested: Bool = false,
                           file: StaticString = #filePath, line: UInt = #line) {
        if nested {
            XCTAssertFalse(rootTab.isHittable, "Tab bar on the screen under, after \(what)", file: file, line: line)
            return
        }
        XCTAssertTrue(rootTab.isHittable, "Tab bar missing after \(what)", file: file, line: line)
        XCTAssertFalse(app.buttons["BackButton"].exists, "Stray back button after \(what)", file: file, line: line)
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

    /// The interactive pop, on Caffeine, 3 rounds: a full swipe back pops
    /// it with the bar back at once; a swipe released at a quarter of the
    /// width leaves it, still without the bar. The simulator now and then
    /// cancels a synthesized full swipe or completes a short one; each is
    /// tried up to 3 times, and the screen must be right in between.
    @MainActor
    func testSwipeBack() throws {
        let app = launch()
        tab(app, "Nutrition")
        let rootTab = app.tabBars.buttons["Nutrition"]
        let bar = app.navigationBars["Caffeine"]

        func open() {
            guard !bar.exists else { return }
            let link = app.buttons["nutrition.caffeine"]
            scrollTo(link, in: app)
            link.tap()
            XCTAssertTrue(bar.waitForExistence(timeout: 5), "Caffeine didn't open")
            XCTAssertFalse(rootTab.isHittable, "Tab bar on Caffeine")
        }

        for round in 1...3 {
            open()
            var popped = false
            for attempt in 1...3 {
                swipeBack(app, to: 0.95)
                if wait(for: bar, "exists == false", timeout: 2) {
                    popped = true
                    break
                }
                XCTAssertFalse(rootTab.isHittable, "Tab bar after a cancelled full swipe (\(round), try \(attempt))")
                print("TABBAR-RETRY full swipe round \(round) try \(attempt): the system cancelled it")
            }
            XCTAssertTrue(popped, "A full swipe back never popped Caffeine (\(round))")
            checkRoot(app, rootTab, after: "a full swipe back (\(round))")

            var stayed = false
            for attempt in 1...3 {
                open()
                swipeBack(app, to: 0.25)
                // Let the cancelled pop settle back.
                Thread.sleep(forTimeInterval: 0.8)
                if bar.exists {
                    stayed = true
                    break
                }
                checkRoot(app, rootTab, after: "a short swipe the system completed (\(round), try \(attempt))")
                print("TABBAR-RETRY short swipe round \(round) try \(attempt): the system completed it")
            }
            XCTAssertTrue(stayed, "A short swipe always popped Caffeine (\(round))")
            XCTAssertFalse(rootTab.isHittable, "Tab bar after a cancelled swipe (\(round))")
            bar.buttons.element(boundBy: 0).tap()
            XCTAssertTrue(wait(for: bar, "exists == false", timeout: 5), "Caffeine didn't close (\(round))")
            checkRoot(app, rootTab, after: "back after a cancelled swipe (\(round))")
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

    /// You › My statistics: the profile card and each card push their
    /// screen and come back with the tab bar. Strength is left out: with
    /// no sessions it starts a workout instead.
    @MainActor
    func testYouStatistics() throws {
        let app = launch()
        tab(app, "You")
        let cards = [("you.header", "Profile"), ("you.stats.sleep", "Sleep"), ("you.stats.heart", "Heart"), ("you.stats.steps", "Steps"),
                     ("you.stats.nutrition", "Fuel"), ("you.stats.water", "Hydration"), ("you.stats.weight", "Weight")]
        for (id, title) in cards {
            checkPushes(app, title: title, root: "You") {
                let card = app.buttons[id].firstMatch
                scrollTo(card, in: app)
                card.tap()
            }
        }
    }

    /// You › header › Profile: name and sex save at once. Targets don't
    /// change by themselves, as on Body: Goals suggests new ones to accept.
    @MainActor
    func testProfileEdits() throws {
        let app = launch()
        tab(app, "You")
        let header = app.buttons["you.header"].firstMatch
        XCTAssertTrue(header.waitForExistence(timeout: 10))
        let energy = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Energy'")).firstMatch
        scrollTo(energy, in: app)
        let energyBefore = energy.label
        app.swipeDown(); app.swipeDown()
        header.tap()
        XCTAssertTrue(app.navigationBars["Profile"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Body mass index"].exists, "No BMI on Profile")

        let name = app.textFields.firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 20) + "Alex")

        let sex = app.buttons["profile.sex"].firstMatch
        sex.tap()
        app.buttons["Female"].firstMatch.tap()
        XCTAssertTrue(wait(for: sex, "label CONTAINS 'Female'", timeout: 5), "Sex didn't save: \(sex.label)")

        app.navigationBars["Profile"].buttons.element(boundBy: 0).tap()
        XCTAssertTrue(wait(for: header, "label CONTAINS 'Alex'", timeout: 5), "Name didn't reach You: \(header.label)")

        // The targets stay; Goals offers new ones from the new answers.
        scrollTo(energy, in: app)
        XCTAssertEqual(energy.label, energyBefore, "Targets changed without asking")
        energy.tap()
        XCTAssertTrue(app.navigationBars["Goals"].waitForExistence(timeout: 5))
        let suggested = app.buttons["goals.useSuggested"].firstMatch
        scrollTo(suggested, in: app)
        XCTAssertTrue(suggested.exists, "Goals doesn't suggest new targets")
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

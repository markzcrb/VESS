import XCTest

/// The new screens (W01 Hydration, F01 Fuel, A01 Alcohol, S01/S02 Sober):
/// every entry point opens its screen, without the tab bar.
final class NewScreensUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedSampleData", "-demoClock", "-add.lastTypeAt", "0"] + extra
        app.launch()
        return app
    }

    @MainActor
    private func reach(_ element: XCUIElement, in app: XCUIApplication) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "Missing \(element)")
        for _ in 0..<10 where !element.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(element.isHittable, "Can't reach \(element)")
    }

    /// The screen is open and the tab bar has gone (`vessHidesTabBar`).
    @MainActor
    private func assertOpened(_ title: String, in app: XCUIApplication, tab: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5), "\(title) didn't open", file: file, line: line)
        let tabButton = app.tabBars.buttons[tab]
        let hidden = NSPredicate(format: "isHittable == false")
        expectation(for: hidden, evaluatedWith: tabButton)
        waitForExpectations(timeout: 3)
    }

    // MARK: W01 Hydration

    @MainActor
    func testHydrationFromTodayHeader() throws {
        let app = launch()
        let header = app.buttons["today.hydration.open"].firstMatch
        reach(header, in: app)
        header.tap()
        assertOpened("Hydration", in: app, tab: "Today")
    }

    @MainActor
    func testHydrationFromWaterBar() throws {
        let app = launch()
        let bar = app.buttons["today.water.value"].firstMatch
        reach(bar, in: app)
        bar.tap()
        assertOpened("Hydration", in: app, tab: "Today")
    }

    @MainActor
    func testHydrationFromNutritionDrinks() throws {
        let app = launch()
        app.tabBars.buttons["Nutrition"].tap()
        let header = app.buttons["nutrition.drinks.open"].firstMatch
        reach(header, in: app)
        header.tap()
        assertOpened("Hydration", in: app, tab: "Nutrition")
    }

    /// Quick add logs water: the drink list gains a row.
    @MainActor
    func testHydrationQuickAdd() throws {
        let app = launch()
        let header = app.buttons["today.hydration.open"].firstMatch
        reach(header, in: app)
        header.tap()
        XCTAssertTrue(app.navigationBars["Hydration"].waitForExistence(timeout: 5))
        // The section header is in tracked caps.
        let before = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH[c] 'Today · '")).firstMatch
        XCTAssertTrue(before.waitForExistence(timeout: 5), "No drink list header")
        let count = Int(before.label.filter(\.isNumber)) ?? 0
        let add = app.buttons["hydration.add250"].firstMatch
        reach(add, in: app)
        add.tap()
        let after = app.staticTexts.matching(NSPredicate(format: "label ==[c] %@", "Today · \(count + 1) drinks")).firstMatch
        XCTAssertTrue(after.waitForExistence(timeout: 5), "The new drink didn't appear")
    }

    // MARK: A01 Alcohol

    @MainActor
    func testAlcoholFromHydration() throws {
        let app = launch()
        let header = app.buttons["today.hydration.open"].firstMatch
        reach(header, in: app)
        header.tap()
        XCTAssertTrue(app.navigationBars["Hydration"].waitForExistence(timeout: 5))
        let alcohol = app.buttons["hydration.alcohol"].firstMatch
        reach(alcohol, in: app)
        alcohol.tap()
        assertOpened("Alcohol", in: app, tab: "Today")
    }

    /// The drink sheet › More › Beer › See alcohol.
    @MainActor
    func testAlcoholFromDrinkSheet() throws {
        let app = launch()
        let header = app.buttons["today.hydration.open"].firstMatch
        reach(header, in: app)
        header.tap()
        let allDrinks = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'All drinks'")).firstMatch
        XCTAssertTrue(allDrinks.waitForExistence(timeout: 5))
        allDrinks.tap()
        let more = app.buttons["addDrink.more"].firstMatch
        XCTAssertTrue(more.waitForExistence(timeout: 5))
        more.tap()
        let beer = app.buttons["addDrink.drink.beer"].firstMatch
        reach(beer, in: app)
        beer.tap()
        let see = app.buttons["addDrink.seeAlcohol"].firstMatch
        XCTAssertTrue(see.waitForExistence(timeout: 5),
                      "Beer didn't select; the drink sheet shows no See alcohol link")
        see.tap()
        // Pushed in the sheet: the sheet header (‹ ALCOHOL ✕), no system bar.
        XCTAssertTrue(app.descendants(matching: .any)["alcohol.streak"].waitForExistence(timeout: 5), "Alcohol didn't open from the drink sheet")
        XCTAssertTrue(app.buttons["sheet.back"].firstMatch.exists)
        XCTAssertFalse(app.navigationBars["Alcohol"].exists, "The system bar is back inside the sheet")
    }

    /// Today › Energy › What moves your Fuel (Insights) › Alcohol.
    @MainActor
    func testAlcoholFromInsights() throws {
        let app = launch()
        let energy = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Energy'")).firstMatch
        reach(energy, in: app)
        energy.tap()
        let insights = app.buttons.matching(NSPredicate(format: "label ==[c] 'What moves your Fuel'")).firstMatch
        reach(insights, in: app)
        insights.tap()
        let alcohol = app.buttons["insights.alcohol"].firstMatch
        reach(alcohol, in: app)
        alcohol.tap()
        assertOpened("Alcohol", in: app, tab: "Today")
    }

    // MARK: S01 / S02 Sober

    /// You › Sober with no tracker opens S02; Start tracking shows it in S01.
    @MainActor
    private func createTracker(_ app: XCUIApplication, kind: String = "smoking") {
        app.tabBars.buttons["You"].tap()
        let row = app.buttons["Sober"].firstMatch
        reach(row, in: app)
        row.tap()
        let tile = app.buttons["sober.kind.\(kind)"].firstMatch
        XCTAssertTrue(tile.waitForExistence(timeout: 5), "S02 didn't open")
        tile.tap()
        app.buttons["sober.save"].firstMatch.tap()
        XCTAssertTrue(app.buttons["sober.chip.\(kind)"].waitForExistence(timeout: 5), "The tracker isn't in S01")
    }

    @MainActor
    func testSoberCreateTracker() throws {
        let app = launch()
        createTracker(app)
        assertOpened("Sober", in: app, tab: "You")
        XCTAssertTrue(app.descendants(matching: .any)["sober.ring"].exists)
    }

    /// Milestones are facts for VoiceOver: "7 days, next milestone, in 6
    /// days" and "1 day, reached on …", never buttons or selected.
    @MainActor
    func testSoberMilestonesAreNotControls() throws {
        let app = launch()
        createTracker(app)
        let next = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH '7 days, next milestone, in '")).firstMatch
        let reached = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH '1 day, reached on '")).firstMatch
        reach(next, in: app)
        XCTAssertTrue(reached.exists, "No reached milestone")
        for milestone in [next, reached] {
            XCTAssertNotEqual(milestone.elementType, .button, "\(milestone.label) is a button")
            XCTAssertFalse(milestone.isSelected, "\(milestone.label) is selected")
        }
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label BEGINSWITH '7 · ' OR label BEGINSWITH '1 · '")).count, 0, "A milestone tile is still a button")
    }

    /// Log a slip, confirmed, restarts the streak at 0.
    @MainActor
    func testSoberSlipRestartsStreak() throws {
        let app = launch()
        createTracker(app)
        let slip = app.buttons["sober.slip"].firstMatch
        reach(slip, in: app)
        slip.tap()
        // The dialog's button has the page button's label: tap the dialog's.
        let buttons = app.buttons.matching(NSPredicate(format: "label == 'Log a slip'"))
        let dialogShown = NSPredicate(format: "count >= 2")
        expectation(for: dialogShown, evaluatedWith: buttons)
        waitForExpectations(timeout: 5)
        let confirm = (0..<buttons.count).map { buttons.element(boundBy: $0) }.first { $0.identifier != "sober.slip" } ?? buttons.element(boundBy: 1)
        confirm.tap()
        let headline = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Day one starts tomorrow'")).firstMatch
        for _ in 0..<6 where !headline.exists { app.swipeDown() }
        XCTAssertTrue(headline.waitForExistence(timeout: 5), "The streak didn't restart")
    }

    @MainActor
    func testSoberFromHabits() throws {
        let app = launch()
        app.tabBars.buttons["You"].tap()
        let habits = app.buttons["Habits"].firstMatch
        reach(habits, in: app)
        habits.tap()
        let link = app.buttons["habits.sober"].firstMatch
        XCTAssertTrue(link.waitForExistence(timeout: 5))
        link.tap()
        XCTAssertTrue(app.buttons["sober.kind.alcohol"].waitForExistence(timeout: 5), "Sober (S02) didn't open from Habits")
    }

    /// A01 › Start an alcohol-free streak: S02 with Alcohol picked.
    @MainActor
    func testSoberFromAlcohol() throws {
        let app = launch()
        let energy = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Energy'")).firstMatch
        reach(energy, in: app)
        energy.tap()
        let insights = app.buttons.matching(NSPredicate(format: "label ==[c] 'What moves your Fuel'")).firstMatch
        reach(insights, in: app)
        insights.tap()
        let alcohol = app.buttons["insights.alcohol"].firstMatch
        reach(alcohol, in: app)
        alcohol.tap()
        let streak = app.buttons["alcohol.streak"].firstMatch
        reach(streak, in: app)
        streak.tap()
        let tile = app.buttons["sober.kind.alcohol"].firstMatch
        XCTAssertTrue(tile.waitForExistence(timeout: 5), "S02 didn't open from A01")
        XCTAssertTrue(tile.isSelected, "Alcohol isn't preselected")
    }

    // MARK: F01 Fuel

    @MainActor
    func testFuelFromRing() throws {
        let app = launch()
        let ring = app.buttons["today.fuel"].firstMatch
        reach(ring, in: app)
        ring.tap()
        assertOpened("Fuel", in: app, tab: "Today")
    }

    @MainActor
    func testFuelFromHeadline() throws {
        let app = launch()
        let line = app.buttons["today.dayWord"].firstMatch
        reach(line, in: app)
        line.tap()
        assertOpened("Fuel", in: app, tab: "Today")
    }

    /// Today › Energy › What moves your Fuel (Insights) › Fuel.
    @MainActor
    func testFuelFromInsights() throws {
        let app = launch()
        let energy = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Energy'")).firstMatch
        reach(energy, in: app)
        energy.tap()
        XCTAssertTrue(app.navigationBars["Energy"].waitForExistence(timeout: 5))
        // The card's link is in tracked caps.
        let insights = app.buttons.matching(NSPredicate(format: "label ==[c] 'What moves your Fuel'")).firstMatch
        reach(insights, in: app)
        insights.tap()
        let fuel = app.buttons["insights.fuel"].firstMatch
        reach(fuel, in: app)
        fuel.tap()
        assertOpened("Fuel", in: app, tab: "Today")
    }
}

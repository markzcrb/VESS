import XCTest

/// Every screen with `VESSSwipeActions`: open it, swipe a row part way
/// (buttons show), tap to close, swipe it all the way (it goes, Undo is
/// offered), Undo (it's back). Each step is timed, so a screen that never
/// goes idle (the iOS 18 sheet-push hang) fails in seconds. Demo data.
final class SwipeScreensWalkUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: Screens

    @MainActor
    func testTodaysDrinksInAddSheet() throws {
        let app = launch(["-add.lastType", "drink", "-add.lastTypeAt", Self.demoMoment])
        tap(app.tabBars.buttons["Add"], in: app)
        tap(app.buttons["addDrink.today"], in: app)
        exercise(app.buttons.matching(identifier: "drinks.log"), in: app)
    }

    @MainActor
    func testHydration() throws {
        let app = launch()
        tap(app.buttons["today.hydration.open"].firstMatch, in: app)
        exercise(app.buttons.matching(identifier: "hydration.log"), in: app)
    }

    @MainActor
    func testDiaryMeals() throws {
        let app = launch()
        tap(app.tabBars.buttons["Nutrition"], in: app)
        exercise(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'entry.'")), in: app)
    }

    /// The diary's drinks: one row per drink, its last glass deleted.
    @MainActor
    func testDiaryDrinks() throws {
        let app = launch()
        tap(app.tabBars.buttons["Nutrition"], in: app)
        let header = app.buttons["nutrition.drinks.open"].firstMatch
        reach(header, in: app)
        exercise(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Sparkling water'")), in: app)
    }

    @MainActor
    func testPantry() throws {
        let app = launch()
        tap(app.tabBars.buttons["Plan"], in: app)
        tap(app.buttons["plan.pantry"], in: app)
        exercise(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'pantry.' AND NOT (identifier IN {'pantry.pickDate', 'pantry.add', 'pantry.scan', 'pantry.scanReceipt'})")), in: app)
    }

    @MainActor
    func testHabits() throws {
        let app = launch(["-habitsDemo"])
        tap(app.tabBars.buttons["You"], in: app)
        tap(app.buttons["Habits"].firstMatch, in: app)
        exercise(app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'habits.row.'")), in: app)
    }

    /// Rows keep their circle and switch as their own controls, so the
    /// name stands for the row, and the drag starts left of the switch.
    @MainActor
    func testSupplements() throws {
        let app = launch()
        tap(app.tabBars.buttons["You"], in: app)
        tap(app.buttons["Supplements"].firstMatch, in: app)
        exercise(app.staticTexts.matching(NSPredicate(format: "label == 'Omega-3'")), in: app, from: 0.62)
    }

    @MainActor
    func testWorkouts() throws {
        let app = launch()
        let ring = app.descendants(matching: .any)["today.ring.steps"].firstMatch
        tap(ring, in: app)
        exercise(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Strength'")), in: app)
    }

    @MainActor
    func testMyRecipes() throws {
        let app = launch(["-recipesDemo"])
        openMyRecipes(app)
        exercise(app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'myRecipes.row.'")), in: app)
    }

    @MainActor
    func testFavourites() throws {
        let app = launch(["-savedFoodsDemo"])
        tap(app.tabBars.buttons["Nutrition"], in: app)
        tap(app.buttons["nutrition.favorites"].firstMatch, in: app)
        exercise(app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'favourites.row.'")), in: app)
    }

    // MARK: Steps

    @MainActor
    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedSampleData", "-demoClock", "-appearance", "dark"] + extra
        if !extra.contains("-add.lastTypeAt") { app.launchArguments += ["-add.lastTypeAt", "0"] }
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Add"].waitForExistence(timeout: 15))
        return app
    }

    @MainActor
    private func openMyRecipes(_ app: XCUIApplication) {
        tap(app.tabBars.buttons["Plan"], in: app)
        tap(app.buttons["Recipes"].firstMatch, in: app)
        tap(app.buttons["My recipes"].firstMatch, in: app)
    }

    @MainActor
    private func reach(_ element: XCUIElement, in app: XCUIApplication) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "\(element) not found")
        for _ in 0..<8 where !element.isHittable { app.swipeUp() }
    }

    @MainActor
    private func tap(_ element: XCUIElement, in app: XCUIApplication) {
        timed("Tapping \(element)") {
            reach(element, in: app)
            element.tap()
        }
    }

    /// Fails when `step` takes longer than 20 s (a hang shows as XCUI's own
    /// idle wait of a minute or more per query).
    @MainActor
    private func timed(_ name: String, _ step: () -> Void) {
        let start = Date()
        step()
        let elapsed = Date().timeIntervalSince(start)
        XCTAssertLessThan(elapsed, 20, "\(name) took \(Int(elapsed)) s: the app didn't go idle")
    }

    /// From `from` to `to` (shares of the window's width), at the row's height.
    @MainActor
    private func swipe(_ row: XCUIElement, from: CGFloat, to: CGFloat, in app: XCUIApplication) {
        let window = app.windows.firstMatch.frame
        let origin = app.coordinate(withNormalizedOffset: .zero)
        let y = row.frame.midY
        let start = origin.withOffset(CGVector(dx: window.width * from, dy: y))
        let end = origin.withOffset(CGVector(dx: window.width * to, dy: y))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.15)
    }

    /// Partial swipe, tap to close, full swipe, Undo; the row's label
    /// comes back. `from`: where the drag starts (clear of a row's controls).
    @MainActor
    private func exercise(_ rows: XCUIElementQuery, in app: XCUIApplication, from: CGFloat = 0.9) {
        let row = rows.firstMatch
        timed("Finding a row") { reach(row, in: app) }
        let label = row.label
        let count = rows.count

        timed("Partial swipe") {
            swipe(row, from: from, to: from - 0.2, in: app)
            XCTAssertFalse(app.buttons["undoToast.undo"].waitForExistence(timeout: 1), "A partial swipe deletes nothing")
        }
        timed("Closing") {
            let window = app.windows.firstMatch.frame
            app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: window.width * 0.45, dy: row.frame.midY)).tap()
            XCTAssertEqual(rows.count, count)
        }
        timed("Full swipe") {
            swipe(row, from: from, to: 0.02, in: app)
            XCTAssertTrue(app.buttons["undoToast.undo"].firstMatch.waitForExistence(timeout: 4), "A full swipe offers Undo")
        }
        timed("Undo") {
            // A pushed screen and the one under it can both show the
            // toast: tap the one on screen.
            let toasts = app.buttons.matching(identifier: "undoToast.undo").allElementsBoundByIndex
            (toasts.last { $0.isHittable } ?? toasts.last)?.tap()
            let back = rows.matching(NSPredicate(format: "label == %@", label)).firstMatch
            XCTAssertTrue(back.waitForExistence(timeout: 4), "Undo brings \(label) back")
        }
    }

    /// The demo clock's moment (`AppClock.demoMoment`): Add opens on Drink.
    private static var demoMoment: String {
        let date = Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: 6, hour: 18, minute: 40)) ?? .now
        return String(date.timeIntervalSince1970)
    }
}

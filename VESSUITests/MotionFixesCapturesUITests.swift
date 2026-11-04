import XCTest

/// Screenshots of the New recipe editor and its Add ingredient sheet, in
/// light and dark, to Redesign/Captures/motion-fixes/<phase>/ (the phase is
/// /tmp/umeva-motion-phase, else "after").
final class MotionFixesCapturesUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
        #if !targetEnvironment(simulator)
        throw XCTSkip("Captures are written to the Mac's repo folder: simulator only")
        #endif
    }

    private static var folder: URL {
        let phase = ((try? String(contentsOfFile: "/tmp/umeva-motion-phase", encoding: .utf8)) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Redesign/Captures/motion-fixes/\(phase.isEmpty ? "after" : phase)")
    }

    @MainActor
    private func capture(_ name: String) throws {
        Thread.sleep(forTimeInterval: 1.5)
        try FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
        try XCUIScreen.main.screenshot().pngRepresentation.write(to: Self.folder.appending(path: "\(name).png"))
    }

    @MainActor
    private func tap(_ element: XCUIElement, in app: XCUIApplication) {
        XCTAssertTrue(element.waitForExistence(timeout: 15), "Missing \(element)")
        for _ in 0..<8 where !element.isHittable { app.swipeUp() }
        element.tap()
    }

    @MainActor
    private func openEditor(_ look: String, _ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedSampleData", "-demoClock", "-appearance", look] + extra
        app.launch()
        tap(app.tabBars.buttons["Plan"], in: app)
        tap(app.buttons["Recipes"].firstMatch, in: app)
        tap(app.buttons["My recipes"].firstMatch, in: app)
        tap(app.buttons["myRecipes.new"], in: app)
        XCTAssertTrue(app.textFields["editor.name"].waitForExistence(timeout: 10))
        return app
    }

    @MainActor
    func testNewRecipeAndAddIngredient() throws {
        for look in ["light", "dark"] {
            let app = openEditor(look)
            try capture("new-recipe-\(look)")
            // Scrolled: content under the header.
            app.swipeUp(velocity: .slow)
            try capture("new-recipe-scrolled-\(look)")
            app.swipeDown(velocity: .slow)
            tap(app.buttons["editor.addIngredient"], in: app)
            XCTAssertTrue(app.descendants(matching: .any)["ingredient.search"].waitForExistence(timeout: 10))
            try capture("add-ingredient-\(look)")
            // The chips scrolled to their end: the last one whole, inside the inset.
            app.buttons["All"].firstMatch.swipeLeft()
            try capture("add-ingredient-chips-end-\(look)")
            app.terminate()
        }
    }

    /// The Add ingredient sheet's header, search field and chips beside the
    /// Add sheet's food search, at Default and xxxLarge, light and dark:
    /// `add-ingredient-header-<size>-<look>` at rest and `-scrolled` with
    /// results under the header; `add-food-search-<size>-<look>`.
    @MainActor
    func testAddIngredientHeader() throws {
        for (size, extra) in [("default", [String]()), ("xxxl", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL"])] {
            for look in ["light", "dark"] {
                let app = openEditor(look, extra)
                tap(app.buttons["editor.addIngredient"], in: app)
                let field = app.descendants(matching: .any)["ingredient.search"]
                XCTAssertTrue(field.waitForExistence(timeout: 10))
                try capture("add-ingredient-header-\(size)-\(look)")
                logFrames("ingredient \(size) \(look)", app, field: "ingredient.search", chip: "Generic · USDA")
                field.tap()
                app.typeText("oats")
                XCTAssertTrue(app.staticTexts["Oats"].waitForExistence(timeout: 10), "No results for oats")
                app.swipeUp(velocity: .slow)
                try capture("add-ingredient-header-scrolled-\(size)-\(look)")
                app.terminate()

                let add = XCUIApplication()
                add.launchArguments = ["-uiTesting", "-seedSampleData", "-demoClock", "-appearance", look, "-add.lastTypeAt", "0"] + extra
                add.launch()
                tap(add.tabBars.buttons["Add"], in: add)
                XCTAssertTrue(add.buttons["foodSearch.createFood"].waitForExistence(timeout: 10))
                try capture("add-food-search-\(size)-\(look)")
                logFrames("add \(size) \(look)", add, field: "foodSearch.query", chip: "Favourites")
                add.terminate()
            }
        }
    }

    /// The ✕, the search text field and the first chip, in points, so the
    /// two sheets can be compared exactly (HEADER-FRAMES in the log).
    @MainActor
    private func logFrames(_ name: String, _ app: XCUIApplication, field identifier: String, chip: String) {
        let close = app.buttons["sheet.close"].firstMatch.frame
        let field = app.textFields[identifier].firstMatch.frame
        let first = app.buttons[chip].firstMatch.frame
        print("HEADER-FRAMES \(name): close \(close) field \(field) chip \(first) field→chip \(first.minY - field.maxY)")
    }

    /// With one ingredient (cod from the pantry), the per-serving card's
    /// Contains flow: the Fish tag, then Add allergen as the next item.
    @MainActor
    func testNewRecipeContains() throws {
        for look in ["light", "dark"] {
            let app = openEditor(look)
            tap(app.buttons["editor.addIngredient"], in: app)
            tap(app.buttons["My pantry"].firstMatch, in: app)
            tap(app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'cod'")).firstMatch, in: app)
            tap(app.buttons["ingredient.add"], in: app)
            let addAllergen = app.buttons["editor.addAllergen"]
            XCTAssertTrue(addAllergen.waitForExistence(timeout: 10))
            for _ in 0..<6 where !addAllergen.isHittable { app.swipeUp(velocity: .slow) }
            try capture("new-recipe-contains-\(look)")
            app.terminate()
        }
    }

    // MARK: Videos
    //
    // Each drives one flow slowly, in dark, while `simctl io recordVideo`
    // records the simulator from outside the test.

    @MainActor
    private func openPlan(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-demoClock", "-appearance", "dark"] + extra
        app.launch()
        tap(app.tabBars.buttons["Plan"], in: app)
        Thread.sleep(forTimeInterval: 1.5)
        return app
    }

    /// Grocery with nothing planned › Plan meals › Week.
    @MainActor
    func testVideoPlanMeals() throws {
        let app = openPlan(["-seedProfileOnly"])
        tap(app.buttons["Grocery"].firstMatch, in: app)
        Thread.sleep(forTimeInterval: 1.5)
        tap(app.buttons["Plan meals"].firstMatch, in: app)
        Thread.sleep(forTimeInterval: 2)
    }

    /// Week › the Grocery list row › Grocery.
    @MainActor
    func testVideoGroceryRow() throws {
        let app = openPlan(["-seedSampleData"])
        tap(app.buttons["plan.grocery"].firstMatch, in: app)
        Thread.sleep(forTimeInterval: 2)
    }

    /// The month opens and closes, then opens and pages forward twice.
    @MainActor
    func testVideoCalendar() throws {
        let app = openPlan(["-seedSampleData"])
        let title = app.buttons["plan.title"]
        for _ in 0..<2 {
            tap(title, in: app)
            Thread.sleep(forTimeInterval: 1.5)
        }
        tap(title, in: app)
        Thread.sleep(forTimeInterval: 1.5)
        for _ in 0..<2 {
            tap(app.buttons["plan.nextWeek"], in: app)
            Thread.sleep(forTimeInterval: 1.5)
        }
    }
}

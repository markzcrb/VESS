import XCTest

/// Screenshots of the New recipe editor and its Add ingredient sheet, in
/// light and dark, to Redesign/Captures/motion-fixes/<phase>/ (the phase is
/// /tmp/umeva-motion-phase, else "after").
final class MotionFixesCapturesUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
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
    private func openEditor(_ look: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedSampleData", "-demoClock", "-appearance", look]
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
            app.terminate()
        }
    }
}

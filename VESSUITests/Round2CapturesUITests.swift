import XCTest

/// Captures for Mark's UI fix round 2, dark, light and AX5, written to
/// Redesign/Captures/ui-fix-2/<phase>/ (phase from /tmp/umeva-capture-phase,
/// else "after"). Simulator only; demo data.
final class Round2CapturesUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
        #if !targetEnvironment(simulator)
        throw XCTSkip("Captures are taken on the simulator")
        #endif
    }

    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "Redesign/Captures/ui-fix-2")

    private static var phase: String {
        let text = (try? String(contentsOfFile: "/tmp/umeva-capture-phase", encoding: .utf8)) ?? ""
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "after" : trimmed
    }

    static let looks: [(name: String, arguments: [String])] = [
        ("dark", ["-appearance", "dark"]),
        ("light", ["-appearance", "light"]),
        ("ax5", ["-appearance", "dark", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]),
    ]

    @MainActor
    func launch(_ extra: [String], demoClock: Bool = true) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedSampleData"] + (demoClock ? ["-demoClock", "-add.lastTypeAt", "0"] : []) + extra
        app.launch()
        return app
    }

    @MainActor
    func tap(_ element: XCUIElement, in app: XCUIApplication) {
        XCTAssertTrue(element.waitForExistence(timeout: 15), "Missing \(element)")
        for _ in 0..<10 where !element.isHittable { app.swipeUp() }
        element.tap()
    }

    @MainActor
    func capture(_ name: String) throws {
        Thread.sleep(forTimeInterval: 1.2)
        let screenshot = XCUIScreen.main.screenshot()
        let directory = Self.root.appending(path: Self.phase)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try screenshot.pngRepresentation.write(to: directory.appending(path: "\(name).png"))
    }

    // MARK: 6 No product found

    @MainActor
    func testNotFound() throws {
        for look in Self.looks {
            let app = launch(look.arguments + ["-demoBarcodeNotFound"])
            tap(app.tabBars.buttons["Add"], in: app)
            tap(app.buttons["foodSearch.barcode"], in: app)
            XCTAssertTrue(app.staticTexts["No product found"].waitForExistence(timeout: 15))
            try capture("6-not-found-\(look.name)")
        }
    }

    private var now: String { String(Date().timeIntervalSince1970) }

    // MARK: 1 Close buttons

    @MainActor
    func testCloseButtons() throws {
        for look in Self.looks {
            let app = launch(look.arguments)
            tap(app.tabBars.buttons["Plan"], in: app)
            tap(app.buttons["Recipes"], in: app)
            tap(app.buttons["My recipes"], in: app)
            tap(app.buttons["myRecipes.new"], in: app)
            XCTAssertTrue(app.buttons["sheet.close"].waitForExistence(timeout: 10))
            try capture("1-new-recipe-\(look.name)")

            // Reminder time (a VESSDateSheet) is checked by hand on the simulator.
        }
    }

    // MARK: 2 and 4 Drinks list and caffeine chart

    @MainActor
    func testDrinksAndCaffeine() throws {
        for look in Self.looks {
            let app = launch(look.arguments + ["-add.lastType", "drink", "-add.lastTypeAt", now], demoClock: false)
            tap(app.tabBars.buttons["Add"], in: app)
            tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Today,'")).firstMatch, in: app)
            XCTAssertTrue(app.buttons["Caffeine today"].waitForExistence(timeout: 10))
            try capture("2-drinks-\(look.name)")
            Thread.sleep(forTimeInterval: 1)
            // The link can miss a tap while the list settles: tap until it's gone.
            let link = app.buttons["Caffeine today"]
            for _ in 0..<3 where link.exists {
                tap(link, in: app)
                _ = link.waitForNonExistence(timeout: 4)
            }
            XCTAssertFalse(link.exists, "Caffeine didn't open")
            // Bring the chart's hour labels on screen (AX5 pushes them below the fold).
            let window = app.windows.firstMatch
            window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75))
                .press(forDuration: 0.05, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)))
            try capture("4-caffeine-\(look.name)")
        }
    }

    // MARK: 3b Pushes to profile (run with Instruments attached)

    @MainActor
    func testPushesForProfiling() throws {
        let app = launch([])
        tap(app.tabBars.buttons["Add"], in: app)
        XCTAssertTrue(app.buttons["foodSearch.createFood"].waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 8) // time to attach Instruments
        for _ in 0..<3 {
            app.buttons["foodSearch.createFood"].tap()
            XCTAssertTrue(app.textFields["customFood.name"].waitForExistence(timeout: 10))
            Thread.sleep(forTimeInterval: 1.5)
            // Pushed in the Add sheet: the sheet header's ‹, not a nav bar.
            app.buttons["sheet.back"].firstMatch.tap()
            Thread.sleep(forTimeInterval: 1.5)
            app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'foodRow.'")).firstMatch.tap()
            Thread.sleep(forTimeInterval: 1.5)
            // Pushed in the Add sheet: the sheet header's ‹, not a nav bar.
            app.buttons["sheet.back"].firstMatch.tap()
            Thread.sleep(forTimeInterval: 1.5)
        }
    }

    // MARK: 3a Add › Food

    @MainActor
    func testAddFood() throws {
        for look in Self.looks {
            let app = launch(look.arguments)
            tap(app.tabBars.buttons["Add"], in: app)
            XCTAssertTrue(app.buttons["foodSearch.createFood"].waitForExistence(timeout: 10))
            try capture("3a-add-food-\(look.name)")
        }
    }
}

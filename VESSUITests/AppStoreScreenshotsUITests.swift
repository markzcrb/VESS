import XCTest

/// The App Store screenshot set (English): run on the 6.9-inch simulator
/// (iPhone Pro Max, 1320 × 2868) in light mode with the status bar set to
/// 9:41 and a full battery first:
///
///     xcrun simctl status_bar booted override --time 9:41 --batteryState discharging --batteryLevel 100 --cellularBars 4 --wifiBars 3
///
/// Each test writes its PNG into Redesign/Captures/appstore/en/ (the
/// simulator's test runner can write to the Mac) and attaches it to the
/// result. Demo data only. Skipped on a device, whose size is wrong.
final class AppStoreScreenshotsUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
        #if !targetEnvironment(simulator)
        throw XCTSkip("App Store screenshots are taken on the 6.9-inch simulator")
        #endif
    }

    private static let folder = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "Redesign/Captures/appstore/en")

    @MainActor
    private func launch(_ extra: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-appearance", "light", "-add.lastTypeAt", "0"] + extra
        app.launch()
        return app
    }

    /// Lets animations settle, then saves the screen.
    @MainActor
    private func capture(_ name: String) throws {
        Thread.sleep(forTimeInterval: 1.5)
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        try FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
        try screenshot.pngRepresentation.write(to: Self.folder.appending(path: "\(name).png"))
    }

    @MainActor
    private func tap(_ element: XCUIElement, in app: XCUIApplication) {
        XCTAssertTrue(element.waitForExistence(timeout: 15), "Missing \(element)")
        for _ in 0..<8 where !element.isHittable { app.swipeUp() }
        element.tap()
    }

    @MainActor
    func test01FirstLaunch() throws {
        let app = launch([])
        XCTAssertTrue(app.buttons["onboarding.getStarted"].waitForExistence(timeout: 15))
        try capture("01-first-launch")
    }

    @MainActor
    func test02Today() throws {
        let app = launch(["-seedSampleData", "-demoClock"])
        XCTAssertTrue(app.descendants(matching: .any)["today.dayWord"].waitForExistence(timeout: 15))
        try capture("02-today")
    }

    @MainActor
    func test03PhotoEstimate() throws {
        let now = String(Date().timeIntervalSince1970)
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-appearance", "light", "-seedSampleData", "-aiMock", "-aiConsentGranted",
                               "-add.lastType", "photo", "-add.lastTypeAt", now]
        app.launch()
        tap(app.tabBars.buttons["Add"], in: app)
        tap(app.buttons["photo.sample"], in: app)
        XCTAssertTrue(app.buttons["photo.save"].waitForExistence(timeout: 15), "The estimate for review")
        try capture("03-photo-estimate")
    }

    @MainActor
    func test04CoachChart() throws {
        let app = launch(["-seedSampleData", "-demoClock", "-aiMock", "-aiConsentGranted", "-aiMockScenario", "screenshots"])
        tap(app.buttons["Coach"], in: app)
        let input = app.textFields["coach.input"].exists ? app.textFields["coach.input"] : app.textViews["coach.input"]
        XCTAssertTrue(input.waitForExistence(timeout: 15))
        input.tap()
        input.typeText("How is my protein today?")
        tap(app.buttons["coach.send"], in: app)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'of your 140 g'")).firstMatch.waitForExistence(timeout: 15))
        // The keyboard down, the answer and its chart in view.
        if app.buttons["keyboard.done"].exists { app.buttons["keyboard.done"].tap() }
        try capture("04-coach")
    }

    @MainActor
    func test05Recipes() throws {
        let app = launch(["-seedSampleData", "-demoClock"])
        tap(app.tabBars.buttons["Plan"], in: app)
        tap(app.buttons["Recipes"].firstMatch, in: app)
        XCTAssertTrue(app.buttons["discover.featured"].waitForExistence(timeout: 15))
        try capture("05-recipes")
    }

    @MainActor
    func test06Hydration() throws {
        let app = launch(["-seedSampleData", "-demoClock"])
        tap(app.buttons["today.hydration.open"].firstMatch, in: app)
        XCTAssertTrue(app.navigationBars["Hydration"].waitForExistence(timeout: 15))
        try capture("06-hydration")
    }

    @MainActor
    func test07Sober() throws {
        let app = launch(["-seedSampleData", "-demoClock"])
        tap(app.tabBars.buttons["You"], in: app)
        tap(app.buttons["Sober"].firstMatch, in: app)
        tap(app.buttons["sober.kind.smoking"].firstMatch, in: app)
        tap(app.buttons["sober.save"].firstMatch, in: app)
        XCTAssertTrue(app.descendants(matching: .any)["sober.ring"].waitForExistence(timeout: 15))
        try capture("07-sober")
    }
}

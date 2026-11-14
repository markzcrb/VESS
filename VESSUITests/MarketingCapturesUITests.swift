import XCTest

/// Marketing captures (6 Nov): the Health sections and the meal photo flow,
/// at the iPhone 17 Pro's native 1206 × 2622 (other sizes skip), dark and
/// light, as Redesign/Captures/marketing-1106/<look>/<name>.png. Demo data
/// only: the persona Alex (`-siteCaptures` on the sample data and the demo
/// clock), the demo Health snapshot (nothing is read from or written to
/// Health), and the AI mock's `marketing` answer for the photo (no server
/// call, no quota). The camera is a photo of a plated meal from this bundle
/// (`-cameraStill`, DEBUG only), since the simulator has none.
///
/// Run on the "iPhone 17 Pro (site)" simulator with the status bar set:
///
///     xcrun simctl status_bar <udid> override --time 9:41 --batteryState charged \
///       --batteryLevel 100 --cellularMode active --cellularBars 4 --wifiBars 3 --operatorName ""
///     xcrun simctl privacy <udid> grant camera app.umeva.ios   # no permission alert
final class MarketingCapturesUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
        #if !targetEnvironment(simulator)
        throw XCTSkip("Marketing captures are taken on the simulator")
        #endif
        let image = XCUIScreen.main.screenshot().image
        guard image.size.width * image.scale == 1206, image.size.height * image.scale == 2622 else {
            throw XCTSkip("Marketing captures are 1206 × 2622 (iPhone 17 Pro)")
        }
    }

    private static let folder = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "Redesign/Captures/marketing-1106")
    private static let looks = ["dark", "light"]

    /// The demo clock's moment, so Add opens on Photo (the type used within the hour).
    private static var demoMoment: String {
        let date = Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: 6, hour: 18, minute: 40)) ?? .now
        return String(date.timeIntervalSince1970)
    }

    @MainActor
    private func launch(_ look: String, _ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedSampleData", "-demoClock", "-siteCaptures",
                               "-aiMock", "-aiConsentGranted", "-aiMockScenario", "marketing",
                               "-appearance", look, "-AppleLanguages", "(en-GB)", "-AppleLocale", "en_GB",
                               // The simulator copies the Mac's 12-hour setting; en-GB's clock is 24-hour.
                               "-AppleICUForce12HourTime", "NO", "-AppleICUForce24HourTime", "YES"] + extra
        app.launch()
        return app
    }

    /// Lets animations settle, then saves the screen; returns its PNG.
    @MainActor
    @discardableResult
    private func capture(_ name: String, _ look: String) throws -> Data {
        Thread.sleep(forTimeInterval: 1.5)
        let png = XCUIScreen.main.screenshot().pngRepresentation
        let directory = Self.folder.appending(path: look)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try png.write(to: directory.appending(path: "\(name).png"))
        return png
    }

    @MainActor
    private func tap(_ element: XCUIElement, in app: XCUIApplication) {
        XCTAssertTrue(element.waitForExistence(timeout: 15), "Missing \(element)")
        for _ in 0..<8 where !element.isHittable { app.swipeUp() }
        element.tap()
    }

    /// Drags the content by `dy` points (down when positive) without a fling.
    @MainActor
    private func drag(_ app: XCUIApplication, by dy: CGFloat) {
        let window = app.windows.firstMatch
        let height = window.frame.height
        let start = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        // A scroll view takes the first ~10 pt of a drag before it moves.
        let end = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5 + (dy + (dy > 0 ? 10 : -10)) / height))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.4)
        Thread.sleep(forTimeInterval: 0.5)
    }

    /// One slow page down; a second frame only when the page moved (the
    /// section is taller than one screen).
    @MainActor
    private func captureScrolled(_ name: String, _ look: String, first: Data, in app: XCUIApplication) throws {
        app.swipeUp(velocity: .slow)
        Thread.sleep(forTimeInterval: 1.5)
        let png = XCUIScreen.main.screenshot().pngRepresentation
        guard png != first else { return }
        try capture("\(name)-2", look)
    }

    /// You › Health › the tile whose label starts with `tile`, then the
    /// screen at its top (the ring) and, if taller, one page down.
    @MainActor
    private func healthSection(_ tile: String, title: String, name: String) throws {
        for look in Self.looks {
            let app = launch(look)
            tap(app.tabBars.buttons["You"], in: app)
            tap(app.buttons["you.health"].firstMatch, in: app)
            tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", tile)).firstMatch, in: app)
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 10), "\(title) didn't open")
            Thread.sleep(forTimeInterval: 1)
            let first = try capture(name, look)
            try captureScrolled(name, look, first: first, in: app)
            app.terminate()
        }
    }

    @MainActor
    func test1Sleep() throws { try healthSection("Sleep", title: "Sleep", name: "sleep") }

    @MainActor
    func test2Heart() throws { try healthSection("Heart", title: "Heart", name: "heart") }

    @MainActor
    func test3Stress() throws { try healthSection("Stress", title: "Stress", name: "stress") }

    @MainActor
    func test4Body() throws { try healthSection("Body", title: "Body", name: "body") }

    /// The iOS-version comparison set (1.0.1, minimum iOS 18): Today, the Add
    /// sheet opened from the Add tab, and the paywall, dark only, into
    /// Redesign/Captures/compat-1114/ios<version>/.
    @MainActor
    func test6CompatSet() throws {
        let folder = Self.folder.deletingLastPathComponent()
            .appending(path: "compat-1114/ios\(UIDevice.current.systemVersion)")
        func save(_ name: String) throws {
            Thread.sleep(forTimeInterval: 1.5)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try XCUIScreen.main.screenshot().pngRepresentation.write(to: folder.appending(path: "\(name).png"))
        }
        let app = launch("dark")
        XCTAssertTrue(app.descendants(matching: .any)["today.dayWord"].waitForExistence(timeout: 15))
        try save("today")
        tap(app.tabBars.buttons["Add"], in: app)
        XCTAssertTrue(app.otherElements["add.types"].waitForExistence(timeout: 10), "The Add sheet")
        XCTAssertTrue(app.tabBars.buttons["Today"].isSelected, "Today stays selected under the sheet")
        try save("add")
        app.terminate()

        let paywall = launch("dark", ["-capturePaywall"])
        XCTAssertTrue(paywall.buttons["plus.subscribe"].waitForExistence(timeout: 15))
        try save("paywall")
    }

    /// Add › Photo › Meal with the plate in the viewfinder; the shutter;
    /// the estimate to review, top and scrolled to its Add button.
    @MainActor
    func test5MealPhoto() throws {
        let still = try XCTUnwrap(Bundle(for: Self.self).path(forResource: "marketing-meal", ofType: "jpg"), "The plate photo in the test bundle")
        for look in Self.looks {
            let app = launch(look, ["-cameraStill", still, "-photo.mode", "meal",
                                    "-add.lastType", "photo", "-add.lastTypeAt", Self.demoMoment])
            tap(app.tabBars.buttons["Add"], in: app)
            let shutter = app.buttons["photo.shutter"]
            XCTAssertTrue(shutter.waitForExistence(timeout: 15))
            XCTAssertTrue(app.staticTexts["Fit the whole plate in the frame."].waitForExistence(timeout: 5), "The meal hint")
            XCTAssertFalse(app.buttons["photo.sample"].exists, "No debug button in the frame")
            try capture("camera-scan", look)

            shutter.tap()
            let save = app.buttons["photo.save"]
            XCTAssertTrue(save.waitForExistence(timeout: 20), "The estimate to review")
            Thread.sleep(forTimeInterval: 1)
            try capture("camera-result", look)
            // To the end (the total above the Add button), then back by
            // one item's title, so no row is cut under the header.
            for _ in 0..<3 { app.swipeUp(velocity: .slow) }
            drag(app, by: 34)
            XCTAssertTrue(save.isHittable)
            try capture("camera-result-2", look)
            app.terminate()
        }
    }
}

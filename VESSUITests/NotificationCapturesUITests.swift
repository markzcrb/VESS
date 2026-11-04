import XCTest

/// Each reminder type as a banner on the Home Screen, built by the app
/// (DEBUG `-notificationDemo <kind>`), to Redesign/Captures/motion-fixes/after/.
/// The supplement reminder also shows Taken (long press), logs it, and a tap
/// on it opens You › Supplements.
final class NotificationCapturesUITests: XCTestCase {
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    override func setUpWithError() throws {
        continueAfterFailure = false
        #if !targetEnvironment(simulator)
        throw XCTSkip("Banners and captures need the simulator (a phone's Focus hides banners; captures go to the Mac)")
        #endif
    }

    private static let folder = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "Redesign/Captures/motion-fixes/after")

    @MainActor
    private func capture(_ name: String) throws {
        try FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
        try XCUIScreen.main.screenshot().pngRepresentation.write(to: Self.folder.appending(path: "\(name).png"))
    }

    /// Words from each kind's body, to find its banner.
    private static let snippets = [
        "supplement": "Omega-3", "supplementNoDose": "Time for your", "meal": "Nothing logged",
        "water": "glass of water", "habit": "Time for Stretch", "checkIn": "How did today go", "plus": "trial ends",
    ]

    /// Launches with one reminder of `kind` on its way, allows notifications
    /// if asked, goes to the Home Screen and waits for the banner (a busy
    /// simulator takes up to ~12 s to deliver it).
    @MainActor
    private func send(_ kind: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedSampleData", "-demoClock", "-appearance", "light", "-notificationDemo", kind]
        app.launch()
        let allow = springboard.alerts.buttons["Allow"]
        if allow.waitForExistence(timeout: 6) { allow.tap() }
        XCTAssertTrue(app.tabBars.buttons["Today"].waitForExistence(timeout: 15))
        XCUIDevice.shared.press(.home)
        let snippet = Self.snippets[kind] ?? kind
        let bannerText = springboard.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", snippet)).firstMatch
        XCTAssertTrue(bannerText.waitForExistence(timeout: 30), "No banner for \(kind)")
        banner = bannerText
        Thread.sleep(forTimeInterval: 0.6)
        return app
    }

    /// The last banner `send` found.
    private var banner: XCUIElement?

    @MainActor
    func testEachType() throws {
        for kind in ["supplementNoDose", "meal", "water", "habit", "checkIn", "plus"] {
            let app = send(kind)
            try capture("notification-\(kind)")
            app.terminate()
        }
    }

    @MainActor
    func testSupplementTaken() throws {
        let app = send("supplement")
        try capture("notification-supplement")
        // Long press: the reminder with Taken under it.
        banner?.press(forDuration: 1.2)
        let taken = springboard.buttons["Taken"]
        XCTAssertTrue(taken.waitForExistence(timeout: 5), "No Taken action")
        try capture("notification-supplement-taken-action")
        taken.tap()
        Thread.sleep(forTimeInterval: 1.5)
        // Logged without opening the app: Supplements shows it taken today.
        // The app's icon (not activate(), which lost the running app here).
        springboard.icons["UMEVA"].tap()
        app.tabBars.buttons["You"].tap()
        let row = app.buttons["Supplements"].firstMatch
        for _ in 0..<4 where !row.isHittable { app.swipeUp() }
        row.tap()
        // Omega-3 isn't taken in the sample day: only the Taken logged it.
        let state = app.staticTexts["supplements.state.Omega-3"]
        XCTAssertTrue(state.waitForExistence(timeout: 5), "No state for Omega-3")
        XCTAssertTrue(state.label.hasPrefix("Taken"), "Omega-3 is \(state.label)")
        XCTAssertEqual(app.buttons["supplements.taken.Omega-3"].value as? String, state.label)
        Thread.sleep(forTimeInterval: 1.5)
        try capture("notification-supplement-logged")
        app.terminate()
    }

    @MainActor
    func testTapOpensSupplements() throws {
        let app = send("supplement")
        banner?.tap()
        XCTAssertTrue(app.navigationBars["Supplements"].waitForExistence(timeout: 10), "The tap didn't open Supplements")
        Thread.sleep(forTimeInterval: 1)
        try capture("notification-supplement-tap-opens")
        app.terminate()
    }
}

import XCTest

/// The UMEVA+ paywall (`-capturePaywall`) with each plan chosen, light and
/// dark, to Redesign/Captures/pricing/paywall-<plan>-<look>.png. UI tests
/// launch without VESS.storekit, so prices and trials are the DEBUG
/// fallbacks (the same values).
final class PricingCapturesUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
        #if !targetEnvironment(simulator)
        throw XCTSkip("Captures are written to the Mac's repo folder: simulator only")
        #endif
    }

    private static let folder = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "Redesign/Captures/pricing")

    @MainActor
    private func capture(_ name: String) throws {
        Thread.sleep(forTimeInterval: 1.5)
        try FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
        try XCUIScreen.main.screenshot().pngRepresentation.write(to: Self.folder.appending(path: "\(name).png"))
    }

    @MainActor
    func testPaywall() throws {
        for look in ["light", "dark"] {
            let app = XCUIApplication()
            app.launchArguments = ["-uiTesting", "-seedSampleData", "-demoClock", "-appearance", look, "-capturePaywall"]
            app.launch()
            let subscribe = app.buttons["plus.subscribe"]
            XCTAssertTrue(subscribe.waitForExistence(timeout: 15))
            XCTAssertEqual(subscribe.label, "Start free trial")
            let disclosure = app.staticTexts["plus.disclosure"]
            XCTAssertTrue(disclosure.label.hasPrefix("Billed yearly after the trial."), disclosure.label)
            try capture("paywall-annual-\(look)")
            app.buttons["plus.plan.monthly"].tap()
            XCTAssertTrue(disclosure.label.hasPrefix("Billed monthly after the trial."), disclosure.label)
            try capture("paywall-monthly-\(look)")
            app.terminate()
        }
    }

    /// After a used trial: no trial line, and the button names the price
    /// and period ("Subscribe for 49,99 €/year").
    @MainActor
    func testPaywallTrialUsed() throws {
        for look in ["light", "dark"] {
            let app = XCUIApplication()
            app.launchArguments = ["-uiTesting", "-seedSampleData", "-demoClock", "-appearance", look, "-capturePaywall", "-plusTrialUsed"]
            app.launch()
            let subscribe = app.buttons["plus.subscribe"]
            XCTAssertTrue(subscribe.waitForExistence(timeout: 15))
            let annual = NSPredicate(format: "label BEGINSWITH 'Subscribe for ' AND label ENDSWITH '/year'")
            wait(for: [expectation(for: annual, evaluatedWith: subscribe)], timeout: 10)
            XCTAssertTrue(app.staticTexts["plus.disclosure"].label.hasPrefix("Billed yearly."))
            try capture("paywall-trial-used-annual-\(look)")
            app.buttons["plus.plan.monthly"].tap()
            let monthly = NSPredicate(format: "label BEGINSWITH 'Subscribe for ' AND label ENDSWITH '/month'")
            wait(for: [expectation(for: monthly, evaluatedWith: subscribe)], timeout: 10)
            try capture("paywall-trial-used-monthly-\(look)")
            app.terminate()
        }
    }
}

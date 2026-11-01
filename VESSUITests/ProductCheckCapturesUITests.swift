import XCTest

/// Before/after captures of the product check (C01 peek, C02) in dark,
/// light and AX5, written to Redesign/Captures/product-check-ui/<phase>/.
/// The phase comes from /tmp/umeva-capture-phase (for example "before"),
/// else "after". Simulator only; demo data.
final class ProductCheckCapturesUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
        #if !targetEnvironment(simulator)
        throw XCTSkip("Captures are taken on the simulator")
        #endif
    }

    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "Redesign/Captures/product-check-ui")

    private static var phase: String {
        let text = (try? String(contentsOfFile: "/tmp/umeva-capture-phase", encoding: .utf8)) ?? ""
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "after" : trimmed
    }

    private static let looks: [(name: String, arguments: [String])] = [
        ("dark", ["-appearance", "dark"]),
        ("light", ["-appearance", "light"]),
        ("ax5", ["-appearance", "dark", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]),
    ]

    @MainActor
    private func scan(_ extra: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedSampleData", "-demoBarcode",
                               "-add.lastType", "photo", "-add.lastTypeAt", String(Date().timeIntervalSince1970),
                               "-photo.mode", "barcode"] + extra
        app.launch()
        tap(app.tabBars.buttons["Add"], in: app)
        tap(app.buttons["photo.sampleBarcode"], in: app)
        XCTAssertTrue(app.buttons["productCheck.details"].waitForExistence(timeout: 10))
        return app
    }

    @MainActor
    private func tap(_ element: XCUIElement, in app: XCUIApplication) {
        XCTAssertTrue(element.waitForExistence(timeout: 15), "Missing \(element)")
        for _ in 0..<10 where !element.isHittable { app.swipeUp() }
        element.tap()
    }

    @MainActor
    private func capture(_ name: String) throws {
        Thread.sleep(forTimeInterval: 1.2)
        let screenshot = XCUIScreen.main.screenshot()
        let directory = Self.root.appending(path: Self.phase)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try screenshot.pngRepresentation.write(to: directory.appending(path: "\(name).png"))
    }

    /// The peek, then C02 page by page.
    @MainActor
    private func walk(_ product: String, _ look: (name: String, arguments: [String]), pages: Int) throws {
        let app = scan(look.arguments + (product == "drink" ? ["-demoBarcodeDrink"] : []))
        try capture("\(product)-\(look.name)-peek")
        tap(app.buttons["productCheck.details"], in: app)
        XCTAssertTrue(app.buttons["productCheck.howCalculated"].waitForExistence(timeout: 5))
        for page in 1...pages {
            try capture("\(product)-\(look.name)-c02-\(page)")
            app.swipeUp(velocity: .slow)
        }
    }

    @MainActor
    func testCaptureCereal() throws {
        for look in Self.looks {
            try walk("cereal", look, pages: look.name == "ax5" ? 8 : 4)
        }
    }

    @MainActor
    func testCaptureDrink() throws {
        for look in Self.looks {
            try walk("drink", look, pages: look.name == "ax5" ? 8 : 4)
        }
    }
}

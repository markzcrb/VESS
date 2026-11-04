import XCTest

/// Plan's header, week strip and month grid at three text sizes (Default,
/// xxxLarge, AX3), light and dark, to
/// Redesign/Captures/motion-fixes/<phase>/plan-<device>-<size>-<view>-<look>.png
/// (the phase is /tmp/umeva-motion-phase, else "after").
final class PlanLayoutCapturesUITests: XCTestCase {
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

    /// The content size categories, by the name in the file.
    private static let sizes: [(name: String, category: String?)] = [
        ("default", nil),
        ("xxxl", "UICTContentSizeCategoryXXXL"),
        ("ax3", "UICTContentSizeCategoryAccessibilityXL"),
    ]

    @MainActor
    private func capture(_ name: String) throws {
        Thread.sleep(forTimeInterval: 1.5)
        try FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
        try XCUIScreen.main.screenshot().pngRepresentation.write(to: Self.folder.appending(path: "\(name).png"))
    }

    @MainActor
    func testPlanHeaderSizes() throws {
        let device = UIDeviceName.short
        for size in Self.sizes {
            for look in ["light", "dark"] {
                let app = XCUIApplication()
                app.launchArguments = ["-uiTesting", "-seedSampleData", "-demoClock", "-appearance", look]
                if let category = size.category {
                    app.launchArguments += ["-UIPreferredContentSizeCategoryName", category]
                }
                app.launch()
                let plan = app.tabBars.buttons["Plan"]
                XCTAssertTrue(plan.waitForExistence(timeout: 15))
                plan.tap()
                let title = app.buttons["plan.title"]
                XCTAssertTrue(title.waitForExistence(timeout: 10))
                try capture("plan-\(device)-\(size.name)-week-\(look)")
                title.tap()
                try capture("plan-\(device)-\(size.name)-month-\(look)")
                app.terminate()
            }
        }
    }
}

/// "se" or "17pro", from the simulator's model, for the file names.
private enum UIDeviceName {
    static var short: String {
        let model = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] ?? ""
        return model.hasPrefix("iPhone14,6") ? "se" : "17pro"
    }
}

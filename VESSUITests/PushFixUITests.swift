import XCTest

/// Pushes inside sheets: the header must not move during or after a push.
/// `testPushesForRecording` drives the pushes while the simulator is
/// recorded from outside; `testHeaderStaysPut` measures the header.
final class PushFixUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
        #if !targetEnvironment(simulator)
        throw XCTSkip("Reads the app's header trace from the Mac's /tmp and writes captures: simulator only")
        #endif
    }

    private var now: String { String(Date().timeIntervalSince1970) }

    @MainActor
    private func launch(type: String, look: String = "light", extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedSampleData", "-appearance", look,
                               "-add.lastType", type, "-add.lastTypeAt", now]
            // Food needs the demo clock, so the sample day's recent foods
            // exist at any hour (it opens on Food then).
            + (type == "food" ? ["-demoClock"] : []) + extra
        app.launch()
        app.tabBars.buttons["Add"].tap()
        return app
    }

    /// ‹ in the sheet header, or the system back button before the fix.
    @MainActor
    private func back(_ app: XCUIApplication) {
        for id in ["sheet.back", "customDrink.back"] {
            let button = app.buttons[id]
            if button.exists && button.isHittable {
                button.tap()
                return
            }
        }
        app.navigationBars.buttons.firstMatch.tap()
    }

    /// The next tile to the right of the centred one in the Add carousel.
    @MainActor
    private func tapNextType(_ app: XCUIApplication) {
        // The carousel is one adjustable element; its tiles sit one 74 pt
        // slot apart under the header, the selected one at the centre.
        let window = app.windows.firstMatch
        let origin = window.coordinate(withNormalizedOffset: .zero)
        origin.withOffset(CGVector(dx: window.frame.midX + 74, dy: 163)).tap()
    }

    /// The ‹ of the screen on top (covered screens keep theirs in the tree).
    @MainActor
    private func tapVisibleBack(_ app: XCUIApplication) {
        let backs = app.buttons.matching(identifier: "sheet.back")
        for index in 0..<backs.count where backs.element(boundBy: index).isHittable {
            backs.element(boundBy: index).tap()
            return
        }
        XCTFail("No visible back button")
    }

    /// Food pushes, then Drink's pushes in the same sheet: the stack must
    /// survive the mix (a crash here once came from the two kinds of push).
    @MainActor
    func testFoodThenDrinkPushes() throws {
        let app = launch(type: "food")
        XCTAssertTrue(app.buttons["foodSearch.createFood"].waitForExistence(timeout: 15))
        app.buttons["foodSearch.createFood"].tap()
        XCTAssertTrue(app.buttons["sheet.back"].waitForExistence(timeout: 5))
        app.buttons["sheet.back"].tap()
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'foodRow.'")).firstMatch.tap()
        XCTAssertTrue(app.buttons["sheet.back"].waitForExistence(timeout: 5))
        app.buttons["sheet.back"].tap()
        XCTAssertTrue(app.buttons["foodSearch.createFood"].waitForExistence(timeout: 5))

        tapNextType(app)
        XCTAssertTrue(app.buttons["addDrink.more"].waitForExistence(timeout: 10))
        app.buttons["addDrink.more"].tap()
        let new = app.buttons["addDrink.new"]
        XCTAssertTrue(new.waitForExistence(timeout: 5))
        for _ in 0..<6 where !new.isHittable { app.swipeUp() }
        new.tap()
        XCTAssertTrue(app.buttons["customDrink.save"].waitForExistence(timeout: 5) || app.buttons["addDrink.submit"].waitForExistence(timeout: 5))
        tapVisibleBack(app)
        XCTAssertTrue(new.waitForExistence(timeout: 5))
        tapVisibleBack(app)
        XCTAssertTrue(app.buttons["addDrink.more"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.state, .runningForeground)
    }

    /// Waits until `element`'s frame stops changing, and returns it.
    @MainActor
    private func settledFrame(_ element: XCUIElement) -> CGRect {
        var last = element.frame
        for _ in 0..<40 {
            Thread.sleep(forTimeInterval: 0.25)
            let now = element.frame
            if now == last { return now }
            last = now
        }
        return last
    }

    private static let tracePath = "/tmp/vess-header-trace.txt"

    /// Every top edge each sheet header reported, by title, in order.
    private func headerTrace() -> [(title: String, y: Double)] {
        let text = (try? String(contentsOfFile: Self.tracePath, encoding: .utf8)) ?? ""
        return text.split(separator: "\n").compactMap { line in
            let parts = line.split(separator: "\t")
            guard parts.count == 2, let y = Double(parts[1]) else { return nil }
            return (String(parts[0]), y)
        }
    }

    @MainActor
    private func pushAndBack(_ app: XCUIApplication, _ push: () -> Void) {
        push()
        let back = app.buttons["sheet.back"]
        XCTAssertTrue(back.waitForExistence(timeout: 10))
        _ = settledFrame(back)
        tapVisibleBack(app)
        Thread.sleep(forTimeInterval: 1.5)
    }

    /// The header row stays at the root's height on the root, during each
    /// push and after it: the app logs every header's top edge on every
    /// layout pass (`-headerTrace`), so a move at any moment shows up.
    @MainActor
    func testHeaderStaysPut() throws {
        try? FileManager.default.removeItem(atPath: Self.tracePath)
        var app = launch(type: "food", extra: ["-headerTrace"])
        XCTAssertTrue(app.buttons["foodSearch.createFood"].waitForExistence(timeout: 15))
        _ = settledFrame(app.buttons["sheet.close"])
        pushAndBack(app) { app.buttons["foodSearch.createFood"].tap() }
        pushAndBack(app) { app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'foodRow.'")).firstMatch.tap() }
        app.terminate()

        app = launch(type: "drink", extra: ["-headerTrace"])
        XCTAssertTrue(app.buttons["addDrink.more"].waitForExistence(timeout: 15))
        _ = settledFrame(app.buttons["sheet.close"])
        app.buttons["addDrink.more"].tap()
        let new = app.buttons["addDrink.new"]
        XCTAssertTrue(new.waitForExistence(timeout: 5))
        for _ in 0..<6 where !new.isHittable { app.swipeUp() }
        new.tap()
        XCTAssertTrue(app.buttons["customDrink.save"].waitForExistence(timeout: 5) || app.buttons["addDrink.submit"].waitForExistence(timeout: 5))
        _ = settledFrame(app.buttons.matching(identifier: "sheet.back").firstMatch)
        tapVisibleBack(app)
        XCTAssertTrue(new.waitForExistence(timeout: 5))
        tapVisibleBack(app)
        Thread.sleep(forTimeInterval: 1.5)

        let trace = headerTrace()
        // The root's settled header ("ADD"): its last reported top edge.
        let rootY = try XCTUnwrap(trace.last { $0.title.uppercased() == "ADD" }?.y)
        let byTitle = Dictionary(grouping: trace, by: \.title)
        for title in ["CREATE A FOOD", "FOOD", "DRINKS", "CUSTOM AMOUNT"] {
            // A pushed screen is laid out once outside the window before
            // it slides in, and a covered one reports 0: those layouts are
            // never on screen, so only the ones inside the window count.
            let ys = (byTitle.first { $0.key.uppercased() == title }?.value.map(\.y) ?? []).filter { $0 > 0 }
            XCTAssertFalse(ys.isEmpty, "\(title): no header logged")
            print("HEADER \(title): root \(rootY), logged \(Set(ys).sorted())")
            for y in ys { XCTAssertEqual(y, rootY, accuracy: 0.5, "\(title) header at \(y), root at \(rootY)") }
        }
    }

    /// Swipe back from the left edge with the system bar hidden: a full
    /// swipe goes back, a half swipe let go slowly stays.
    @MainActor
    func testSwipeBack() throws {
        let app = launch(type: "food")
        XCTAssertTrue(app.buttons["foodSearch.createFood"].waitForExistence(timeout: 15))
        let rootY = settledFrame(app.buttons["sheet.close"]).minY
        app.buttons["foodSearch.createFood"].tap()
        let back = app.buttons["sheet.back"]
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        _ = settledFrame(back)
        let window = app.windows.firstMatch
        let edge = window.coordinate(withNormalizedOffset: CGVector(dx: 0.005, dy: 0.5))

        // Half way, held, then let go: it settles back on Create a food.
        edge.press(forDuration: 0.1, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.5)),
                   withVelocity: .slow, thenHoldForDuration: 0.6)
        XCTAssertEqual(settledFrame(back).minY, rootY, accuracy: 0.5)
        XCTAssertTrue(back.isHittable, "A half swipe went back")

        // All the way: back on Food.
        edge.press(forDuration: 0.1, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)),
                   withVelocity: .slow, thenHoldForDuration: 0.1)
        XCTAssertTrue(app.buttons["foodSearch.createFood"].waitForExistence(timeout: 5))
        _ = settledFrame(app.buttons["sheet.close"])
        XCTAssertFalse(back.exists && back.isHittable, "The swipe didn't go back")
        XCTAssertEqual(app.buttons["sheet.close"].frame.minY, rootY, accuracy: 0.5)
    }

    /// Captures pushed screens scrolled under their header (the bar material
    /// and hairline appear) in light and dark, to Redesign/Captures/push-fix.
    @MainActor
    func testCaptureScrolledHeaders() throws {
        let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Redesign/Captures/push-fix")
        for look in ["light", "dark"] {
            var app = launch(type: "food", look: look)
            XCTAssertTrue(app.buttons["foodSearch.createFood"].waitForExistence(timeout: 15))
            app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'foodRow.'")).firstMatch.tap()
            XCTAssertTrue(app.buttons["sheet.back"].waitForExistence(timeout: 5))
            app.swipeUp(velocity: .slow)
            Thread.sleep(forTimeInterval: 1)
            try XCUIScreen.main.screenshot().pngRepresentation.write(to: directory.appending(path: "scrolled-food-\(look).png"))

            app = launch(type: "drink", look: look)
            XCTAssertTrue(app.buttons["addDrink.more"].waitForExistence(timeout: 15))
            app.buttons["addDrink.more"].tap()
            XCTAssertTrue(app.buttons["sheet.back"].waitForExistence(timeout: 5))
            app.swipeUp(velocity: .slow)
            Thread.sleep(forTimeInterval: 1)
            try XCUIScreen.main.screenshot().pngRepresentation.write(to: directory.appending(path: "scrolled-drinks-\(look).png"))
        }
    }

    @MainActor
    func testPushesForRecording() throws {
        var app = launch(type: "food")
        XCTAssertTrue(app.buttons["foodSearch.createFood"].waitForExistence(timeout: 15))
        Thread.sleep(forTimeInterval: 2)
        app.buttons["foodSearch.createFood"].tap()
        Thread.sleep(forTimeInterval: 1.5)
        back(app)
        Thread.sleep(forTimeInterval: 1.5)
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'foodRow.'")).firstMatch.tap()
        Thread.sleep(forTimeInterval: 1.5)
        back(app)
        Thread.sleep(forTimeInterval: 1.5)

        app = launch(type: "drink")
        XCTAssertTrue(app.buttons["addDrink.more"].waitForExistence(timeout: 15))
        Thread.sleep(forTimeInterval: 1.5)
        app.buttons["addDrink.more"].tap()
        Thread.sleep(forTimeInterval: 1.5)
        let new = app.buttons["addDrink.new"]
        for _ in 0..<6 where !new.isHittable { app.swipeUp() }
        Thread.sleep(forTimeInterval: 0.8)
        new.tap()
        Thread.sleep(forTimeInterval: 1.5)
        back(app)
        Thread.sleep(forTimeInterval: 1.5)
        back(app)
        Thread.sleep(forTimeInterval: 1.5)
    }
}

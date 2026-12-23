import XCTest

/// The umeva.app screenshots: every main feature in light and dark, as
/// Redesign/Captures/site/<name>-<light|dark>.png, at the iPhone 17 Pro's
/// native 1206 × 2622 (other sizes skip). Demo data only: `-siteCaptures`
/// (the fictional persona Alex, see SiteCaptures.swift) on top of the
/// sample data, the demo clock and the AI mock's fixed answers.
///
/// Run on the "iPhone 17 Pro (site)" simulator with the status bar set:
///
///     xcrun simctl status_bar <udid> override --time 9:41 --batteryState charged \
///       --batteryLevel 100 --cellularMode active --cellularBars 4 --wifiBars 3 --operatorName ""
final class SiteCapturesUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
        #if !targetEnvironment(simulator)
        throw XCTSkip("Site captures are taken on the simulator")
        #endif
        let image = XCUIScreen.main.screenshot().image
        let size = image.size
        let scale = image.scale
        guard size.width * scale == 1206, size.height * scale == 2622 else {
            throw XCTSkip("Site captures are 1206 × 2622 (iPhone 17 Pro); this screen is \(size.width * scale) × \(size.height * scale)")
        }
    }

    private static let folder = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "Redesign/Captures/site")
    private static let looks = ["light", "dark"]

    /// The demo clock's moment (AppClock.demoMoment), for "the type used
    /// within the last hour" when Add should open on a type.
    private static var demoMoment: String {
        let date = Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: 6, hour: 18, minute: 40)) ?? .now
        return String(date.timeIntervalSince1970)
    }

    @MainActor
    private func launch(_ look: String, _ extra: [String] = [], addType: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedSampleData", "-demoClock", "-siteCaptures",
                               "-aiMock", "-aiConsentGranted", "-aiMockScenario", "site",
                               "-appearance", look]
            + (addType.map { ["-add.lastType", $0, "-add.lastTypeAt", Self.demoMoment] } ?? ["-add.lastTypeAt", "0"])
            + extra
        app.launch()
        return app
    }

    /// Lets animations settle, then saves the screen as it is.
    @MainActor
    private func capture(_ name: String, _ look: String) throws {
        Thread.sleep(forTimeInterval: 1.5)
        let screenshot = XCUIScreen.main.screenshot()
        try FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
        try screenshot.pngRepresentation.write(to: Self.folder.appending(path: "\(name)-\(look).png"))
    }

    @MainActor
    private func tap(_ element: XCUIElement, in app: XCUIApplication) {
        XCTAssertTrue(element.waitForExistence(timeout: 15), "Missing \(element)")
        for _ in 0..<8 where !element.isHittable { app.swipeUp() }
        element.tap()
    }

    /// A ring further along Today's row: swipes the row until it shows.
    @MainActor
    private func tapRing(_ id: String, in app: XCUIApplication) {
        let ring = app.buttons[id].firstMatch
        let first = app.buttons["today.ring.fuel"].firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 15))
        // Drag along the row's own height, so it works once the first rings
        // have scrolled away.
        let window = app.windows.firstMatch
        let rowY = first.frame.midY / window.frame.height
        for _ in 0..<5 where !(ring.exists && ring.isHittable) {
            window.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: rowY))
                .press(forDuration: 0.05, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: rowY)))
        }
        ring.tap()
    }

    /// Drags the content by `dy` points (down when positive) without a
    /// fling: pressed, moved slowly, held before letting go.
    @MainActor
    private func drag(_ app: XCUIApplication, by dy: CGFloat) {
        let window = app.windows.firstMatch
        let height = window.frame.height
        let start = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        // A scroll view takes the first ~10 pt of a drag before it moves.
        let slop: CGFloat = dy > 0 ? 10 : -10
        let end = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5 + (dy + slop) / height))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.4)
        Thread.sleep(forTimeInterval: 0.5)
    }

    /// Visible text or buttons crossing `line` (the screen's bottom, or the top of the
    /// tab bar or a bottom button bar): a row cut in half there.
    @MainActor
    private func cut(_ app: XCUIApplication, at line: CGFloat, in root: XCUIElement? = nil) -> [CGRect] {
        // Text, and buttons for tiles whose text is still below the line.
        // Not "hittable": a row cut at the edge has its centre off screen.
        let scope: XCUIElement = root ?? app
        return (scope.staticTexts.allElementsBoundByIndex + scope.buttons.allElementsBoundByIndex).compactMap { text -> CGRect? in
            let frame = text.frame
            guard frame.height > 0, frame.minY < line - 1, frame.maxY > line + 1 else { return nil }
            return frame
        }
    }

    /// Moves the content until no row is cut at `line`: first down, so the
    /// cut row goes below it; if the content is at its top and can't move
    /// down, up, so the row shows whole.
    @MainActor
    private func settleBottom(_ app: XCUIApplication, line: CGFloat? = nil, in root: XCUIElement? = nil, allowsUp: Bool = true) {
        let line = line ?? app.windows.firstMatch.frame.height
        for _ in 0..<5 {
            let rows = cut(app, at: line, in: root)
            guard let top = rows.map(\.minY).min(), let bottom = rows.map(\.maxY).max() else { return }
            drag(app, by: line - top + 8)
            let after = cut(app, at: line, in: root)
            if after.isEmpty { return }
            if allowsUp, after.map(\.minY).min() == top { drag(app, by: -(bottom - line + 10)) }
        }
    }

    /// The top of the tab bar, where content goes under it.
    @MainActor
    private func tabBarLine(_ app: XCUIApplication) -> CGFloat {
        let bar = app.tabBars.firstMatch
        return bar.exists ? bar.frame.minY : app.windows.firstMatch.frame.height
    }

    @MainActor
    private func each(_ body: (String) throws -> Void) rethrows {
        for look in Self.looks { try body(look) }
    }

    // MARK: Today and its explanations

    @MainActor
    func test01Today() throws {
        try each { look in
            let app = launch(look)
            XCTAssertTrue(app.descendants(matching: .any)["today.dayWord"].waitForExistence(timeout: 20))
            // Today stays at its top: its rows run under the floating tab
            // bar by design, and scrolling would put the date under the clock.
            try capture("today", look)
        }
    }

    @MainActor
    func test02Fuel() throws {
        try each { look in
            let app = launch(look)
            tap(app.buttons["today.fuel"].firstMatch, in: app)
            Thread.sleep(forTimeInterval: 1)
            settleBottom(app)
            try capture("fuel", look)
        }
    }

    @MainActor
    func test03Energy() throws {
        try each { look in
            let app = launch(look)
            tap(app.buttons["today.ring.energy"].firstMatch, in: app)
            Thread.sleep(forTimeInterval: 1)
            // The day's chart whole, its hour labels included (the chart's
            // labels aren't text elements, so place it by its header).
            let through = app.staticTexts.matching(NSPredicate(format: "label ==[c] 'Through the day'")).firstMatch
            if through.exists { drag(app, by: app.windows.firstMatch.frame.height - 300 - through.frame.minY) }
            settleBottom(app)
            try capture("energy", look)
        }
    }

    // MARK: Photo, menu, barcode

    @MainActor
    func test04Snap() throws {
        try each { look in
            let app = launch(look, addType: "photo")
            tap(app.tabBars.buttons["Add"], in: app)
            tap(app.buttons["photo.sample"], in: app)
            let save = app.buttons["photo.save"]
            XCTAssertTrue(save.waitForExistence(timeout: 15), "The estimate, before confirming")
            Thread.sleep(forTimeInterval: 1)
            // To the end of the list: its last item then sits whole above
            // the Add bar, so nothing is cut at the bottom edge.
            for _ in 0..<2 { app.swipeUp(velocity: .slow) }
            try capture("snap", look)
        }
    }

    @MainActor
    func test05Menu() throws {
        try each { look in
            let app = launch(look, ["-photo.mode", "menu"], addType: "photo")
            tap(app.tabBars.buttons["Add"], in: app)
            tap(app.buttons["photo.sample"], in: app)
            XCTAssertTrue(app.staticTexts["Moules marinières"].waitForExistence(timeout: 15), "The menu's dishes")
            try capture("menu", look)
        }
    }

    @MainActor
    func test06CheckPeek() throws {
        try each { look in
            let app = launch(look, ["-demoBarcode", "-photo.mode", "barcode"], addType: "photo")
            tap(app.tabBars.buttons["Add"], in: app)
            tap(app.buttons["photo.sampleBarcode"], in: app)
            XCTAssertTrue(app.buttons["productCheck.details"].waitForExistence(timeout: 15))
            try capture("check-peek", look)
        }
    }

    @MainActor
    func test07CheckDetail() throws {
        try each { look in
            let app = launch(look, ["-demoBarcode", "-photo.mode", "barcode"], addType: "photo")
            tap(app.tabBars.buttons["Add"], in: app)
            tap(app.buttons["photo.sampleBarcode"], in: app)
            tap(app.buttons["productCheck.details"], in: app)
            XCTAssertTrue(app.buttons["productCheck.howCalculated"].waitForExistence(timeout: 10))
            try capture("check-detail", look)
        }
    }

    // MARK: Coach

    @MainActor
    func test08Coach() throws {
        try each { look in
            let app = launch(look)
            tap(app.buttons["Coach"], in: app)
            let input = app.textFields["coach.input"].exists ? app.textFields["coach.input"] : app.textViews["coach.input"]
            XCTAssertTrue(input.waitForExistence(timeout: 15))
            input.tap()
            input.typeText("How is my protein today?")
            tap(app.buttons["coach.send"], in: app)
            XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'of your 140 g'")).firstMatch.waitForExistence(timeout: 15))
            if app.buttons["keyboard.done"].exists { app.buttons["keyboard.done"].tap() }
            // The question at the top, then the answer's first lines and its
            // protein chart: drag back down in small steps until the question shows.
            // The user's bubble is one accessibility element, "You: …". Its
            // frame, not isHittable: during the turn's fade-in the bubble has
            // no activation point yet and isHittable fails instead of waiting.
            let question = app.descendants(matching: .any)["You: How is my protein today?"].firstMatch
            let window = app.windows.firstMatch
            for _ in 0..<12 where !(question.exists && question.frame.minY > window.frame.height * 0.14
                                    && question.frame.maxY < window.frame.maxY) {
                window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35))
                    .press(forDuration: 0.05, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.47)))
            }
            try capture("coach", look)
        }
    }

    // MARK: Drinks

    @MainActor
    func test09Drinks() throws {
        try each { look in
            let app = launch(look, addType: "drink")
            tap(app.tabBars.buttons["Add"], in: app)
            XCTAssertTrue(app.buttons["addDrink.size.250"].waitForExistence(timeout: 15) || app.buttons["addDrink.custom"].waitForExistence(timeout: 5))
            try capture("drinks", look)
        }
    }

    @MainActor
    func test10Caffeine() throws {
        try each { look in
            let app = launch(look, addType: "drink")
            tap(app.tabBars.buttons["Add"], in: app)
            tap(app.buttons["addDrink.today"], in: app)
            tap(app.buttons["Caffeine today"], in: app)
            let section = app.descendants(matching: .any).matching(NSPredicate(format: "label ==[c] 'In your system'")).firstMatch
            XCTAssertTrue(section.waitForExistence(timeout: 10))
            // The bottom edge in the gap between two rows of drink tiles,
            // measured from the tiles and corrected, so no row is cut.
            let height = app.windows.firstMatch.frame.height
            for _ in 0..<3 {
                let tiles = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'caffeine.log.'")).allElementsBoundByIndex.map(\.frame)
                let rows = Dictionary(grouping: tiles, by: { ($0.minY / 4).rounded() }).values
                    .map { (top: $0.map(\.minY).min() ?? 0, bottom: $0.map(\.maxY).max() ?? 0) }
                    .sorted { $0.top < $1.top }
                guard let cut = rows.first(where: { $0.top < height && $0.bottom > height }) else { break }
                // The grid is lazy (rows below the edge don't exist yet), so
                // the gap between rows is the one between a row's two tiles.
                let row = tiles.filter { abs($0.minY - cut.top) < 4 }.sorted { $0.minX < $1.minX }
                let gap = row.count == 2 ? row[1].minX - row[0].maxX : 12
                drag(app, by: -(cut.bottom + gap / 2 - height))
            }
            try capture("caffeine", look)
        }
    }

    // MARK: A pattern (Sleep: late dinners)

    @MainActor
    func test11Insights() throws {
        try each { look in
            let app = launch(look)
            // You › Health › Sleep (no Sleep ring on Today by default).
            tap(app.tabBars.buttons["You"], in: app)
            tap(app.buttons["you.health"].firstMatch, in: app)
            tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Sleep'")).firstMatch, in: app)
            let card = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'of falling asleep'")).firstMatch
            for _ in 0..<4 where !card.exists { app.swipeUp(velocity: .slow) }
            XCTAssertTrue(card.waitForExistence(timeout: 5), "The late-dinner pattern")
            for _ in 0..<8 where !card.isHittable { app.swipeUp(velocity: .slow) }
            try capture("insights", look)
        }
    }

    // MARK: Plan

    @MainActor
    func test12Chef() throws {
        try each { look in
            let app = launch(look)
            tap(app.tabBars.buttons["Plan"], in: app)
            tap(app.buttons["Recipes"].firstMatch, in: app)
            tap(app.buttons["tabs.chef"], in: app)
            tap(app.buttons["chef.create"], in: app)
            tap(app.buttons["create.go"], in: app)
            XCTAssertTrue(app.buttons["draft.save"].waitForExistence(timeout: 15))
            try capture("chef", look)
        }
    }

    @MainActor
    func test13Plan() throws {
        try each { look in
            let app = launch(look)
            tap(app.tabBars.buttons["Plan"], in: app)
            XCTAssertTrue(app.buttons["Week"].firstMatch.waitForExistence(timeout: 15))
            Thread.sleep(forTimeInterval: 1)
            settleBottom(app, line: tabBarLine(app))
            try capture("plan", look)
        }
    }

    @MainActor
    func test14Grocery() throws {
        try each { look in
            let app = launch(look)
            tap(app.tabBars.buttons["Plan"], in: app)
            tap(app.buttons["Grocery"].firstMatch, in: app)
            Thread.sleep(forTimeInterval: 1)
            settleBottom(app, line: tabBarLine(app))
            try capture("grocery", look)
        }
    }

    @MainActor
    func test15Pantry() throws {
        try each { look in
            let app = launch(look)
            tap(app.tabBars.buttons["Plan"], in: app)
            tap(app.buttons["plan.pantry"].firstMatch, in: app)
            Thread.sleep(forTimeInterval: 1)
            settleBottom(app)
            try capture("pantry", look)
        }
    }

    // MARK: You

    @MainActor
    func test16Sober() throws {
        try each { look in
            let app = launch(look)
            tap(app.tabBars.buttons["You"], in: app)
            tap(app.buttons["Sober"].firstMatch, in: app)
            XCTAssertTrue(app.descendants(matching: .any)["sober.ring"].waitForExistence(timeout: 15))
            try capture("sober", look)
        }
    }

    @MainActor
    func test17Habits() throws {
        try each { look in
            let app = launch(look, ["-habitsDemo"])
            tap(app.tabBars.buttons["You"], in: app)
            tap(app.buttons["Habits"].firstMatch, in: app)
            try capture("habits", look)
        }
    }

    @MainActor
    func test18Activity() throws {
        try each { look in
            let app = launch(look)
            tapRing("today.ring.steps", in: app)
            try capture("activity", look)
        }
    }

    @MainActor
    func test21Health() throws {
        try each { look in
            let app = launch(look)
            tap(app.tabBars.buttons["You"], in: app)
            tap(app.buttons["you.health"].firstMatch, in: app)
            XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Sleep'")).firstMatch.waitForExistence(timeout: 15))
            Thread.sleep(forTimeInterval: 1)
            settleBottom(app)
            try capture("health", look)
        }
    }

    // MARK: First launch and UMEVA+

    @MainActor
    func test19Onboarding() throws {
        try each { look in
            let app = XCUIApplication()
            app.launchArguments = ["-uiTesting", "-appearance", look]
            app.launch()
            XCTAssertTrue(app.buttons["onboarding.getStarted"].waitForExistence(timeout: 20))
            try capture("onboarding", look)
        }
    }

    @MainActor
    func test20Plus() throws {
        try each { look in
            let app = launch(look, ["-capturePaywall"])
            let subscribe = app.buttons["plus.subscribe"]
            XCTAssertTrue(subscribe.waitForExistence(timeout: 20))
            // The trial's three steps whole above the subscribe bar, so no
            // row is cut at its edge.
            let last = app.staticTexts["Day 7"].firstMatch
            let window = app.windows.firstMatch
            for _ in 0..<10 where !(last.exists && last.frame.maxY + 40 < subscribe.frame.minY) {
                window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))
                    .press(forDuration: 0.05, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.52)))
            }
            try capture("plus", look)
        }
    }
}

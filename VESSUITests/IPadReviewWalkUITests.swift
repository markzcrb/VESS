import XCTest

/// App Review runs the iPhone-only app on an iPad in compatibility mode.
/// This walks the reviewer's path there (fresh install, signed out, then a
/// signed-in mock pass for consent and Delete account), in portrait and
/// landscape, light and dark, and writes a PNG per step to
/// Redesign/Captures/review-ipad-1125/<device>/<orientation>-<look>/.
/// Each step has a time limit, so a hang fails instead of waiting forever.
/// Simulator only; not a regular test (run it by hand before a submission).
final class IPadReviewWalkUITests: XCTestCase {
    private static let stepLimit: TimeInterval = 60

    private var folder: URL!
    private var index = 0

    override func setUpWithError() throws {
        #if !targetEnvironment(simulator)
        throw XCTSkip("Captures are taken on the simulator")
        #endif
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "iPad only")
        // One problem shouldn't hide the rest of the walk.
        continueAfterFailure = true
    }

    override func tearDown() {
        XCUIDevice.shared.orientation = .portrait
        super.tearDown()
    }

    @MainActor func testWalkPortraitLight() throws { try walk(landscape: false, look: "light") }
    @MainActor func testWalkPortraitDark() throws { try walk(landscape: false, look: "dark") }
    @MainActor func testWalkLandscapeLight() throws { try walk(landscape: true, look: "light") }
    @MainActor func testWalkLandscapeDark() throws { try walk(landscape: true, look: "dark") }

    /// The real Apple Health sheet once, without the stub.
    @MainActor
    func testRealHealthSheet() throws {
        try prepare("health-sheet")
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-add.lastTypeAt", "0", "-appearance", "light"]
        app.launch()
        onboardingToHealth(app)
        step("health continue") { tap(app.buttons["onboarding.continue"]) }
        // The system sheet is drawn in the app's process.
        sleep(4)
        shot("health-system-sheet")
        step("health sheet closes") {
            for label in ["Don’t Allow", "Don't Allow", "Allow", "Turn On All"] where app.buttons[label].exists {
                app.buttons[label].firstMatch.tap()
                break
            }
            XCTAssertTrue(app.buttons["allSet.openToday"].waitForExistence(timeout: 20), "Onboarding didn't go on after the Health sheet")
        }
        shot("health-after")
    }

    // MARK: Walk

    @MainActor
    private func walk(landscape: Bool, look: String) throws {
        try prepare("\(landscape ? "landscape" : "portrait")-\(look)")
        XCUIDevice.shared.orientation = landscape ? .landscapeLeft : .portrait

        // 1. A reviewer's fresh install: onboarding, signed out.
        var app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-healthBasicsDemo", "-add.lastTypeAt", "0", "-appearance", look]
        app.launch()
        shot("onboarding-welcome")
        onboardingToHealth(app)
        shot("onboarding-health")
        step("health continue") { tap(app.buttons["onboarding.continue"]) }
        step("all set") { XCTAssertTrue(app.buttons["allSet.openToday"].waitForExistence(timeout: 15)) }
        shot("onboarding-all-set")
        step("open today") { tap(app.buttons["allSet.openToday"]) }

        step("today") { XCTAssertTrue(app.tabBars.buttons["Today"].waitForExistence(timeout: 15)) }
        shot("today")
        // Rotating with the app open: nothing may be cut off after it.
        XCUIDevice.shared.orientation = landscape ? .portrait : .landscapeLeft
        sleep(1)
        shot("today-rotated")
        XCUIDevice.shared.orientation = landscape ? .landscapeLeft : .portrait
        sleep(1)

        step("nutrition") { tab(app, "Nutrition") }
        shot("nutrition")
        app.swipeUp()
        shot("nutrition-scrolled")
        step("hydration") {
            let open = app.buttons["nutrition.drinks.open"]
            scroll(to: open, in: app)
            tap(open)
            XCTAssertTrue(app.buttons["hydration.log"].waitForExistence(timeout: 10) || app.otherElements["hydration.ring"].waitForExistence(timeout: 5))
        }
        shot("hydration")
        step("hydration back") { back(app) }

        addSheet(app)

        step("coach signed out") { tab(app, "Today"); tap(app.buttons["Coach"].firstMatch) }
        shot("coach-signed-out")
        step("coach back") { back(app) }

        plan(app)

        step("sober") { tab(app, "You"); tap(row(app, "Sober")) }
        shot("sober-new-tracker")
        step("sober sheet closes") { closeSheet(app) }
        shot("sober")
        step("sober back") { back(app) }

        step("account") { tap(row(app, "Account")) }
        step("sign-in screen") {
            XCTAssertTrue(app.buttons["account.apple"].waitForExistence(timeout: 10) || app.textFields["account.email"].exists,
                          "No Sign in with Apple or email field")
        }
        shot("account-sign-in")
        step("account back") { back(app) }

        step("paywall") {
            let plus = app.buttons["you.plus"]
            scroll(to: plus, in: app)
            tap(plus)
            XCTAssertTrue(app.buttons["plus.restore"].waitForExistence(timeout: 10), "Restore isn't visible")
        }
        shot("paywall")
        app.swipeUp()
        shot("paywall-scrolled")
        step("paywall closes") { closeSheet(app) }

        // 2. Signed in (mock): Coach consent, AI Chef, Delete account.
        app.terminate()
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedSampleData", "-aiMock", "-add.lastTypeAt", "0", "-appearance", look]
        app.launch()
        step("today seeded") { XCTAssertTrue(app.tabBars.buttons["Today"].waitForExistence(timeout: 15)) }
        shot("today-seeded")
        step("coach") { tap(app.buttons["Coach"].firstMatch) }
        shot("coach")
        step("coach consent") {
            let input = app.textFields["coach.input"].exists ? app.textFields["coach.input"] : app.textViews["coach.input"]
            tap(input)
            input.typeText("What should I eat tonight?")
            tap(app.buttons["coach.send"])
            XCTAssertTrue(app.buttons["consent.allow"].waitForExistence(timeout: 10), "No consent sheet")
        }
        shot("coach-consent")
        step("consent declines") {
            tap(app.buttons["consent.notNow"])
            XCTAssertTrue(wait(app.buttons["consent.allow"], "exists == false", 10))
        }
        // Return would send again, and every send asks for consent again.
        step("coach back") { back(app) }

        step("ai chef") {
            tab(app, "Plan")
            tap(app.buttons["Recipes"].firstMatch)
            tap(app.buttons["tabs.chef"])
        }
        shot("ai-chef")

        step("delete account dialog") {
            tab(app, "You")
            tap(row(app, "Account"))
            let delete = app.buttons["account.delete"]
            scroll(to: delete, in: app)
            tap(delete)
            XCTAssertTrue(app.buttons["Delete account and all data"].waitForExistence(timeout: 10), "No delete dialog")
        }
        shot("delete-account-dialog")
        step("delete cancelled") {
            // On iPad the dialog is a popover without Cancel: a tap outside closes it.
            let cancel = app.buttons["Cancel"].firstMatch
            if cancel.exists {
                tap(cancel)
            } else {
                app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85)).tap()
            }
            XCTAssertTrue(wait(app.buttons["Delete account and all data"], "exists == false", 10))
        }
        shot("account-signed-in")
    }

    @MainActor
    private func addSheet(_ app: XCUIApplication) {
        // Food first, then each type to the right; Quick add and Photo are left of Food.
        let names = ["food", "drink", "supplements", "workout", "habits", "weight"]
        step("add opens") { tap(app.tabBars.buttons["Add"]); XCTAssertTrue(app.otherElements["add.types"].waitForExistence(timeout: 10)) }
        for (offset, name) in names.enumerated() {
            if offset > 0 { step("add \(name)") { tapTile(app, dx: 74) } }
            shot("add-\(name)")
        }
        step("add closes") { closeSheet(app) }
        step("add reopens") { tap(app.tabBars.buttons["Add"]); XCTAssertTrue(app.otherElements["add.types"].waitForExistence(timeout: 10)) }
        step("add quick") { tapTile(app, dx: -74) }
        shot("add-quick")
        step("add photo") { tapTile(app, dx: -74) }
        // No camera on the simulator: the unavailable or denied state.
        sleep(2)
        shot("add-photo")
        step("add closes again") { closeSheet(app) }
    }

    @MainActor
    private func plan(_ app: XCUIApplication) {
        step("plan") { tab(app, "Plan") }
        shot("plan-week")
        step("plan recipes") { tap(app.buttons["Recipes"].firstMatch) }
        shot("plan-recipes")
        step("plan ai chef") { tap(app.buttons["tabs.chef"]) }
        shot("plan-ai-chef")
        step("plan grocery") { tap(app.buttons["Grocery"].firstMatch) }
        shot("plan-grocery")
        step("plan week") { tap(app.buttons["Week"].firstMatch) }
    }

    @MainActor
    private func onboardingToHealth(_ app: XCUIApplication) {
        let next = app.buttons["onboarding.continue"]
        step("get started") { tap(app.buttons["onboarding.getStarted"]) }
        step("goal") { tap(app.buttons["Build muscle"]); tap(next) }
        // About you: one screen per answer; the first keyboard on a fresh
        // simulator is slow.
        step("about you name") { fill(app.textFields["onboarding.name"], "Mark", app); tap(next) }
        step("about you age") { fill(app.textFields["onboarding.age"], "29", app); tap(next) }
        step("about you sex") { tap(app.buttons["Male"]); tap(next) }
        step("about you height") { fill(app.textFields["onboarding.height"], "178", app); tap(next) }
        step("about you weight") { fill(app.textFields["onboarding.weight"], "68", app) }
        step("about you keyboard") { closeKeyboard(app) }
        shot("onboarding-weight")
        step("about you continue") { tap(next) }
        step("activity") { tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Moderate")).firstMatch); tap(next) }
        step("diet") { tap(app.buttons["No restrictions"]); tap(next) }
        step("avoid") { XCTAssertTrue(app.staticTexts["Anything you avoid?"].waitForExistence(timeout: 10)); tap(next) }
        step("focus") { XCTAssertTrue(app.staticTexts["What matters to you?"].waitForExistence(timeout: 10)); tap(next) }
        step("shop") { tap(app.buttons["onboarding.skip"]) }
        step("health step") { XCTAssertTrue(app.staticTexts["Apple Health"].waitForExistence(timeout: 10)) }
    }

    // MARK: Helpers

    /// Runs `body` as a named activity; longer than `stepLimit` is a failure.
    @MainActor
    private func step(_ name: String, _ body: () -> Void) {
        let start = Date()
        XCTContext.runActivity(named: name) { _ in body() }
        let seconds = Date().timeIntervalSince(start)
        XCTAssertLessThan(seconds, Self.stepLimit, "Step '\(name)' took \(Int(seconds)) s")
    }

    private func prepare(_ variant: String) throws {
        let device = "\(UIDevice.current.name)-\(UIDevice.current.systemVersion)"
            .replacingOccurrences(of: " ", with: "_")
        folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Redesign/Captures/review-ipad-1125/\(device)/\(variant)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        index = 0
    }

    private func shot(_ name: String) {
        index += 1
        let data = XCUIScreen.main.screenshot().pngRepresentation
        try? data.write(to: folder.appending(path: String(format: "%02d-%@.png", index, name)))
    }

    @MainActor
    private func tap(_ element: XCUIElement) {
        guard element.waitForExistence(timeout: 10) else { return XCTFail("Missing \(element)") }
        if wait(element, "isHittable == true", 10) { return element.tap() }
        // In the iPad compatibility window XCTest calls some plain-style buttons
        // (the Recipes text tabs) not hittable, yet a tap at their centre works.
        let window = XCUIApplication().windows.firstMatch.frame
        guard !element.frame.isEmpty, window.contains(CGPoint(x: element.frame.midX, y: element.frame.midY)) else {
            return XCTFail("Not hittable \(element)")
        }
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    }

    @MainActor
    private func tab(_ app: XCUIApplication, _ name: String) {
        tap(app.tabBars.buttons[name])
    }

    @MainActor
    private func row(_ app: XCUIApplication, _ title: String) -> XCUIElement {
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
        scroll(to: row, in: app)
        return row
    }

    @MainActor
    private func scroll(to element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<8 where !(element.exists && element.isHittable) { app.swipeUp() }
    }

    @MainActor
    private func back(_ app: XCUIApplication) {
        let bar = app.navigationBars.firstMatch
        let button = bar.buttons.element(boundBy: 0)
        if button.exists { button.tap() } else { app.buttons["BackButton"].firstMatch.tap() }
        sleep(1)
    }

    @MainActor
    private func closeSheet(_ app: XCUIApplication) {
        let close = app.buttons["sheet.close"].firstMatch
        tap(close)
        XCTAssertTrue(wait(close, "exists == false", 10), "The sheet didn't close")
    }

    /// A carousel tile beside the centred one (66 pt slots, 8 pt nudge).
    @MainActor
    private func tapTile(_ app: XCUIApplication, dx: CGFloat) {
        let types = app.otherElements["add.types"]
        guard types.waitForExistence(timeout: 10) else { return XCTFail("No Add types") }
        app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0))
            .withOffset(CGVector(dx: dx, dy: types.frame.minY - app.windows.firstMatch.frame.minY + 36)).tap()
        sleep(1)
    }

    @MainActor
    private func fill(_ field: XCUIElement, _ text: String, _ app: XCUIApplication) {
        tap(field)
        field.typeText(text)
    }

    @MainActor
    private func closeKeyboard(_ app: XCUIApplication) {
        let done = app.buttons["keyboard.done"]
        if done.exists && done.isHittable { done.tap() } else if app.keyboards.count > 0 { app.typeText("\n") }
    }

    private func wait(_ element: XCUIElement, _ predicate: String, _ timeout: TimeInterval) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: predicate), object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}

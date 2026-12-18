import XCTest

/// Onboarding's Continue is docked above the keyboard; the number pad's
/// Done bar must never be left over it. It used to be after a number field
/// was focused with the keyboard down (the bar flew in ahead of the
/// keyboard and the layout settled short of it) until focus moved. Age,
/// Height and Weight each focus their field as the screen appears, so each
/// is checked with the keyboard coming up on its own: Age and Height from
/// a screen without a number pad, Weight from Height with the pad up.
/// Closing by dragging the form isn't covered: on a Simulator with a
/// hardware keyboard the drag doesn't close the Done bar, and XCUI can't
/// tell the two apart reliably.
final class KeyboardContinueUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testContinueStaysClearOfKeyboardBar() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()

        tapWhenReady(app.buttons["onboarding.getStarted"])
        tapWhenReady(app.buttons["Build muscle"])
        let continueButton = app.buttons["onboarding.continue"]
        tapWhenReady(continueButton, predicate: "isHittable == true AND isEnabled == true")

        // Name: a text keyboard, no Done bar.
        XCTAssertTrue(app.staticTexts["What should we call you?"].waitForExistence(timeout: 10))
        let name = app.textFields["onboarding.name"]
        waitForFocus(name)
        // With a hardware keyboard there is no software keyboard and no bug
        // to check (Done arrives on its own); don't pass without testing.
        guard app.keyboards.firstMatch.waitForExistence(timeout: 5) else {
            throw XCTSkip("No software keyboard (hardware keyboard connected in the Simulator)")
        }
        assertContinueClear(continueButton, in: app, field: name, expectsDone: false, "Name")
        tapWhenReady(continueButton)

        // Age: from the text keyboard to the number pad.
        let age = app.textFields["onboarding.age"]
        waitForFocus(age)
        assertContinueClear(continueButton, in: app, field: age, expectsDone: true, "Age")
        age.typeText("29")
        // Done closes the keyboard; focusing again brings it back up.
        app.buttons["keyboard.done"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5))
        assertContinueClear(continueButton, in: app, expectsDone: false, "Age after Done")
        focus(age)
        assertContinueClear(continueButton, in: app, field: age, expectsDone: true, "Age with the keyboard down")
        tapWhenReady(continueButton, predicate: "isHittable == true AND isEnabled == true")

        // Sex: no field, the keyboard goes down.
        tapWhenReady(app.buttons["Male"])
        tapWhenReady(continueButton, predicate: "isHittable == true AND isEnabled == true")

        // Height: the number pad comes up with the keyboard down.
        let height = app.textFields["onboarding.height"]
        waitForFocus(height)
        assertContinueClear(continueButton, in: app, field: height, expectsDone: true, "Height")
        height.typeText("178")
        tapWhenReady(continueButton, predicate: "isHittable == true AND isEnabled == true")

        // Weight: from one number pad to the next.
        let weight = app.textFields["onboarding.weight"]
        waitForFocus(weight)
        assertContinueClear(continueButton, in: app, field: weight, expectsDone: true, "Height to Weight")
    }

    /// The field took focus on its own as its screen appeared.
    @MainActor
    private func waitForFocus(_ field: XCUIElement) {
        XCTAssertTrue(field.waitForExistence(timeout: 10), "Missing \(field)")
        let focused = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hasKeyboardFocus == true"), object: field)
        XCTAssertEqual(XCTWaiter().wait(for: [focused], timeout: 5), .completed, "\(field) has focus when its screen appears")
    }

    /// Taps once `element` is ready (steps slide in, so taps can land mid-transition).
    @MainActor
    private func tapWhenReady(_ element: XCUIElement, predicate: String = "isHittable == true") {
        XCTAssertTrue(element.waitForExistence(timeout: 15), "Missing \(element)")
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: predicate), object: element)
        XCTAssertEqual(XCTWaiter().wait(for: [ready], timeout: 10), .completed, "\(element) is ready")
        element.tap()
    }

    @MainActor
    private func focus(_ field: XCUIElement) {
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        let hittable = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isHittable == true"), object: field)
        XCTAssertEqual(XCTWaiter().wait(for: [hittable], timeout: 5), .completed, "\(field) can be tapped")
        // As in VESSUITests.type(_:into:): a tap can be dropped while the
        // keyboard or the scroll position is still moving; tap once more.
        for _ in 0..<2 {
            field.tap()
            let focused = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hasKeyboardFocus == true"), object: field)
            if XCTWaiter().wait(for: [focused], timeout: 3) == .completed { return }
        }
        XCTFail("\(field) has focus")
    }

    /// Once the keyboard has settled: Continue can be tapped, nothing of the
    /// keyboard or its Done bar covers it, and the focused field is above it.
    @MainActor
    private func assertContinueClear(_ button: XCUIElement, in app: XCUIApplication, field: XCUIElement? = nil, expectsDone: Bool, _ step: String) {
        let done = app.buttons["keyboard.done"]
        if expectsDone {
            XCTAssertTrue(done.waitForExistence(timeout: 5), "\(step): Done over the number pad")
        } else {
            XCTAssertTrue(done.waitForNonExistence(timeout: 5), "\(step): no Done")
        }
        // The keyboard animation (about 0.4 s) and the Done bar's arrival.
        Thread.sleep(forTimeInterval: 1.0)
        XCTAssertTrue(button.isHittable, "\(step): Continue can be tapped")
        let frame = button.frame
        if done.exists {
            XCTAssertFalse(done.frame.intersects(frame), "\(step): Done \(done.frame) over Continue \(frame)")
        }
        if let field {
            XCTAssertLessThanOrEqual(field.frame.maxY, frame.minY, "\(step): the field \(field.frame) is in view above Continue \(frame)")
        }
        let toolbar = app.toolbars.firstMatch
        if toolbar.exists {
            XCTAssertFalse(toolbar.frame.intersects(frame), "\(step): keyboard bar \(toolbar.frame) over Continue \(frame)")
        }
    }
}

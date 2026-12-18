import XCTest

/// End-to-end flows. Every test launches with `-uiTesting`, which gives the
/// app an empty in-memory store, so tests never touch real data and never
/// depend on each other. `-seedSampleData` adds the Debug-only sample day.
final class VESSUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    private func launch(seeded: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        // The Add sheet reopens on the type used last within the hour; every
        // test starts on Food.
        app.launchArguments = ["-uiTesting", "-add.lastTypeAt", "0"] + (seeded ? ["-seedSampleData"] : [])
        app.launch()
        return app
    }

    // MARK: Onboarding

    @MainActor
    func testOnboardingCreatesProfileAndOpensToday() throws {
        // `-healthBasicsDemo`: a stub Health whose request completes at once,
        // so the Apple Health step's Continue never shows the real sheet.
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-healthBasicsDemo", "-add.lastTypeAt", "0"]
        app.launch()

        tapWhenReady(app.buttons["onboarding.getStarted"])

        let continueButton = app.buttons["onboarding.continue"]
        tapWhenReady(app.buttons["Build muscle"], disabledCheck: continueButton)
        continueButton.tap()

        // About you, one answer per screen. The name is optional.
        XCTAssertTrue(app.staticTexts["What should we call you?"].waitForExistence(timeout: 10))
        XCTAssertTrue(continueButton.isEnabled)
        type("Mark", into: app.textFields["onboarding.name"])
        continueButton.tap()

        XCTAssertTrue(app.staticTexts["How old are you?"].waitForExistence(timeout: 10))
        XCTAssertFalse(continueButton.isEnabled)
        type("29", into: app.textFields["onboarding.age"], value: "29 years")
        XCTAssertTrue(continueButton.isEnabled)
        continueButton.tap()

        XCTAssertTrue(app.staticTexts["Which sex should the estimate use?"].waitForExistence(timeout: 10))
        tapWhenReady(app.buttons["Male"], disabledCheck: continueButton)
        continueButton.tap()

        XCTAssertTrue(app.staticTexts["How tall are you?"].waitForExistence(timeout: 10))
        type("178", into: app.textFields["onboarding.height"], value: "178\u{00A0}cm")
        continueButton.tap()

        XCTAssertTrue(app.staticTexts["What do you weigh?"].waitForExistence(timeout: 10))
        type("68", into: app.textFields["onboarding.weight"], value: "68\u{00A0}kg")
        dismissKeyboard(in: app)
        XCTAssertTrue(continueButton.isEnabled)
        continueButton.tap()

        // Option rows read title and detail together, for example
        // "Moderate, Exercise 3–5 days a week".
        tapWhenReady(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Moderate")).firstMatch)
        continueButton.tap()

        tapWhenReady(app.buttons["No restrictions"])
        continueButton.tap()

        // Restrictions and focus areas are optional.
        XCTAssertTrue(app.staticTexts["Anything you avoid?"].waitForExistence(timeout: 10))
        XCTAssertTrue(continueButton.isEnabled)
        continueButton.tap()
        XCTAssertTrue(app.staticTexts["What matters to you?"].waitForExistence(timeout: 10))
        continueButton.tap()

        // Where you shop: optional, with Skip.
        XCTAssertTrue(app.staticTexts["Where do you shop?"].waitForExistence(timeout: 10))
        tapWhenReady(app.buttons["onboarding.skip"])

        // Apple Health: one Continue, which always goes on to the system
        // request (App Review 5.1.1(iv)); no way to put it off here.
        XCTAssertTrue(app.staticTexts["Apple Health"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Not now"].exists)
        tapWhenReady(continueButton)

        // B03: the targets that were set, once, then Today. The request
        // completed, so B03 doesn't offer to connect again.
        XCTAssertTrue(app.staticTexts["Welcome, Mark."].waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["allSet.energy"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["allSet.connectHealth"].exists)
        tapWhenReady(app.buttons["allSet.openToday"])

        let dayWord = app.descendants(matching: .any)["today.dayWord"]
        XCTAssertTrue(dayWord.waitForExistence(timeout: 5))
        XCTAssertEqual(dayWord.label, "Nothing logged yet today.")
        XCTAssertTrue(app.descendants(matching: .any)["today.fuel"].exists, "The Fuel ring shows \u{2014} before the first log")
        XCTAssertTrue(app.staticTexts["Good morning, Mark"].exists
            || app.staticTexts["Good afternoon, Mark"].exists
            || app.staticTexts["Good evening, Mark"].exists)
    }

    // MARK: Water

    @MainActor
    func testQuickAddWaterThenUndo() throws {
        let app = launch(seeded: true)

        let water = app.descendants(matching: .any)["today.water.value"]
        XCTAssertTrue(water.waitForExistence(timeout: 5))
        let before = try XCTUnwrap(water.value as? String)

        app.buttons["today.water.add250"].tap()

        // The Undo toast is shown for 4 seconds, so find it first; reading
        // values takes accessibility snapshots that can eat into that window.
        let undo = app.buttons["undoToast.undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 4))

        let afterAdding = try XCTUnwrap(water.value as? String)
        XCTAssertNotEqual(afterAdding, before, "Adding 250 ml updates the water total immediately")

        undo.tap()
        XCTAssertEqual(water.value as? String, before, "Undo removes the log")
    }

    // MARK: Food

    @MainActor
    func testQuickAddFoodAppearsInDiary() throws {
        let app = launch(seeded: true)

        app.tabBars.buttons["Nutrition"].tap()
        let addDinner = app.buttons["nutrition.add.dinner"]
        scrollUntilHittable(addDinner, in: app)
        addDinner.tap()
        // Quick add is the tile before Food in the carousel.
        let types = app.otherElements["add.types"]
        XCTAssertTrue(types.waitForExistence(timeout: 10))
        // One element for VoiceOver, as wide as all the tiles; tap the tile
        // left of the centred one (a 66 pt slot, nudged 8 pt beside the
        // selected tile), measured from the screen's centre.
        app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0))
            .withOffset(CGVector(dx: -74, dy: types.frame.minY + 36)).tap()

        let submit = app.buttons["addFood.submit"]
        XCTAssertTrue(submit.waitForExistence(timeout: 10))
        XCTAssertFalse(submit.isEnabled, "A name and calories are required")

        type("Lentil soup", into: app.textFields["Food"])
        type("320", into: app.textFields["Calories"])

        // Asserts the button is enabled once the keyboard is closed, then submits.
        submitAndConfirmDismissal(submit, in: app)

        // The diary row combines name and detail for VoiceOver ("Lentil soup, Quick add …").
        let entry = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Lentil soup")).firstMatch
        XCTAssertTrue(entry.waitForExistence(timeout: 10), "The new entry appears in the diary")
    }

    @MainActor
    func testSearchLogEditAndDeleteCatalogFood() throws {
        let app = launch(seeded: true)

        app.tabBars.buttons["Nutrition"].tap()
        let addDinner = app.buttons["nutrition.add.dinner"]
        scrollUntilHittable(addDinner, in: app)
        addDinner.tap()

        // Local results appear without the network; UI tests run offline,
        // so the online section must say so instead of failing silently.
        type("Lentils", into: app.textFields["foodSearch.query"])
        let onlineMessage = app.staticTexts["foodSearch.onlineMessage"]
        XCTAssertTrue(onlineMessage.waitForExistence(timeout: 10))
        XCTAssertTrue(onlineMessage.label.contains("offline"), "Offline is explained: \(onlineMessage.label)")

        tapWhenReady(app.buttons["foodRow.Lentils, cooked"])
        let add = app.buttons["foodDetail.add"]
        waitFor(add, "isHittable == true")
        XCTAssertTrue(app.staticTexts["Typical values from USDA FoodData Central"].exists)
        add.tap()
        waitFor(add, "exists == false")

        // Logged with the default portion, "1 cup".
        let entry = app.buttons["entry.Lentils, cooked"]
        scrollUntilHittable(entry, in: app)
        XCTAssertTrue(entry.label.contains("1 cup"), "Entry shows its portion: \(entry.label)")

        // Edit: two portions.
        entry.tap()
        type("2", into: app.textFields["Portions"])
        submitAndConfirmDismissal(app.buttons["editEntry.save"], in: app)
        scrollUntilHittable(entry, in: app)
        XCTAssertTrue(entry.label.contains("2 × 1 cup"), "Entry shows the new amount: \(entry.label)")

        // Delete.
        entry.tap()
        tapWhenReady(app.buttons["editEntry.delete"])
        waitFor(entry, "exists == false")
    }

    // MARK: Navigation

    @MainActor
    func testAllFourTabsOpen() throws {
        let app = launch(seeded: true)
        let tabs = app.tabBars

        XCTAssertTrue(app.descendants(matching: .any)["today.dayWord"].waitForExistence(timeout: 5))
        XCTAssertFalse(tabs.buttons["Activity"].exists, "Activity is a detail screen, not a tab")
        XCTAssertFalse(tabs.buttons["Profile"].exists, "Profile is now called You")

        tabs.buttons["Nutrition"].tap()
        XCTAssertTrue(app.navigationBars["Nutrition"].waitForExistence(timeout: 10))

        tabs.buttons["Plan"].tap()
        XCTAssertTrue(app.navigationBars["Plan"].waitForExistence(timeout: 10))

        tabs.buttons["You"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["you.header"].waitForExistence(timeout: 10))

        tabs.buttons["Today"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["today.dayWord"].waitForExistence(timeout: 10))
    }

    @MainActor
    func testAddOpensSheetAndKeepsTab() throws {
        let app = launch(seeded: true)
        let tabs = app.tabBars

        tapWhenReady(tabs.buttons["Nutrition"])
        XCTAssertTrue(app.navigationBars["Nutrition"].waitForExistence(timeout: 10))

        tapWhenReady(tabs.buttons["Add"])
        let types = app.otherElements["add.types"]
        XCTAssertTrue(types.waitForExistence(timeout: 10), "Add opens the Add sheet")
        XCTAssertTrue(app.buttons["foodSearch.barcode"].exists, "on Food")
        // Never a blank, selected Add tab (iOS 27's circle and the plain tab
        // before iOS 27 alike): the previous tab stays selected.
        XCTAssertTrue(tabs.buttons["Nutrition"].isSelected, "Nutrition stays selected under the sheet")
        XCTAssertFalse(tabs.buttons["Add"].isSelected, "Add is never the selected tab")

        app.buttons["Close"].firstMatch.tap()
        waitFor(types, "exists == false")
        XCTAssertTrue(app.navigationBars["Nutrition"].waitForExistence(timeout: 10), "The tab stays where it was")
        XCTAssertTrue(tabs.buttons["Nutrition"].isSelected)
        XCTAssertFalse(tabs.buttons["Add"].isSelected)
    }

    /// Regression: the first + after launch showed the empty Add tab (a blank
    /// screen) and sometimes never presented the sheet. Today must stay
    /// selected and on screen, and the sheet must open every time.
    @MainActor
    func testFirstAddAfterLaunchKeepsTodayAndOpensSheet() throws {
        let app = launch(seeded: true)
        let tabs = app.tabBars
        let dayWord = app.descendants(matching: .any)["today.dayWord"]
        XCTAssertTrue(dayWord.waitForExistence(timeout: 10))

        for attempt in 1...3 {
            tabs.buttons["Add"].tap()
            XCTAssertTrue(tabs.buttons["Today"].isSelected, "Today stays selected (attempt \(attempt))")
            XCTAssertTrue(dayWord.exists, "Today stays on screen behind the sheet (attempt \(attempt))")
            let search = app.textFields["foodSearch.query"]
            XCTAssertTrue(search.waitForExistence(timeout: 5), "The Add sheet opens (attempt \(attempt))")
            app.buttons["Close"].firstMatch.tap()
            waitFor(search, "exists == false")
        }
        XCTAssertTrue(tabs.buttons["Today"].isSelected)
    }

    // MARK: AI (canned server, -aiMock)

    @MainActor
    private func launchAI(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedSampleData", "-aiMock", "-aiConsentGranted", "-add.lastTypeAt", "0"] + extra
        app.launch()
        return app
    }

    @MainActor
    func testCoachAnswersWithMockServer() throws {
        let app = launchAI()
        tapWhenReady(app.buttons["Coach"])
        let input = app.textFields["coach.input"].exists ? app.textFields["coach.input"] : app.textViews["coach.input"]
        XCTAssertTrue(input.waitForExistence(timeout: 10))
        input.tap()
        input.typeText("How is my protein today?")
        tapWhenReady(app.buttons["coach.send"])
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'of your 140 g'")).firstMatch.waitForExistence(timeout: 10),
                      "The canned answer appears")
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS '17 questions left today'")).firstMatch.exists)
    }

    @MainActor
    func testCoachDailyLimitIsCalm() throws {
        let app = launchAI(["-aiMockScenario", "limit"])
        tapWhenReady(app.buttons["Coach"])
        let input = app.textFields["coach.input"].exists ? app.textFields["coach.input"] : app.textViews["coach.input"]
        XCTAssertTrue(input.waitForExistence(timeout: 10))
        input.tap()
        input.typeText("Hello")
        tapWhenReady(app.buttons["coach.send"])
        let failure = app.staticTexts["coach.failure"]
        XCTAssertTrue(failure.waitForExistence(timeout: 10))
        XCTAssertTrue(failure.label.contains("Back tomorrow"))
    }

    /// Typing a question: no "Done" toolbar over the keyboard, so the send
    /// button stays free (it used to sit under the floating Done).
    @MainActor
    func testCoachKeyboardLeavesSendHittable() throws {
        let app = launchAI([])
        tapWhenReady(app.buttons["Coach"])
        let input = app.textFields["coach.input"].exists ? app.textFields["coach.input"] : app.textViews["coach.input"]
        XCTAssertTrue(input.waitForExistence(timeout: 10))
        input.tap()
        input.typeText("What could I have for dinner")
        let send = app.buttons["coach.send"]
        XCTAssertTrue(send.waitForExistence(timeout: 5))
        XCTAssertTrue(send.isHittable, "Send is free to tap while typing")
        XCTAssertFalse(app.buttons["keyboard.done"].exists, "No Done toolbar on a text field")
    }

    /// A number pad keeps its Done, and it doesn't cover the field's own
    /// buttons (Food's amount: − and +).
    @MainActor
    func testNumberPadDoneLeavesStepperFree() throws {
        let app = launchAI([])
        openFoodDetailAmount(in: app)
        XCTAssertTrue(app.buttons["keyboard.done"].waitForExistence(timeout: 5), "Done over the decimal pad")
        XCTAssertTrue(app.buttons["More"].isHittable, "+ beside the amount stays free")
        XCTAssertTrue(app.buttons["Less"].isHittable, "− beside the amount stays free")
        app.buttons["keyboard.done"].tap()
        waitFor(app.keyboards.firstMatch, "exists == false")
    }

    /// Keyboard captures (Coach typing, Food's amount) as test attachments,
    /// for the before/after comparison on the phone.
    @MainActor
    func testKeyboardCaptures() throws {
        let app = launchAI([])
        tapWhenReady(app.buttons["Coach"])
        let input = app.textFields["coach.input"].exists ? app.textFields["coach.input"] : app.textViews["coach.input"]
        XCTAssertTrue(input.waitForExistence(timeout: 10))
        input.tap()
        input.typeText("What could I have for dinner")
        attachScreenshot("keyboard-coach")
        app.terminate()

        let again = launchAI([])
        openFoodDetailAmount(in: again)
        attachScreenshot("keyboard-food-amount")
    }

    @MainActor
    private func openFoodDetailAmount(in app: XCUIApplication) {
        app.tabBars.buttons["Nutrition"].tap()
        let addDinner = app.buttons["nutrition.add.dinner"]
        scrollUntilHittable(addDinner, in: app)
        addDinner.tap()
        type("Lentils", into: app.textFields["foodSearch.query"])
        tapWhenReady(app.buttons["foodRow.Lentils, cooked"])
        let amount = app.textFields["foodDetail.amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 10))
        amount.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
    }

    @MainActor
    private func attachScreenshot(_ name: String) {
        Thread.sleep(forTimeInterval: 1.2)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// 429 slow_down: a calm line, no UMEVA+ offer, and Try again works
    /// once the server's retry_after (5 s) has passed.
    @MainActor
    func testCoachSlowDownWaitsThenRetries() throws {
        let app = launchAI(["-aiMockScenario", "slowDown"])
        tapWhenReady(app.buttons["Coach"])
        let input = app.textFields["coach.input"].exists ? app.textFields["coach.input"] : app.textViews["coach.input"]
        XCTAssertTrue(input.waitForExistence(timeout: 10))
        input.tap()
        input.typeText("Hello")
        tapWhenReady(app.buttons["coach.send"])
        let failure = app.staticTexts["coach.failure"]
        XCTAssertTrue(failure.waitForExistence(timeout: 10))
        XCTAssertEqual(failure.label, "One moment — try again in a few seconds.")
        XCTAssertFalse(app.buttons["coach.getPlus"].exists, "Not the daily limit: no paywall")
        let retry = app.buttons["coach.retry"]
        XCTAssertTrue(retry.waitForExistence(timeout: 5))
        XCTAssertFalse(retry.isEnabled, "Waits for retry_after")
        waitFor(retry, "isEnabled == true", timeout: 10)
    }

    @MainActor
    func testPhotoEstimateNeedsConfirmationThenLogs() throws {
        // The Add sheet reopens on the type used last within the hour.
        let now = String(Date().timeIntervalSince1970)
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedSampleData", "-aiMock", "-aiConsentGranted", "-add.lastType", "photo", "-add.lastTypeAt", now]
        app.launch()
        tapWhenReady(app.tabBars.buttons["Add"])
        let sample = app.buttons["photo.sample"]
        XCTAssertTrue(sample.waitForExistence(timeout: 10))
        scrollUntilHittable(sample, in: app)
        sample.tap()
        let save = app.buttons["photo.save"]
        XCTAssertTrue(save.waitForExistence(timeout: 10), "Review before anything is logged")
        XCTAssertTrue(app.staticTexts["Grilled salmon"].exists || app.textFields["Name"].firstMatch.exists)
        save.tap()
        waitFor(save, "exists == false")
        app.tabBars.buttons["Nutrition"].tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'Grilled salmon'")).firstMatch.waitForExistence(timeout: 10),
                      "The confirmed items are in the diary")
    }

    /// Plan › Recipes › AI Chef › Create with AI: the mock server's draft is
    /// matched and checked on the device, reviewed, then saved to My recipes.
    @MainActor
    func testChefDraftIsReviewedThenSaved() throws {
        let app = openChef(launchAI())
        let remaining = app.staticTexts["chef.remaining"]
        XCTAssertTrue(remaining.waitForExistence(timeout: 10), "What's left today shows before the first request")
        XCTAssertTrue(remaining.label.contains("8 left today") && remaining.label.contains("Resets at"))
        scrollUntilHittable(app.buttons["chef.create"], in: app)
        app.buttons["chef.create"].tap()
        tapWhenReady(app.buttons["create.go"])
        let save = app.buttons["draft.save"]
        XCTAssertTrue(save.waitForExistence(timeout: 15), "The draft opens for review; nothing is saved yet")
        XCTAssertTrue(app.staticTexts["Bok choy, spinach and miso egg rice"].exists)
        save.tap()
        XCTAssertTrue(app.staticTexts["Bok choy, spinach and miso egg rice"].waitForExistence(timeout: 10), "Saved to My recipes")
        XCTAssertTrue(app.staticTexts["AI · Checked by you"].exists || app.staticTexts["AI · CHECKED BY YOU"].exists)
    }

    /// A draft with soy sauce for someone allergic to soy is never shown.
    @MainActor
    func testChefDraftWithAnAllergenIsNotShown() throws {
        let app = openChef(launchAI(["-aiMockScenario", "chefConflict", "-allergicToSoy"]))
        scrollUntilHittable(app.buttons["chef.create"], in: app)
        app.buttons["chef.create"].tap()
        tapWhenReady(app.buttons["create.go"])
        let failure = app.staticTexts["create.failure"]
        XCTAssertTrue(failure.waitForExistence(timeout: 15))
        XCTAssertTrue(failure.label.contains("used something you avoid"))
        XCTAssertFalse(app.buttons["draft.save"].exists)
    }

    /// Delete account and all data: the server account, the log, consents and
    /// reminders go, and the app starts again at B02.
    @MainActor
    func testDeleteAccountAndAllDataReturnsToFirstLaunch() throws {
        let app = launchAI()
        tapWhenReady(app.tabBars.buttons["You"])
        let account = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Account")).firstMatch
        scrollUntilHittable(account, in: app)
        account.tap()
        XCTAssertTrue(app.descendants(matching: .any)["account.identity"].waitForExistence(timeout: 10), "Signed in with the mock server")
        tapWhenReady(app.buttons["account.delete"])
        tapWhenReady(app.buttons["Delete account and all data"])
        XCTAssertTrue(app.buttons["onboarding.getStarted"].waitForExistence(timeout: 10), "Back to the first screen")
        XCTAssertFalse(app.tabBars.firstMatch.exists)
    }

    // MARK: Returning users ("I already use UMEVA")

    /// Signs in with the mock server's email code from the open sheet.
    @MainActor
    private func signInWithEmailCode(_ app: XCUIApplication) {
        type("mark@example.com", into: app.textFields["account.email"])
        // Return (labelled Send) sends the code, as a person would; there's
        // no Done on a text field, and on the iPhone a synthesized tap on
        // Send code with the keyboard up doesn't reach the button.
        app.typeText("\n")
        XCTAssertTrue(app.textFields["account.code"].waitForExistence(timeout: 10), "Return sent the code")
        type("123456", into: app.textFields["account.code"])
        tapWhenReady(app.buttons["account.verify"])
    }

    /// Same iPhone, profile still there, signed out: signing in keeps Today;
    /// onboarding never starts.
    @MainActor
    func testReturningUserOnSameIPhoneStaysOnToday() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedProfileOnly", "-aiMock", "-aiMockSignedOut", "-add.lastTypeAt", "0"]
        app.launch()
        tapWhenReady(app.tabBars.buttons["You"])
        let account = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Account")).firstMatch
        scrollUntilHittable(account, in: app)
        account.tap()
        signInWithEmailCode(app)
        XCTAssertTrue(app.descendants(matching: .any)["account.identity"].waitForExistence(timeout: 10), "Signed in")
        XCTAssertFalse(app.buttons["onboarding.getStarted"].exists)
        XCTAssertFalse(app.buttons["onboarding.continue"].exists)
        // Back from Account (a detail screen hides the tab bar): still the app.
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 10), "Still in the app, not onboarding")
    }

    /// New install with the profile in iCloud: sign in, "Welcome back" with
    /// the restored targets, then Today. No questions.
    @MainActor
    func testReturningUserRestoresFromICloud() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-aiMock", "-aiMockSignedOut", "-mirroredProfileDemo", "-add.lastTypeAt", "0"]
        app.launch()
        tapWhenReady(app.buttons["onboarding.signIn"])
        signInWithEmailCode(app)
        XCTAssertTrue(app.staticTexts["Welcome back, Mark."].waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["allSet.energy"].waitForExistence(timeout: 5), "The restored targets")
        XCTAssertFalse(app.buttons["onboarding.continue"].exists, "No onboarding question")
        tapWhenReady(app.buttons["allSet.openToday"])
        XCTAssertTrue(app.descendants(matching: .any)["today.dayWord"].waitForExistence(timeout: 10))
    }

    /// New install, nothing in iCloud: "Nothing to restore", Apple Health
    /// fills the basics, one short screen for the rest, then B03 and Today.
    @MainActor
    func testReturningUserWithNothingToRestoreUsesAppleHealth() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-aiMock", "-aiMockSignedOut", "-healthBasicsDemo", "-add.lastTypeAt", "0"]
        app.launch()
        tapWhenReady(app.buttons["onboarding.signIn"])
        signInWithEmailCode(app)
        XCTAssertTrue(app.staticTexts["Nothing to restore on this iPhone."].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["restore.setUpAgain"].exists)
        tapWhenReady(app.buttons["restore.health"])
        let fromHealth = app.staticTexts["quickSetup.fromHealth"]
        XCTAssertTrue(fromHealth.waitForExistence(timeout: 10))
        XCTAssertTrue(fromHealth.label.contains("178"), "Height from Health: \(fromHealth.label)")
        XCTAssertFalse(app.textFields["quickSetup.height"].exists, "Health's basics aren't asked again")
        type("Mark", into: app.textFields["quickSetup.name"])
        dismissKeyboard(in: app)
        for chip in ["Build muscle", "Moderate", "No restrictions"] {
            let button = app.buttons[chip]
            scrollUntilHittable(button, in: app)
            button.tap()
        }
        tapWhenReady(app.buttons["quickSetup.continue"])
        XCTAssertTrue(app.staticTexts["Welcome, Mark."].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["onboarding.continue"].exists, "Never the seven steps")
        tapWhenReady(app.buttons["allSet.openToday"])
        XCTAssertTrue(app.descendants(matching: .any)["today.dayWord"].waitForExistence(timeout: 10))
    }

    /// Buying UMEVA+ needs an account: signed out, the button signs in first.
    @MainActor
    func testSignedOutPurchaseAsksForSignInFirst() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedProfileOnly", "-aiMock", "-aiMockSignedOut", "-add.lastTypeAt", "0"]
        app.launch()
        tapWhenReady(app.tabBars.buttons["You"])
        let plus = app.buttons["you.plus"]
        scrollUntilHittable(plus, in: app)
        plus.tap()
        let subscribe = app.buttons["plus.subscribe"]
        XCTAssertTrue(subscribe.waitForExistence(timeout: 10))
        // A device whose Apple Account already has UMEVA+ (a StoreKit test
        // purchase) shows "You have UMEVA+" with the button off.
        try XCTSkipIf(subscribe.label.contains("You have UMEVA+"), "This Apple Account already has UMEVA+; nothing to buy")
        tapWhenReady(subscribe)
        XCTAssertTrue(app.staticTexts["Sign in to buy UMEVA+."].waitForExistence(timeout: 10), "Sign-in comes first")
        XCTAssertTrue(app.textFields["account.email"].exists)
    }

    /// Paywall: both plan cards are the same height, start at the same
    /// top, and end above the pinned bottom bar (never cut by it).
    @MainActor
    func testPaywallPlanCardsAreFullyVisible() throws {
        let app = launch(seeded: true)
        tapWhenReady(app.tabBars.buttons["You"])
        let plus = app.buttons["you.plus"]
        scrollUntilHittable(plus, in: app)
        plus.tap()
        let annual = app.buttons["plus.plan.annual"]
        let monthly = app.buttons["plus.plan.monthly"]
        let subscribe = app.buttons["plus.subscribe"]
        XCTAssertTrue(annual.waitForExistence(timeout: 10))
        XCTAssertTrue(subscribe.waitForExistence(timeout: 5))
        for _ in 0..<4 where annual.frame.maxY > subscribe.frame.minY - 12 {
            app.swipeUp()
        }
        XCTAssertEqual(annual.frame.height, monthly.frame.height, accuracy: 1, "Same height")
        XCTAssertEqual(annual.frame.minY, monthly.frame.minY, accuracy: 1, "Same top")
        XCTAssertLessThanOrEqual(annual.frame.maxY, subscribe.frame.minY - 12, "Above the bar, not under it")
        // The sheet header (✕, UMEVA+, Restore) replaced the nav bar.
        XCTAssertGreaterThanOrEqual(annual.frame.minY, app.buttons["sheet.close"].frame.maxY, "Not under the header either")
    }

    @MainActor
    private func openChef(_ app: XCUIApplication) -> XCUIApplication {
        tapWhenReady(app.tabBars.buttons["Plan"])
        tapWhenReady(app.buttons["Recipes"].firstMatch)
        // Plan keeps Week and Grocery built but hidden over the shown page
        // (no touches, gone for VoiceOver), and XCUITest's hit test never
        // reads the tab as hittable there. Tap where it is, as a finger
        // does, and check it took.
        let chef = app.buttons["tabs.chef"]
        XCTAssertTrue(chef.waitForExistence(timeout: 10), "Missing \(chef)")
        chef.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        waitFor(chef, "isSelected == true", timeout: 5)
        return app
    }

    /// Regression: "+" tapped while the sheet was still going down was lost.
    /// It must open the sheet again, every time.
    @MainActor
    func testAddRightAfterClosingOpensAgain() throws {
        let app = launch(seeded: true)
        let add = app.tabBars.buttons["Add"]
        XCTAssertTrue(app.descendants(matching: .any)["today.dayWord"].waitForExistence(timeout: 10))
        let types = app.otherElements["add.types"]

        for attempt in 1...3 {
            add.tap()
            XCTAssertTrue(types.waitForExistence(timeout: 5), "The Add sheet opens (attempt \(attempt))")
            app.buttons["Close"].firstMatch.tap()
            // At once, while the sheet is still going down.
            add.tap()
            // The old sheet is gone well within 1.5 s, so the carousel still
            // being there means the new "+" opened it.
            Thread.sleep(forTimeInterval: 1.5)
            XCTAssertTrue(types.waitForExistence(timeout: 5), "It opens again after closing (attempt \(attempt))")
            app.buttons["Close"].firstMatch.tap()
            waitFor(types, "exists == false")
        }
    }

    @MainActor
    func testActivityOpensFromToday() throws {
        let app = launch(seeded: true)
        // Steps is the fifth ring, half off screen: scroll the strip to it.
        let activity = app.buttons["today.ring.steps"]
        XCTAssertTrue(activity.waitForExistence(timeout: 10), "Missing \(activity)")
        for _ in 0..<3 where !activity.isHittable {
            // The strip's Fuel ring is hidden from VoiceOver (the hero reads it).
            app.buttons["today.ring.energy"].firstMatch.swipeLeft()
        }
        activity.tap()
        XCTAssertTrue(app.navigationBars["Activity"].waitForExistence(timeout: 10))
    }

    // MARK: Helpers

    /// Waits for an element to appear and become tappable, closing the
    /// keyboard first if it covers the element, then taps it. If
    /// `disabledCheck` is given, asserts that button is disabled before the tap.
    @MainActor
    private func tapWhenReady(_ element: XCUIElement, disabledCheck: XCUIElement? = nil) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "Missing \(element)")
        if !element.isHittable { dismissKeyboard(in: XCUIApplication()) }
        let hittable = expectation(for: NSPredicate(format: "isHittable == true"), evaluatedWith: element)
        wait(for: [hittable], timeout: 10)
        if let disabledCheck {
            XCTAssertFalse(disabledCheck.isEnabled, "\(disabledCheck) should be disabled until a choice is made")
        }
        element.tap()
    }

    /// Scrolls the screen until `element` can be tapped (diary rows can sit
    /// below the fold on a full day).
    @MainActor
    private func scrollUntilHittable(_ element: XCUIElement, in app: XCUIApplication) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "Missing \(element)")
        for _ in 0..<6 where !element.isHittable {
            app.swipeUp()
        }
        waitFor(element, "isHittable == true")
    }

    /// Closes the software keyboard: Done on a number pad, Return on a
    /// text field (only number pads get Done).
    @MainActor
    private func dismissKeyboard(in app: XCUIApplication) {
        let done = app.buttons["keyboard.done"]
        if done.exists && done.isHittable { done.tap() } else if app.keyboards.count > 0 { app.typeText("\n") }
    }

    /// Replaces a field's contents with `text` and verifies the result.
    ///
    /// Deterministic by construction: waits until the field can be tapped,
    /// confirms focus by predicate (not a fixed sleep), clears anything already
    /// in the field, then asserts the field holds exactly `text`. A dropped or
    /// duplicated keystroke fails here, at its source.
    @MainActor
    /// `value` is what the field then reads as, when it differs from
    /// `text` (onboarding's number fields read with their unit, "29 years").
    private func type(_ text: String, into field: XCUIElement, value: String? = nil) {
        XCTAssertTrue(field.waitForExistence(timeout: 10), "Missing field \(field)")
        // Close the keyboard first, as a person would with Done: with it up,
        // a lower field can sit under it, and on a device a tap on the next
        // field doesn't always move the focus.
        if (field.value(forKey: "hasKeyboardFocus") as? Bool) != true {
            dismissKeyboard(in: XCUIApplication())
        }
        waitFor(field, "isHittable == true")

        // A tap during a sheet's presentation can be dropped: tap, wait for
        // focus, and tap once more only if focus didn't arrive.
        field.tap()
        if !wait(for: field, "hasKeyboardFocus == true", timeout: 3) {
            field.tap()
        }
        waitFor(field, "hasKeyboardFocus == true")

        // Clear, type, and verify. On a heavily loaded Simulator the software
        // keyboard can drop keystrokes, so one clean retry is allowed; the
        // field must still end up holding exactly `text`.
        // Keystrokes reach the field's value asynchronously, so wait for the
        // value by predicate before deciding a retry is needed.
        let expected = value ?? text
        let typed = NSPredicate(format: "value == %@", expected)
        for _ in 0..<2 {
            clear(field)
            field.typeText(text)
            if wait(for: field, typed, timeout: 10) { break }
        }
        XCTAssertEqual(field.value as? String, expected, "Field holds exactly what was typed")
    }

    /// Deletes any text in a focused field (placeholder text is not content).
    @MainActor
    private func clear(_ field: XCUIElement) {
        guard let current = field.value as? String, !current.isEmpty, current != field.placeholderValue else { return }
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count))
    }

    /// Closes the keyboard through its Done button, waits for the submit
    /// button to become tappable (screens hide it while the keyboard is up),
    /// asserts it is enabled, submits, and asserts the screen closed.
    @MainActor
    private func submitAndConfirmDismissal(_ submit: XCUIElement, in app: XCUIApplication) {
        let done = app.buttons["keyboard.done"]
        if done.exists {
            done.tap()
            waitFor(done, "exists == false")
        } else if app.keyboards.count > 0 {
            app.typeText("\n")   // a text field: Return ends editing
        }
        waitFor(submit, "isHittable == true")
        XCTAssertTrue(submit.isEnabled, "\(submit) is enabled once the form is complete")
        submit.tap()
        waitFor(submit, "exists == false")
    }

    /// Waits for `predicate` on `element`, failing the test if it never holds.
    @MainActor
    private func waitFor(_ element: XCUIElement, _ predicate: String, timeout: TimeInterval = 10) {
        XCTAssertTrue(wait(for: element, predicate, timeout: timeout), "Timed out waiting for \(predicate) on \(element)")
    }

    /// Waits for `predicate` on `element`; returns whether it held in time.
    @MainActor
    private func wait(for element: XCUIElement, _ predicate: String, timeout: TimeInterval) -> Bool {
        wait(for: element, NSPredicate(format: predicate), timeout: timeout)
    }

    @MainActor
    private func wait(for element: XCUIElement, _ predicate: NSPredicate, timeout: TimeInterval) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}

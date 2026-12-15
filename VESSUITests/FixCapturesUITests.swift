import XCTest

/// After-screenshots for review rounds, light and dark, written into
/// Redesign/Captures/<folder>/ (the simulator's runner writes to the Mac).
/// Simulator only; demo data.
final class FixCapturesUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
        #if !targetEnvironment(simulator)
        throw XCTSkip("Captures are taken on the simulator")
        #endif
    }

    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "Redesign/Captures")

    @MainActor
    private func launch(_ appearance: String, _ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedSampleData", "-demoClock", "-aiMock", "-aiConsentGranted",
                               "-appearance", appearance, "-add.lastTypeAt", "0"] + extra
        app.launch()
        return app
    }

    @MainActor
    private func capture(_ folder: String, _ name: String) throws {
        Thread.sleep(forTimeInterval: 1.2)
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        let directory = Self.root.appending(path: folder)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try screenshot.pngRepresentation.write(to: directory.appending(path: "\(name).png"))
    }

    @MainActor
    private func tap(_ element: XCUIElement, in app: XCUIApplication) {
        XCTAssertTrue(element.waitForExistence(timeout: 15), "Missing \(element)")
        for _ in 0..<10 where !element.isHittable { app.swipeUp() }
        element.tap()
    }

    private static let appearances = ["dark", "light"]

    // MARK: You: profile card and My statistics (2026-12-15)

    /// Full data (demo Health, six months of strength), no Health access
    /// (local logs only) and a brand-new profile, dark and light; AX5 for
    /// full data. Into Redesign/Captures/you-redesign/.
    @MainActor
    func testYouStatistics() throws {
        let ax5 = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        var runs: [(name: String, app: () -> XCUIApplication, pages: Int)] = []
        for appearance in Self.appearances {
            runs.append(("full-\(appearance)", { self.launch(appearance, ["-strengthStatsDemo"]) }, 3))
            runs.append(("no-health-\(appearance)", { self.launch(appearance, ["-healthNotConnected"]) }, 3))
            runs.append(("new-user-\(appearance)", {
                let app = XCUIApplication()
                app.launchArguments = ["-uiTesting", "-seedNewUser", "-demoClock", "-aiMock", "-appearance", appearance, "-add.lastTypeAt", "0"]
                app.launch()
                return app
            }, 3))
        }
        runs.append(("full-ax5-dark", { self.launch("dark", ["-strengthStatsDemo"] + ax5) }, 9))
        for run in runs {
            let app = run.app()
            tap(app.tabBars.buttons["You"], in: app)
            XCTAssertTrue(app.descendants(matching: .any)["you.header"].firstMatch.waitForExistence(timeout: 10))
            // Let You settle before the first swipe, or page 2 repeats page 1.
            Thread.sleep(forTimeInterval: 1.5)
            for page in 1...run.pages {
                try capture("you-redesign", "\(run.name)-\(page)")
                if page < run.pages { app.swipeUp() }
            }
        }
    }

    // MARK: You: settings rows in titled cards (2026-12-15)

    @MainActor
    func testYouCards() throws {
        let runs: [(String, [String], String)] = [
            ("dark", [], "dark"), ("light", [], "light"),
            ("dark", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"], "ax5-dark"),
        ]
        for (appearance, extra, name) in runs {
            let app = launch(appearance, extra)
            tap(app.tabBars.buttons["You"], in: app)
            XCTAssertTrue(app.descendants(matching: .any)["you.header"].firstMatch.waitForExistence(timeout: 10))
            // Let You settle before the first swipe, or page 2 repeats page 1.
            Thread.sleep(forTimeInterval: 1.5)
            for page in 1...(name.hasPrefix("ax5") ? 10 : 4) {
                try capture("you-cards", "you-\(page)-\(name)")
                app.swipeUp()
            }
            app.terminate()
        }
    }

    // MARK: A1 ring captions

    @MainActor
    func testRings() throws {
        for appearance in Self.appearances {
            let app = launch(appearance)
            tap(app.buttons["today.hydration.open"].firstMatch, in: app)
            XCTAssertTrue(app.navigationBars["Hydration"].waitForExistence(timeout: 10))
            try capture("fixes-a", "a1-w01-\(appearance)")
            // Back to Today, then You › Health › Sleep.
            app.navigationBars.buttons.firstMatch.tap()
            tap(app.tabBars.buttons["You"], in: app)
            tap(app.buttons["you.health"].firstMatch, in: app)
            tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Sleep'")).firstMatch, in: app)
            try capture("fixes-a", "a1-sleep-\(appearance)")
            app.terminate()
        }
    }

    // MARK: A2 hero photo header, A3 the draft's back button

    @MainActor
    func testRecipeHeaders() throws {
        for appearance in Self.appearances {
            let app = launch(appearance)
            tap(app.tabBars.buttons["Plan"], in: app)
            tap(app.buttons["Recipes"].firstMatch, in: app)
            tap(app.buttons["discover.featured"].firstMatch, in: app)
            try capture("fixes-a", "a2-recipe-rest-\(appearance)")
            app.swipeUp()
            try capture("fixes-a", "a2-recipe-scrolled-\(appearance)")
            app.navigationBars.buttons.firstMatch.tap()
            tap(app.buttons["tabs.chef"], in: app)
            tap(app.buttons["chef.create"], in: app)
            tap(app.buttons["create.go"], in: app)
            XCTAssertTrue(app.buttons["draft.save"].waitForExistence(timeout: 15))
            try capture("fixes-a", "a3-draft-\(appearance)")
            app.terminate()
        }
    }

    // MARK: A4 pantry custom date

    @MainActor
    func testPantryCustomDate() throws {
        for appearance in Self.appearances {
            let app = launch(appearance)
            tap(app.tabBars.buttons["Plan"], in: app)
            tap(app.buttons["plan.pantry"], in: app)
            tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Baby spinach'")).firstMatch, in: app)
            tap(app.buttons["pantry.pickDate"], in: app)
            XCTAssertTrue(app.buttons["dateSheet.save"].waitForExistence(timeout: 10))
            // A day no chip covers: 20 October (the demo day is 6 October).
            let day = app.buttons.matching(NSPredicate(format: "label CONTAINS '20 October'")).firstMatch
            if day.waitForExistence(timeout: 3) { day.tap() }
            try capture("fixes-a", "a4-date-sheet-\(appearance)")
            app.buttons["dateSheet.save"].tap()
            try capture("fixes-a", "a4-pantry-picked-\(appearance)")
            app.terminate()
        }
    }

    // MARK: B nutrients

    @MainActor
    func testNutrients() throws {
        for appearance in Self.appearances {
            let app = launch(appearance)
            // Food detail: raw spinach, Nutrition facts with Vitamins open.
            tap(app.tabBars.buttons["Add"], in: app)
            let search = app.textFields["foodSearch.query"]
            XCTAssertTrue(search.waitForExistence(timeout: 10))
            search.tap()
            search.typeText("spinach")
            let row = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'foodRow.Spinach'")).firstMatch
            tap(row, in: app)
            if app.buttons["keyboard.done"].exists { app.buttons["keyboard.done"].tap() }
            tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Vitamins'")).firstMatch, in: app)
            try capture("nutrients-b", "b-food-detail-\(appearance)")
            app.swipeUp()
            try capture("nutrients-b", "b-food-detail-vitamins-\(appearance)")
            app.terminate()

            // Nutrition › Nutrients for the demo day.
            let day = launch(appearance)
            tap(day.tabBars.buttons["Nutrition"], in: day)
            tap(day.buttons["nutrition.nutrients"], in: day)
            XCTAssertTrue(day.navigationBars["Nutrients"].waitForExistence(timeout: 10))
            try capture("nutrients-b", "b-nutrients-\(appearance)")
            day.swipeUp()
            day.swipeUp()
            try capture("nutrients-b", "b-nutrients-vitamins-\(appearance)")
            day.terminate()

            // A recipe's Nutrition facts.
            let recipe = launch(appearance)
            tap(recipe.tabBars.buttons["Plan"], in: recipe)
            tap(recipe.buttons["Recipes"].firstMatch, in: recipe)
            tap(recipe.buttons["discover.featured"].firstMatch, in: recipe)
            tap(recipe.buttons["recipe.nutritionFacts"], in: recipe)
            XCTAssertTrue(recipe.navigationBars["Nutrition facts"].waitForExistence(timeout: 10))
            try capture("nutrients-b", "b-recipe-facts-\(appearance)")
            recipe.terminate()
        }
    }

    // MARK: Ring captions at AX5

    @MainActor
    func testRingsAX5() throws {
        let app = launch("dark", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        tap(app.buttons["today.hydration.open"].firstMatch, in: app)
        XCTAssertTrue(app.navigationBars["Hydration"].waitForExistence(timeout: 10))
        try capture("nutrients-b", "ax5-w01-ring")
        app.navigationBars.buttons.firstMatch.tap()
        tap(app.tabBars.buttons["You"], in: app)
        tap(app.buttons["you.health"].firstMatch, in: app)
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Sleep'")).firstMatch, in: app)
        try capture("nutrients-b", "ax5-sleep-ring")
    }

    /// Edit rings and Suggestions at AX5: each row's icon keeps its column.
    @MainActor
    func testIconFramesAX5() throws {
        for appearance in Self.appearances {
            let app = launch(appearance, ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
            tap(app.buttons["today.editRings"].firstMatch, in: app)
            Thread.sleep(forTimeInterval: 1)
            try capture("audit-1104", "edit-rings-ax5-\(appearance)")
            app.terminate()

            let plan = launch(appearance, ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
            tap(plan.tabBars.buttons["Plan"], in: plan)
            tap(plan.buttons["plan.suggest"].firstMatch, in: plan)
            XCTAssertTrue(plan.navigationBars["Suggestions"].waitForExistence(timeout: 10))
            // Down to the first suggestions, past the intro.
            plan.swipeUp(velocity: .slow)
            plan.swipeUp(velocity: .slow)
            try capture("audit-1104", "suggestions-ax5-\(appearance)")
            plan.terminate()
        }
    }

    // MARK: C Where you shop

    @MainActor
    func testWhereYouShop() throws {
        for appearance in Self.appearances {
            let app = launch(appearance)
            tap(app.tabBars.buttons["You"], in: app)
            tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Where you shop'")).firstMatch, in: app)
            XCTAssertTrue(app.navigationBars["Where you shop"].waitForExistence(timeout: 10))
            tap(app.buttons["shop.country"], in: app)
            let search = app.textFields.firstMatch
            XCTAssertTrue(search.waitForExistence(timeout: 10))
            search.tap()
            search.typeText("Cze")
            try capture("shop-c", "c-country-picker-\(appearance)")
            tap(app.buttons["shop.country.CZ"], in: app)
            try capture("shop-c", "c-where-you-shop-\(appearance)")
            app.navigationBars.buttons.firstMatch.tap()
            try capture("shop-c", "c-you-row-\(appearance)")
            app.terminate()
        }
        let onboarding = XCUIApplication()
        onboarding.launchArguments = ["-uiTesting", "-captureShopStep", "-appearance", "dark"]
        onboarding.launch()
        XCTAssertTrue(onboarding.staticTexts["Where do you shop?"].waitForExistence(timeout: 15))
        try capture("shop-c", "c-onboarding-dark")
    }

    // MARK: D prices on the mock

    /// Prices from `-aiMock`'s `prices` (PRICES-API.md), shopping in Czechia.
    @MainActor
    func testPrices() throws {
        for appearance in Self.appearances {
            let app = launch(appearance, ["-shop.country", "CZ"])
            // Product detail: raw spinach.
            tap(app.tabBars.buttons["Add"], in: app)
            let search = app.textFields["foodSearch.query"]
            XCTAssertTrue(search.waitForExistence(timeout: 10))
            search.tap()
            search.typeText("spinach")
            tap(app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'foodRow.Spinach'")).firstMatch, in: app)
            if app.buttons["keyboard.done"].exists { app.buttons["keyboard.done"].tap() }
            let product = app.descendants(matching: .any)["price.product"]
            XCTAssertTrue(product.waitForExistence(timeout: 15))
            for _ in 0..<4 where !product.isHittable { app.swipeUp() }
            try capture("prices-d", "d-product-\(appearance)")
            app.terminate()

            // Recipe detail, then the grocery list.
            let plan = launch(appearance, ["-shop.country", "CZ"])
            tap(plan.tabBars.buttons["Plan"], in: plan)
            tap(plan.buttons["Recipes"].firstMatch, in: plan)
            tap(plan.buttons["discover.featured"].firstMatch, in: plan)
            let recipe = plan.descendants(matching: .any)["price.recipe"]
            XCTAssertTrue(recipe.waitForExistence(timeout: 15))
            for _ in 0..<4 where !recipe.isHittable { plan.swipeUp() }
            try capture("prices-d", "d-recipe-\(appearance)")
            plan.navigationBars.buttons.firstMatch.tap()
            tap(plan.buttons["Grocery"].firstMatch, in: plan)
            XCTAssertTrue(plan.descendants(matching: .any)["price.grocery"].waitForExistence(timeout: 15))
            try capture("prices-d", "d-grocery-\(appearance)")

            // The AI Chef draft.
            tap(plan.buttons["Recipes"].firstMatch, in: plan)
            tap(plan.buttons["tabs.chef"], in: plan)
            tap(plan.buttons["chef.create"], in: plan)
            tap(plan.buttons["create.go"], in: plan)
            let draft = plan.descendants(matching: .any)["price.recipe"]
            XCTAssertTrue(draft.waitForExistence(timeout: 20))
            for _ in 0..<4 where !draft.isHittable { plan.swipeUp() }
            try capture("prices-d", "d-chef-draft-\(appearance)")
            plan.terminate()

            // Signed out: "Sign in to see prices" on the recipe.
            let out = launch(appearance, ["-shop.country", "CZ", "-aiMockSignedOut"])
            tap(out.tabBars.buttons["Plan"], in: out)
            tap(out.buttons["Recipes"].firstMatch, in: out)
            tap(out.buttons["discover.featured"].firstMatch, in: out)
            let signIn = out.descendants(matching: .any)["price.signIn"]
            XCTAssertTrue(signIn.waitForExistence(timeout: 15))
            for _ in 0..<4 where !signIn.isHittable { out.swipeUp() }
            try capture("prices-d", "d-recipe-signed-out-\(appearance)")
            out.terminate()

            // You › Where you shop: Show prices.
            let you = launch(appearance, ["-shop.country", "CZ"])
            tap(you.tabBars.buttons["You"], in: you)
            tap(you.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Where you shop'")).firstMatch, in: you)
            XCTAssertTrue(you.switches["shop.showPrices"].waitForExistence(timeout: 10))
            try capture("prices-d", "d-where-you-shop-\(appearance)")
            you.terminate()
        }
    }

    // MARK: Audit section 0 (after)

    @MainActor
    func testAuditSection0() throws {
        for appearance in Self.appearances {
            let app = launch(appearance)
            tap(app.buttons["today.hydration.open"].firstMatch, in: app)
            XCTAssertTrue(app.navigationBars["Hydration"].waitForExistence(timeout: 10))
            try capture("audit", "0-after-w01-ring-\(appearance)")
            let log = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Today'")).firstMatch
            for _ in 0..<3 where !(log.exists && log.isHittable) { app.swipeUp() }
            try capture("audit", "0-after-w01-log-\(appearance)")
            app.navigationBars.buttons.firstMatch.tap()
            tap(app.buttons["today.fuel"].firstMatch, in: app)
            try capture("audit", "0-after-f01-\(appearance)")
            app.navigationBars.buttons.firstMatch.tap()
            tap(app.buttons["today.openEnergy"].firstMatch, in: app)
            try capture("audit", "0-after-energy-\(appearance)")
            app.navigationBars.buttons.firstMatch.tap()
            tap(app.tabBars.buttons["You"], in: app)
            tap(app.buttons["you.health"].firstMatch, in: app)
            tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Sleep'")).firstMatch, in: app)
            try capture("audit", "0-after-sleep-\(appearance)")
            app.navigationBars.buttons.firstMatch.tap()
            app.navigationBars.buttons.firstMatch.tap()
            tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Sober'")).firstMatch, in: app)
            try capture("audit", "0-after-s01-\(appearance)")
            app.terminate()

            let paywall = launch(appearance, ["-capturePaywall"])
            XCTAssertTrue(paywall.buttons["plus.subscribe"].waitForExistence(timeout: 15))
            try capture("audit", "0-after-paywall-annual-\(appearance)")
            paywall.buttons["plus.plan.monthly"].tap()
            try capture("audit", "0-after-paywall-monthly-\(appearance)")
            // The button says Start free trial; the fine print says how it's billed.
            XCTAssertTrue(paywall.staticTexts["plus.disclosure"].label.hasPrefix("Billed monthly"))
            paywall.terminate()
        }
        let large = launch("dark", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        tap(large.buttons["today.hydration.open"].firstMatch, in: large)
        try capture("audit", "0-after-w01-ring-ax5")
        large.navigationBars.buttons.firstMatch.tap()
        tap(large.tabBars.buttons["You"], in: large)
        tap(large.buttons["you.health"].firstMatch, in: large)
        tap(large.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Sleep'")).firstMatch, in: large)
        try capture("audit", "0-after-sleep-ax5")
    }

    // MARK: Audit section 5: offline run

    /// Offline on the simulator: the server answers "not connected" for
    /// every function (`-aiMockScenario offline`). Prices cached online
    /// first must still show; logging works; Coach shows the offline line.
    @MainActor
    func testOfflineRun() throws {
        let online = launch("dark", ["-shop.country", "CZ"])
        tap(online.tabBars.buttons["Plan"], in: online)
        tap(online.buttons["Recipes"].firstMatch, in: online)
        tap(online.buttons["discover.featured"].firstMatch, in: online)
        XCTAssertTrue(online.descendants(matching: .any)["price.recipe"].waitForExistence(timeout: 15), "Prices cached while online")
        online.terminate()

        let app = launch("dark", ["-shop.country", "CZ", "-aiMockScenario", "offline"])
        XCTAssertTrue(app.tabBars.buttons["Today"].waitForExistence(timeout: 15))
        try capture("audit", "5-offline-launch")
        // Log a meal: a common food, saved on the iPhone.
        tap(app.tabBars.buttons["Add"], in: app)
        let search = app.textFields["foodSearch.query"]
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        search.tap()
        search.typeText("spinach")
        tap(app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'foodRow.Spinach'")).firstMatch, in: app)
        if app.buttons["keyboard.done"].exists { app.buttons["keyboard.done"].tap() }
        tap(app.buttons["foodDetail.add"], in: app)
        try capture("audit", "5-offline-logged")
        // Cached prices on the recipe.
        tap(app.tabBars.buttons["Plan"], in: app)
        tap(app.buttons["Recipes"].firstMatch, in: app)
        tap(app.buttons["discover.featured"].firstMatch, in: app)
        let price = app.descendants(matching: .any)["price.recipe"]
        XCTAssertTrue(price.waitForExistence(timeout: 10), "Cached prices offline")
        for _ in 0..<4 where !price.isHittable { app.swipeUp() }
        try capture("audit", "5-offline-recipe-cached-price")
        app.navigationBars.buttons.firstMatch.tap()
        // Coach (from Today): the offline message, with Try again.
        tap(app.tabBars.buttons["Today"], in: app)
        tap(app.buttons["Coach"].firstMatch, in: app)
        let input = app.textFields["coach.input"].exists ? app.textFields["coach.input"] : app.textViews["coach.input"]
        XCTAssertTrue(input.waitForExistence(timeout: 10))
        input.tap()
        input.typeText("How is my protein today?")
        tap(app.buttons["coach.send"], in: app)
        XCTAssertTrue(app.descendants(matching: .any)["coach.failure"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["coach.retry"].exists)
        try capture("audit", "5-offline-coach")
    }

    // MARK: Audit section 2: UI sweep round 2

    /// Every screen the sweep lists, in one variant (dark, light or AX5).
    @MainActor
    private func sweep(_ appearance: String, _ suffix: String, _ extra: [String] = []) throws {
        func shot(_ name: String) throws { try capture("audit", "2-\(name)-\(suffix)") }
        func back(_ app: XCUIApplication) { app.navigationBars.buttons.firstMatch.tap() }
        let app = launch(appearance, ["-shop.country", "CZ"] + extra)
        tap(app.buttons["today.hydration.open"].firstMatch, in: app); try shot("w01")
        tap(app.buttons["hydration.alcohol"].firstMatch, in: app); try shot("a01"); back(app); back(app)
        tap(app.buttons["today.fuel"].firstMatch, in: app); try shot("f01"); back(app)
        tap(app.tabBars.buttons["Nutrition"], in: app)
        tap(app.buttons["nutrition.nutrients"].firstMatch, in: app); try shot("nutrients"); back(app)
        tap(app.tabBars.buttons["Plan"], in: app)
        tap(app.buttons["Recipes"].firstMatch, in: app)
        tap(app.buttons["discover.featured"].firstMatch, in: app); try shot("recipe")
        tap(app.buttons["recipe.nutritionFacts"], in: app); try shot("recipe-facts"); back(app); back(app)
        tap(app.buttons["Grocery"].firstMatch, in: app); try shot("grocery")
        tap(app.buttons["Week"].firstMatch, in: app)
        tap(app.buttons["plan.pantry"], in: app)
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Baby spinach'")).firstMatch, in: app)
        tap(app.buttons["pantry.pickDate"], in: app); try shot("pantry-date"); app.terminate()

        let you = launch(appearance, ["-shop.country", "CZ"] + extra)
        tap(you.tabBars.buttons["You"], in: you)
        tap(you.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Sober'")).firstMatch, in: you); try shot("s01")
        tap(you.buttons["Start a tracker"].exists ? you.buttons["Start a tracker"] : you.buttons["sober.add"], in: you); try shot("s02"); you.terminate()
        let you2 = launch(appearance, ["-shop.country", "CZ"] + extra)
        tap(you2.tabBars.buttons["You"], in: you2)
        tap(you2.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Where you shop'")).firstMatch, in: you2); try shot("where-you-shop")
        tap(you2.buttons["shop.country"], in: you2); try shot("country-picker"); you2.terminate()
        let you3 = launch(appearance, ["-shop.country", "CZ"] + extra)
        tap(you3.tabBars.buttons["You"], in: you3)
        tap(you3.buttons["Sources and methods"].firstMatch, in: you3); try shot("sources"); you3.terminate()

        let add = launch(appearance, ["-shop.country", "CZ"] + extra)
        tap(add.tabBars.buttons["Add"], in: add)
        let search = add.textFields["foodSearch.query"]
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        search.tap(); search.typeText("spinach")
        _ = add.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'foodRow.Spinach'")).firstMatch.waitForExistence(timeout: 10)
        try shot("usda-search")
        tap(add.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'foodRow.Spinach'")).firstMatch, in: add)
        if add.buttons["keyboard.done"].exists { add.buttons["keyboard.done"].tap() }
        try shot("product")
        let facts = add.descendants(matching: .any)["food.nutritionFacts"]
        for _ in 0..<6 where !(facts.exists && facts.isHittable) { add.swipeUp() }
        try shot("food-facts"); add.terminate()

        let onboarding = XCUIApplication()
        onboarding.launchArguments = ["-uiTesting", "-captureShopStep", "-appearance", appearance] + extra
        onboarding.launch()
        XCTAssertTrue(onboarding.staticTexts["Where do you shop?"].waitForExistence(timeout: 15))
        try shot("onboarding-shop"); onboarding.terminate()
    }

    @MainActor
    func testSweepRound2() throws {
        try sweep("dark", "dark")
        try sweep("light", "light")
        try sweep("dark", "ax5", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
    }

    /// Swipe back from the edge on five pushed screens, and a cancelled
    /// swipe (released early) that stays on the screen, tab bar hidden.
    @MainActor
    func testSwipeBack() throws {
        let app = launch("dark")
        func edgeSwipe(fraction: CGFloat) {
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.5))
            start.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: fraction, dy: 0.5)),
                        withVelocity: fraction < 0.5 ? .slow : .fast, thenHoldForDuration: fraction < 0.5 ? 0.3 : 0)
        }
        // The simulator now and then completes a short synthesized swipe or
        // cancels a full one: each is tried up to 3 times, as in
        // TabBarUITests.testSwipeBack.
        func cancelledSwipeStays(_ title: String, reopen: () -> Void) -> Bool {
            for attempt in 1...3 {
                edgeSwipe(fraction: 0.2)   // released early: cancelled
                Thread.sleep(forTimeInterval: 0.8)
                if app.navigationBars[title].exists { return true }
                print("SWIPE-RETRY \(title) try \(attempt): the system completed a short swipe")
                reopen()
                _ = app.navigationBars[title].waitForExistence(timeout: 10)
            }
            return false
        }
        func swipesBack(_ title: String) -> Bool {
            for attempt in 1...3 {
                edgeSwipe(fraction: 0.9)
                if app.navigationBars[title].waitForNonExistence(timeout: 3) { return true }
                print("SWIPE-RETRY \(title) try \(attempt): the system cancelled a full swipe")
            }
            return false
        }
        let screens: [(open: () -> Void, title: String)] = [
            ({ self.tap(app.buttons["today.hydration.open"].firstMatch, in: app) }, "Hydration"),
            ({ self.tap(app.buttons["today.fuel"].firstMatch, in: app) }, "Fuel"),
            ({ self.tap(app.buttons["today.openEnergy"].firstMatch, in: app) }, "Energy"),
        ]
        for screen in screens {
            screen.open()
            XCTAssertTrue(app.navigationBars[screen.title].waitForExistence(timeout: 10))
            XCTAssertFalse(app.tabBars.firstMatch.isHittable, "\(screen.title): no tab bar on a pushed screen")
            XCTAssertTrue(cancelledSwipeStays(screen.title, reopen: screen.open), "\(screen.title): a cancelled swipe stays")
            XCTAssertTrue(swipesBack(screen.title), "\(screen.title): swiped back")
            XCTAssertTrue(app.tabBars.buttons["Today"].waitForExistence(timeout: 5), "\(screen.title): swiped back")
        }
        tap(app.tabBars.buttons["You"], in: app)
        for title in ["Sources and methods", "Where you shop"] {
            let open = { self.tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch, in: app) }
            open()
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 10))
            XCTAssertTrue(cancelledSwipeStays(title, reopen: open), "\(title): a cancelled swipe stays")
            XCTAssertTrue(swipesBack(title), "\(title): swiped back")
            XCTAssertTrue(app.tabBars.buttons["You"].waitForExistence(timeout: 5), "\(title): swiped back")
        }
    }
}

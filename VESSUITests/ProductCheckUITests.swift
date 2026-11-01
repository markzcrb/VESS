import XCTest

/// The product check (C01–C03) with the DEBUG demo product (`-demoBarcode`):
/// scan, peek, Details, How the score works and back; Log it for food and
/// for a drink; the swaps lock for a free user. UI tests are offline, so
/// only the demo barcodes are found.
final class ProductCheckUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Opens Add on Photo, in Barcode mode, and reads the sample barcode.
    @MainActor
    private func scan(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedSampleData", "-demoBarcode",
                               "-add.lastType", "photo", "-add.lastTypeAt", String(Date().timeIntervalSince1970),
                               "-photo.mode", "barcode"] + extra
        app.launch()
        tap(app.tabBars.buttons["Add"], in: app)
        tap(app.buttons["photo.sampleBarcode"], in: app)
        XCTAssertTrue(app.buttons["productCheck.details"].waitForExistence(timeout: 10), "The peek (C01)")
        return app
    }

    @MainActor
    private func tap(_ element: XCUIElement, in app: XCUIApplication) {
        XCTAssertTrue(element.waitForExistence(timeout: 15), "Missing \(element)")
        for _ in 0..<8 where !element.isHittable { app.swipeUp() }
        element.tap()
    }

    @MainActor
    func testScanPeekDetailsScoreAndBack() throws {
        let app = scan()
        XCTAssertTrue(app.staticTexts["Choco Crunch cereal"].exists)
        XCTAssertTrue(app.staticTexts["Fair. High in sugar and ultra-processed."].exists)
        // The demo profile avoids tree nuts; the cereal may contain them.
        XCTAssertTrue(app.descendants(matching: .any)["productCheck.conflict"].exists, "The allergy pill")

        app.buttons["productCheck.details"].tap()
        let howCalculated = app.buttons["productCheck.howCalculated"]
        XCTAssertTrue(howCalculated.waitForExistence(timeout: 5), "C02")
        XCTAssertTrue(app.descendants(matching: .any)["productCheck.forYou"].exists)

        howCalculated.tap()
        XCTAssertTrue(app.staticTexts["How the score works"].waitForExistence(timeout: 5), "C03")
        XCTAssertTrue(app.staticTexts["50 / 100 · Fair"].exists)

        app.buttons["productScore.close"].tap()
        XCTAssertTrue(howCalculated.waitForExistence(timeout: 5), "Back on C02")
        app.buttons["productCheck.detailClose"].tap()
        XCTAssertTrue(app.buttons["productCheck.details"].waitForExistence(timeout: 5), "Back on the peek")
    }

    @MainActor
    func testLogItCreatesAFoodLog() throws {
        let app = scan()
        app.buttons["productCheck.logIt"].tap()
        tap(app.buttons["foodDetail.add"], in: app)
        let toast = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Added 1 item to'")).firstMatch
        XCTAssertTrue(toast.waitForExistence(timeout: 5), "A food log")
    }

    @MainActor
    func testLogItCreatesADrinkLogForADrink() throws {
        let app = scan(["-demoBarcodeDrink"])
        XCTAssertTrue(app.staticTexts["Sparkling lemon drink"].exists)
        app.buttons["productCheck.logIt"].tap()
        tap(app.buttons["foodDetail.add"], in: app)
        XCTAssertTrue(app.staticTexts["Added to drinks"].waitForExistence(timeout: 5), "A drink log, not food")
    }

    @MainActor
    func testFreeUserSeesTheSwapsLock() throws {
        let app = scan()
        app.buttons["productCheck.details"].tap()
        XCTAssertTrue(app.buttons["productCheck.howCalculated"].waitForExistence(timeout: 5))
        let lock = app.buttons["productCheck.swapsLocked"]
        for _ in 0..<8 where !lock.isHittable { app.swipeUp() }
        XCTAssertTrue(lock.isHittable, "The UMEVA+ lock on Better swaps")
        XCTAssertFalse(app.descendants(matching: .any)["productCheck.swaps"].exists, "No swaps for a free user")
    }
}

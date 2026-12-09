import XCTest

/// R07: Plan › Week's Training this week. Sample data plus the DEBUG demo
/// plan (`-strengthPlanDemo`: Upper body, Lower body and Full body templates,
/// Monday done, today Lower body, Friday Full body, Sunday Easy walk) on the
/// demo clock (Tuesday 6 October 2026); `-planTraining` opens Plan › Week
/// scrolled to the section.
final class StrengthPlanUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-seedSampleData", "-strengthPlanDemo", "-planTraining", "-demoClock",
                               "-appearance", "dark", "-add.lastTypeAt", "0"]
        app.launch()
        return app
    }

    @MainActor
    private func scrollTo(_ element: XCUIElement, in app: XCUIApplication) {
        XCTAssertTrue(element.waitForExistence(timeout: 15), "Missing \(element)")
        for _ in 0..<8 where !element.isHittable { app.swipeUp() }
    }

    /// Edit › Thursday › Upper body › Done: a Thursday card appears.
    @MainActor
    func testAssignTemplateToWeekday() throws {
        let app = launch()
        // Today (Tuesday, weekday 3) is Lower body from the demo plan.
        let today = app.buttons["plan.training.card.3"]
        scrollTo(today, in: app)
        XCTAssertFalse(app.buttons["plan.training.card.5"].exists, "Thursday starts as rest")

        let edit = app.buttons["plan.training.edit"].firstMatch
        scrollTo(edit, in: app)
        edit.tap()

        let thursday = app.buttons["plan.training.day.5"]
        XCTAssertTrue(thursday.waitForExistence(timeout: 5), "The training week sheet opens")
        thursday.tap()
        let upper = app.buttons["Upper body"].firstMatch
        XCTAssertTrue(upper.waitForExistence(timeout: 5), "The day's menu lists the templates")
        upper.tap()

        let done = app.buttons["plan.training.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        done.tap()

        let card = app.buttons["plan.training.card.5"]
        scrollTo(card, in: app)
        XCTAssertTrue(card.label.contains("Upper body"), "The Thursday card shows the template: \(card.label)")
        XCTAssertTrue(card.label.contains("Planned"), "A later day is planned: \(card.label)")
    }

    /// Add a template opens New template.
    @MainActor
    func testAddTemplateOpensEditor() throws {
        let app = launch()
        let add = app.buttons["plan.training.addTemplate"]
        scrollTo(add, in: app)
        add.tap()
        XCTAssertTrue(app.buttons["strength.template.addExercise"].waitForExistence(timeout: 5), "New template opens")
    }
}

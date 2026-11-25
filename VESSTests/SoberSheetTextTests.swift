import Foundation
import Testing
@testable import VESS

@Suite("S02 row values")
struct SoberSheetTextTests {
    @Test("The note shows its first three words, with an ellipsis when there's more")
    func preview() {
        #expect(SoberSheetText.preview("") == nil)
        #expect(SoberSheetText.preview("  \n ") == nil)
        #expect(SoberSheetText.preview("Sleep better") == "Sleep better")
        #expect(SoberSheetText.preview("More energy in the mornings") == "More energy in…")
    }

    @Test("Sober since reads Today for today")
    func today() throws {
        let now = try TestClock.date(2026, 10, 30, 9)
        #expect(SoberSheetText.day(now.addingTimeInterval(-3600), now: now, calendar: TestClock.utc) == String(localized: "Today"))
        #expect(SoberSheetText.day(now.addingTimeInterval(-3 * 86_400), now: now, calendar: TestClock.utc) != String(localized: "Today"))
    }

    @Test("The weekday pattern is one sentence per weekday, plural inflected: 3 of 4 Fridays, 1 of 1 Monday")
    func pattern() {
        #expect(SoberView.patternText((weekday: 6, hard: 3, of: 4)) == "You marked 3 of 4 Fridays as hard. From your own check-ins: a pattern, not a cause.")
        #expect(SoberView.patternText((weekday: 2, hard: 1, of: 1)) == "You marked 1 of 1 Monday as hard. From your own check-ins: a pattern, not a cause.")
        #expect(SoberView.patternText((weekday: 1, hard: 2, of: 3)).contains("3 Sundays"))
    }
}

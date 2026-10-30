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
}

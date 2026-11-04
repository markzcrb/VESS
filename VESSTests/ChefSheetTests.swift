import Foundation
import Testing
@testable import VESS

@Suite("AI Chef sheet: create, diet line, server answers")
struct ChefSheetTests {
    @Test("Create needs something only when Only what I have is on")
    func canCreate() {
        #expect(ChefSheetRules.canCreate(onlyWhatIHave: false, pantryCount: 0, mustUseCount: 0), "An empty pantry is fine: common ingredients")
        #expect(!ChefSheetRules.canCreate(onlyWhatIHave: true, pantryCount: 0, mustUseCount: 0))
        #expect(ChefSheetRules.canCreate(onlyWhatIHave: true, pantryCount: 3, mustUseCount: 0))
        #expect(ChefSheetRules.canCreate(onlyWhatIHave: true, pantryCount: 0, mustUseCount: 1))
    }

    @Test("Diet and avoid reads the real state")
    func dietSummary() {
        #expect(ChefSheetRules.dietSummary(diet: .noRestrictions, allergies: [], avoid: []) == "Omnivore · nothing avoided")
        #expect(ChefSheetRules.dietSummary(diet: .vegetarian, allergies: [.milk], avoid: ["Coriander"]) == "Vegetarian · 2 avoided")
        #expect(ChefSheetRules.dietSummary(diet: .pescatarian, allergies: [.nuts, .peanuts], avoid: []) == "Pescatarian · 1 avoided", "Nuts count once")
    }

    @Test("Every known server code has its own line; none is the generic one")
    func messages() {
        let generic = "Something went wrong. Try again."
        let resets = "Resets at 1:00."
        let known: [BackendError] = [
            .from(status: 400, data: Data(#"{"error":"bad_pantry"}"#.utf8)),
            .from(status: 429, data: Data(#"{"error":"daily_limit"}"#.utf8)),
            .from(status: 429, data: Data(#"{"error":"slow_down","retry_after":5}"#.utf8)),
            .from(status: 503, data: Data(#"{"error":"service_busy"}"#.utf8)),
            .from(status: 503, data: Data(#"{"error":"model_unavailable"}"#.utf8)),
            .from(status: 401, data: Data(#"{"error":"not_authenticated"}"#.utf8)),
            .from(URLError(.notConnectedToInternet)),
        ]
        for error in known {
            #expect(ChefSheetRules.message(for: error, resetsAt: resets) != generic, "\(error)")
        }
        #expect(ChefSheetRules.message(for: .badRequest("bad_pantry"), resetsAt: resets) == "Add a few things to your pantry, or turn off Only what I have.")
        #expect(ChefSheetRules.message(for: .busy, resetsAt: resets).hasPrefix("AI is busy right now."))
        #expect(ChefSheetRules.message(for: .dailyLimit, resetsAt: resets).hasSuffix(resets))
    }
}

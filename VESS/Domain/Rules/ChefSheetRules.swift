import Foundation

/// R06's small rules: whether Create recipe can go, the "Diet and avoid"
/// value, and a calm line for every known server answer. Pure.
nonisolated enum ChefSheetRules {
    /// The server needs something to cook from when "Only what I have" is
    /// on: the pantry or Must use. Otherwise it writes from common items.
    static func canCreate(onlyWhatIHave: Bool, pantryCount: Int, mustUseCount: Int) -> Bool {
        !onlyWhatIHave || pantryCount + mustUseCount > 0
    }

    /// "Omnivore · nothing avoided", "Vegetarian · 2 avoided". Peanuts and
    /// tree nuts count once, as on the recipe screens.
    static func dietSummary(diet: Diet, allergies: Set<Allergen>, avoid: [String]) -> String {
        let name = diet == .noRestrictions ? String(localized: "Omnivore") : String(localized: diet.title)
        var count = allergies.count + avoid.count
        if allergies.contains(.nuts) && allergies.contains(.peanuts) { count -= 1 }
        let avoided = count == 0 ? String(localized: "nothing avoided") : String(localized: "\(count) avoided")
        return "\(name) · \(avoided)"
    }

    /// Every known case has its own line; only an unknown one is generic.
    static func message(for error: BackendError, resetsAt: String) -> String {
        switch error {
        case .badRequest("bad_pantry"): String(localized: "Add a few things to your pantry, or turn off Only what I have.")
        case .badRequest: String(localized: "AI Chef couldn't use those choices. Change one and try again.")
        case .dailyLimit: String(localized: "No AI recipes left today. Back tomorrow. \(resetsAt)")
        case .slowDown: String(localized: "One moment — try again in a few seconds.")
        case .upstream: String(localized: "AI Chef couldn't write a recipe just now. This one didn't count; try again.")
        case .notConfigured: String(localized: "AI Chef isn't available right now.")
        case .busy: String(localized: "AI is busy right now. Try again in a little while. This didn't use an estimate.")
        case .offline: String(localized: "You're offline. AI Chef needs a connection; everything else works without one.")
        case .notSignedIn: String(localized: "Sign in to use AI Chef.")
        case .authRejected, .server, .invalidResponse: String(localized: "Something went wrong. Try again.")
        }
    }
}

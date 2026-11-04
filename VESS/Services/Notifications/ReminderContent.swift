import Foundation
import UserNotifications

/// What each local reminder says. The title is always "UMEVA"; the body
/// carries the specifics. Water and check-ins stay neutral and short, and
/// Sober check-ins never name the habit, so nothing private shows on the
/// lock screen. With "Show Previews" off, iOS shows `hiddenPreview` instead.
enum ReminderContent {
    /// One per reminder type: groups its notifications (`thread`) and picks
    /// its category (the hidden-preview text, and Taken for supplements).
    enum Kind: String, CaseIterable {
        case supplement, meal, habit, checkIn, plus

        var thread: String { "umeva.\(rawValue)" }
        var category: String { "umeva.\(rawValue)" }
    }

    /// The app's name, the same in every language.
    static let title = "UMEVA"
    static let takenAction = "umeva.supplement.taken"
    /// The supplement's ID in a supplement reminder's `userInfo`.
    nonisolated static let supplementIDKey = "supplementID"

    static var hiddenPreview: String { String(localized: "A reminder from UMEVA") }

    /// "Omega-3 · 1 capsule with a meal." or "Vitamin D · 1,000 IU."; with
    /// no dose, "Time for your Omega-3."
    static func supplementBody(name: String, dosage: Double, unit: SupplementUnit, timeOfDay: SupplementTimeOfDay?) -> String {
        guard dosage > 0 else { return String(localized: "Time for your \(name).") }
        let amount = unit.amountText(dosage)
        guard let hint = timeOfDay?.reminderHint else { return String(localized: "\(name) · \(amount).") }
        return String(localized: "\(name) · \(amount) \(hint).")
    }

    /// "Nothing logged for lunch yet. Add it when you're ready."
    static func mealBody(_ meal: MealType) -> String {
        String(localized: "Nothing logged for \(String(localized: meal.title).lowercased()) yet. Add it when you're ready.")
    }

    /// Water stays neutral ("A glass of water now …"); other habits say
    /// which one, as the user named it.
    static func habitBody(name: String, isWater: Bool) -> String {
        isWater
            ? String(localized: "A glass of water now keeps today on track.")
            : String(localized: "Time for \(name). A reminder you set, no pressure.")
    }

    /// Sober check-ins: never the habit, nothing personal.
    static var checkInBody: String { String(localized: "How did today go?") }

    /// "Your UMEVA+ trial ends in 2 days." / "in 1 day.": fits the banner's
    /// two lines before it's expanded on iPhone SE at xxxLarge.
    static func trialBody(daysLeft: Int) -> String {
        PlusPlanCopy.inflected("Your UMEVA+ trial ends in ^[\(daysLeft) day](inflect: true). Manage it in Settings.")
    }

    /// The title, body, group and category for `kind`.
    static func content(_ kind: Kind, body: String, userInfo: [String: String] = [:]) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.threadIdentifier = kind.thread
        content.categoryIdentifier = kind.category
        content.userInfo = userInfo
        return content
    }

    /// Every type gets the hidden-preview text; supplements also get Taken,
    /// which logs the dose without opening the app.
    static var categories: Set<UNNotificationCategory> {
        Set(Kind.allCases.map { kind in
            let actions = kind == .supplement
                ? [UNNotificationAction(identifier: takenAction, title: String(localized: "Taken"), options: [])]
                : []
            return UNNotificationCategory(identifier: kind.category, actions: actions, intentIdentifiers: [],
                                          hiddenPreviewsBodyPlaceholder: hiddenPreview, options: [])
        })
    }
}

extension SupplementTimeOfDay {
    /// After the dose in a reminder: "with a meal"; a custom time has none.
    var reminderHint: String? {
        switch self {
        case .morning: String(localized: "in the morning")
        case .withMeal: String(localized: "with a meal")
        case .evening: String(localized: "in the evening")
        case .custom: nil
        }
    }
}

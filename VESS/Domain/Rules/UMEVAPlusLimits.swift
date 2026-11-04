import Foundation

/// Daily AI uses, free and with UMEVA+, for display only: the paywall and
/// its comparison sheet, and when the app is offline before the server
/// has answered. What the app actually allows comes from the server
/// (`PlanStore`, from the `entitlement` function), never from here. Keep
/// these equal to the server's `ai_user_daily_limit`. UMEVA+ photo and
/// menu estimates are shown as "Unlimited*" (`PlusLimitCopy`), with
/// `plus.photoEstimates` as the fair-use cap behind the asterisk.
nonisolated enum UMEVAPlusLimits {
    struct Tier: Equatable, Sendable {
        let coachQuestions: Int
        let photoEstimates: Int
        let chefRecipes: Int
    }

    static let free = Tier(coachQuestions: 3, photoEstimates: 1, chefRecipes: 1)
    static let plus = Tier(coachQuestions: 30, photoEstimates: 30, chefRecipes: 10)
    /// Insights history without UMEVA+, in days.
    static let freeInsightsDays = 30
}

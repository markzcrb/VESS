import StoreKit
import SwiftUI

/// What B04 shows, read from the verified purchase.
struct PlusWelcome: Identifiable, Equatable {
    /// The subscription's `originalID`: B04 shows once per subscription.
    let id: UInt64
    /// In the introductory offer (the free week).
    let isTrial: Bool
    /// When the trial ends, or the next renewal.
    let endsAt: Date?
    let willAutoRenew: Bool
    /// When the trial reminder is scheduled; `nil` when it isn't.
    let reminderAt: Date?
    /// The server's UMEVA+ limits; `nil` while they're still loading.
    var limits: EntitlementResponse.Limits? = nil
}

/// B04 is shown once per subscription (`originalTransactionID`), never on
/// restore. Remembers which ones it has welcomed.
struct PlusWelcomeLedger {
    private let defaults: UserDefaults
    static let key = "plus.welcomedOriginalIDs"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// True the first time for `originalID`, then false.
    func claim(_ originalID: UInt64) -> Bool {
        var welcomed = defaults.stringArray(forKey: Self.key) ?? []
        let id = String(originalID)
        guard !welcomed.contains(id) else { return false }
        welcomed.append(id)
        defaults.set(welcomed, forKey: Self.key)
        return true
    }
}

/// B04, right after a verified UMEVA+ purchase: always plain graphite, the
/// state, the dates from the transaction, the real limits
/// (`UMEVAPlusLimits`), Ask Coach something, Done, and Manage.
struct PlusWelcomeView: View {
    let welcome: PlusWelcome
    let onAskCoach: () -> Void
    let onDone: () -> Void

    @State private var showManage = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        BrandScreenLayout {
            UMEVAWordmark(width: UMEVAWordmark.headerWidth)
                .foregroundStyle(VESSColor.text)
                .padding(.top, VESSSpacing.xxl)
        } bottom: {
            VStack(alignment: .leading, spacing: VESSSpacing.xl) {
                VStack(alignment: .leading, spacing: VESSSpacing.xs) {
                    Text(welcome.isTrial ? "UMEVA+ · Trial active" : "UMEVA+ · Active")
                        .vessTextStyle(.labelCaps)
                        .foregroundStyle(VESSColor.secondaryText)
                    Text("Welcome to UMEVA+")
                        .vessTextStyle(.editorialL)
                        .foregroundStyle(VESSColor.text)
                        .accessibilityAddTraits(.isHeader)
                    detail
                        .vessTextStyle(.bodyM)
                        .foregroundStyle(VESSColor.secondaryText)
                        .padding(.top, VESSSpacing.xxs)
                }
                .fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: VESSSpacing.md) {
                    // The limits the server applies; until they're in, no numbers.
                    if let limits = welcome.limits {
                        check(Text("\(limits.coach) Coach questions a day, with charts"))
                        // "Unlimited*" as on the paywall; the server's cap is the fair-use line.
                        check(Text("\(PlusLimitCopy.unlimited) photo and menu estimates"))
                            .accessibilityLabel(Text("Photo and menu estimates, unlimited, fair use up to \(limits.photo) a day"))
                        check(Text("\(limits.chef) AI Chef recipes a day"))
                    } else {
                        check(Text("More Coach questions, photo and menu estimates and AI Chef recipes every day"))
                        Text("Updating your limits…")
                            .vessTextStyle(.bodyS)
                            .foregroundStyle(VESSColor.secondaryText)
                    }
                    check(Text("All insights and Health patterns"))
                    // Large text scrolls the actions far below: the
                    // footnote stays with the list instead.
                    if dynamicTypeSize.isAccessibilitySize, let limits = welcome.limits {
                        fairUse(limits.photo)
                    }
                }

                VStack(spacing: VESSSpacing.xs) {
                    Button("Ask Coach something", action: onAskCoach)
                        .buttonStyle(.vessPrimary)
                        .accessibilityIdentifier("plusWelcome.coach")
                    Button("Done", action: onDone)
                        .buttonStyle(.brandText)
                        .accessibilityIdentifier("plusWelcome.done")
                    // What "Unlimited*" means, at the bottom as on the paywall.
                    if !dynamicTypeSize.isAccessibilitySize, let limits = welcome.limits {
                        fairUse(limits.photo)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                    }
                    Button { showManage = true } label: {
                        Text("Manage or cancel any time in Settings.")
                            .vessTextStyle(.caption)
                            .foregroundStyle(VESSColor.secondaryText)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity, minHeight: VESSHitTarget.minimum)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(Text("Opens your subscriptions"))
                    .accessibilityIdentifier("plusWelcome.manage")
                }
            }
        }
        .background { BrandBackground(color: VESSColor.brandGraphite) }
        .manageSubscriptionsSheet(isPresented: $showManage)
        // Graphite in both appearances, so every token resolves dark.
        .environment(\.colorScheme, .dark)
    }

    private var detail: Text {
        let date = welcome.endsAt.map { $0.formatted(.dateTime.day().month(.wide)) }
        if welcome.isTrial, let date {
            if let reminder = welcome.reminderAt {
                return Text("Everything is unlocked. Your free trial runs until \(date); we'll remind you on \(reminder.formatted(.dateTime.day().month(.wide))).")
            }
            return Text("Everything is unlocked. Your free trial runs until \(date).")
        }
        if let date {
            return welcome.willAutoRenew
                ? Text("Everything is unlocked. It renews on \(date).")
                : Text("Everything is unlocked until \(date).")
        }
        return Text("Everything is unlocked.")
    }

    /// "*Fair use: up to N photo and menu estimates a day."
    private func fairUse(_ cap: Int) -> some View {
        Text(PlusLimitCopy.fairUse(cap))
            .vessTextStyle(.caption)
            .foregroundStyle(VESSColor.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("plusWelcome.fairUse")
    }

    private func check(_ text: Text) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: VESSSpacing.sm) {
            Image(systemName: "checkmark")
                .font(.body.weight(.medium))
                .foregroundStyle(VESSColor.text)
                .accessibilityHidden(true)
            text
                .vessTextStyle(.bodyM)
                .foregroundStyle(VESSColor.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview("B04 Trial") {
    PlusWelcomeView(welcome: PlusWelcome(id: 1, isTrial: true, endsAt: .now.addingTimeInterval(7 * 86_400), willAutoRenew: true,
                                         reminderAt: .now.addingTimeInterval(5 * 86_400), limits: .init(coach: UMEVAPlusLimits.plus.coachQuestions, photo: UMEVAPlusLimits.plus.photoEstimates,
                                                                                                 chef: UMEVAPlusLimits.plus.chefRecipes)),
                    onAskCoach: {}, onDone: {})
}

#Preview("B04 Active") {
    PlusWelcomeView(welcome: PlusWelcome(id: 1, isTrial: false, endsAt: .now.addingTimeInterval(365 * 86_400), willAutoRenew: true, reminderAt: nil),
                    onAskCoach: {}, onDone: {})
        .preferredColorScheme(.light)
}

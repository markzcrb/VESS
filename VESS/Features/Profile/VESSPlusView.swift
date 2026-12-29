import StoreKit
import SwiftUI

/// P02 UMEVA+: with a free trial, "Start your free trial" and the chosen
/// plan's trial timeline first; otherwise the headline. Then two plans side
/// by side (Annual preselected), "No payment now" (trial only), the button
/// and one plain line; below, what UMEVA+ adds, Free vs UMEVA+ in a sheet
/// and the required subscription text. Prices and trial lengths come from StoreKit
/// (`displayPrice`, the introductory offer); the values here are DEBUG
/// fallbacks only. Buying needs an account (the purchase is tied to it);
/// signed out, the button signs in first and then continues. The plan and
/// limits come from the server (`PlanStore`). The button and its line are
/// pinned at the bottom, with their height reserved (not at accessibility
/// sizes, where the bar would fill the screen).
struct VESSPlusView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    enum Plan: String, CaseIterable, Identifiable {
        case monthly, annual
        var id: String { rawValue }

        /// "<bundle id>.plus.monthly" / ".plus.annual" (App Store Connect
        /// and VESS.storekit for local testing).
        var productID: String {
            let bundle = Bundle.main.bundleIdentifier ?? "app.umeva.ios"
            switch self {
            case .monthly: return "\(bundle).plus.monthly"
            case .annual: return "\(bundle).plus.annual"
            }
        }

        /// DEBUG fallbacks when StoreKit has no product (Release shows "—").
        var fallbackPrice: Decimal {
            switch self {
            case .monthly: 6.99
            case .annual: 39.99
            }
        }

        /// DEBUG fallbacks for the free trial (VESS.storekit's P3D and P1W).
        var fallbackTrialDays: Int {
            switch self {
            case .monthly: 3
            case .annual: 7
            }
        }

        var billing: PlusPlanCopy.Billing {
            self == .annual ? .yearly : .monthly
        }
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(ReminderService.self) private var reminders
    @Environment(LocalStore.self) private var store
    @Environment(\.vessOpenCoach) private var openCoach
    @Environment(AccountStore.self) private var account
    @Environment(PlanStore.self) private var planStore
    /// Signed out at Subscribe: sign in, then the purchase continues.
    @State private var showSignIn = false
    @State private var continuesAfterSignIn = false
    /// After a verified purchase, until the server confirms (at most 5 s).
    @State private var isActivating = false
    @State private var plan: Plan = .annual
    /// B04, after a verified purchase (never after Restore).
    @State private var welcome: PlusWelcome?
    @State private var products: [String: Product] = [:]
    /// Whether a free trial can still be offered (StoreKit says; one answer
    /// for the subscription group, so for both plans).
    @State private var introEligible = true
    @State private var isSubscribed = false
    @State private var isWorking = false
    @State private var showManage = false
    @State private var showCompare = false
    @State private var showPrivacy = false
    @State private var message: String?

    /// UMEVA's Terms of Use (which link Apple's standard EULA).
    private static let termsURL = LegalLinks.terms

    private var hasTrial: Bool { trial(plan) != nil }
    /// The trial's title, timeline and "No payment now"; never for a subscriber.
    private var showsTrial: Bool { hasTrial && !isSubscribed }
    /// The button, its text and links are pinned under the page except at
    /// accessibility sizes, where they'd fill the screen and end the page.
    private var pinsButton: Bool { !dynamicTypeSize.isAccessibilitySize }
    /// The brand gradient above the title: not for a subscriber and not at
    /// accessibility sizes (it would push the plans off the screen).
    private var showsHero: Bool { !isSubscribed && pinsButton }
    /// Without a trial (and not subscribed), what UMEVA+ adds sits between
    /// the headline and the plans, so the first screen isn't empty; it's
    /// then not repeated below the fold.
    private var showsIncludedOnTop: Bool { !showsTrial && !isSubscribed }

    var body: some View {
        NavigationStack {
            PlusScroll(showsHero: showsHero, close: { dismiss() }, restore: AnyView(restoreButton)) {
                if showsTrial, let trial = trial(plan) {
                    trialHeader(trial)
                } else if showsIncludedOnTop {
                    // Closer than the page's gap, so the plans fit on an SE.
                    VStack(alignment: .leading, spacing: VESSSpacing.md) {
                        header
                        included(compact: true)
                    }
                } else {
                    header
                }
                plans
            } rest: {
                if !pinsButton { action }
                // What's included, on the paywall itself (3.1.2), and the
                // terms: a section gap apart, as on other screens.
                VStack(alignment: .leading, spacing: VESSSpacing.section) {
                    if showsIncludedOnTop {
                        compareRow.vessRowStyle(.cards)
                    } else {
                        VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
                            VESSSectionHeader(title: "Everything in Free, plus")
                            VStack(spacing: VESSRowCard.gap) {
                                included()
                                compareRow
                            }
                        }
                        .vessRowStyle(.cards)
                    }
                    terms
                }
                // The page's section gap below the plans (the stack above keeps its own).
                .padding(.top, VESSSpacing.section - VESSSpacing.xl)
            }
            .background(VESSColor.background)
            // An inset, so the bar's height is reserved: the cards and the
            // rest of the page always end above it, never under it.
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if pinsButton {
                    action
                        .padding(.horizontal, VESSSpacing.md)
                        .padding(.top, VESSSpacing.sm)
                        .padding(.bottom, VESSSpacing.xs)
                        .background(VESSColor.background.ignoresSafeArea(edges: .bottom))
                        // The page fades out above the bar instead of a hard
                        // edge that slices a row or a line in half.
                        .overlay(alignment: .top) {
                            LinearGradient(colors: [VESSColor.background.opacity(0), VESSColor.background],
                                           startPoint: .top, endPoint: .bottom)
                                .frame(height: VESSDock.scrollFade)
                                .offset(y: -VESSDock.scrollFade)
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                        }
                }
            }
            .navigationDestination(isPresented: $showPrivacy) {
                PrivacyView().vessSheetPush("Privacy", onClose: { dismiss() })
            }
            .sheet(isPresented: $showSignIn, onDismiss: {
                if continuesAfterSignIn, account.isSignedIn {
                    continuesAfterSignIn = false
                    subscribe()
                }
            }) {
                AISignInSheet(title: planStore.status == .signInNeeded ? "Sign in to use UMEVA+ on this iPhone." : "Sign in to buy UMEVA+.",
                              text: "UMEVA+ is tied to your UMEVA account, so its limits follow you. Your log stays on this iPhone.")
            }
            .sheet(isPresented: $showCompare) { VESSPlusComparison() }
            .manageSubscriptionsSheet(isPresented: $showManage)
        }
        .fullScreenCover(item: $welcome) { welcome in
            PlusWelcomeView(welcome: welcome, onAskCoach: {
                openCoach()
                dismiss()
            }, onDone: { dismiss() })
        }
        .task {
            await reminders.refreshAuthorization()
            await load()
        }
    }

    private var restoreButton: some View {
        VESSSheetHeaderAction(title: "Restore", isDisabled: isWorking, action: restore)
            .accessibilityIdentifier("plus.restore")
    }

    // MARK: Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            Text("Coach, Chef and photo estimates, every day.")
                .vessTextStyle(.editorialL)
                .foregroundStyle(VESSColor.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text("Logging, recipes, pantry, grocery and Apple Health stay free.")
                .vessTextStyle(.bodyS)
                .foregroundStyle(VESSColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// "Start your free trial" and the chosen plan's timeline.
    private func trialHeader(_ trial: PlusPricing.Trial) -> some View {
        VStack(alignment: .leading, spacing: VESSSpacing.lg) {
            Text("Start your free trial")
                .vessTextStyle(.editorialL)
                .foregroundStyle(VESSColor.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            timeline(trial)
        }
    }

    /// "Everything in Free, plus" and the plan's daily limits, from the
    /// shared plan table (the same values the server's `entitlement`
    /// returns for UMEVA+): photo and menu estimates "Up to 30 a day".
    /// One card, with the radius and fill of the card rows below it;
    /// `compact` (above the plans, without a trial) packs it tighter.
    private func included(compact: Bool = false) -> some View {
        let plus = UMEVAPlusLimits.plus
        let inset = dynamicTypeSize.isAccessibilitySize ? VESSRowCard.accessibilityInset : VESSRowCard.iconInset
        return VStack(alignment: .leading, spacing: compact ? VESSSpacing.xxs : VESSSpacing.sm) {
            includedRow(Text("Photo and menu estimates · \(PlusLimitCopy.upTo(plus.photoEstimates))"))
            includedRow(Text("Coach questions · \(PlusLimitCopy.perDay(plus.coachQuestions))"))
            includedRow(Text("AI Chef recipes · \(PlusLimitCopy.perDay(plus.chefRecipes))"))
            includedRow(Text("Insights and Health patterns · all history"))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, inset)
        .padding(.trailing, dynamicTypeSize.isAccessibilitySize ? inset : VESSRowCard.chevronInset)
        .padding(.vertical, compact ? VESSSpacing.sm : VESSSpacing.md)
        .vessRowCardBackground()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("plus.included")
    }

    private func includedRow(_ text: Text) -> some View {
        // The row icon scales with the text, so at AX5 it keeps its column.
        Label { text } icon: { VESSRowIcon(systemImage: "checkmark") }
        .vessTextStyle(.bodyM)
        .foregroundStyle(VESSColor.text)
    }

    /// Free vs UMEVA+ in a sheet: a full row, easy to find and to hit.
    private var compareRow: some View {
        VESSRowGroup {
            Button { showCompare = true } label: {
                VESSListRow(title: Text("Compare Free and UMEVA+"))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("plus.compare")
        }
    }

    /// Side by side; stacked at accessibility sizes.
    private var plans: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: VESSSpacing.sm))
            : AnyLayout(HStackLayout(alignment: .top, spacing: VESSSpacing.sm))
        return layout {
            // One structure in both: price, the billing line, a secondary line.
            // Without both App Store prices: no per-month line, no badge.
            // A subscriber: no saving pitch and no plan picked to buy (the
            // view only knows that UMEVA+ is active, not which plan).
            let extras = isSubscribed ? nil : annualExtras
            VESSPlanCard(
                title: "Annual", price: Text(verbatim: price(.annual)), suffix: suffix(.annual),
                period: Text(verbatim: copy(.annual).periodLine), secondary: extras.map { Text("\(monthlyEquivalent($0.perMonth)) a month") },
                badge: extras.map { Text(verbatim: PlusPlanCopy.savingBadge($0.savingPercent, locale: priceLocale)) },
                isSelected: !isSubscribed && plan == .annual
            ) { select(.annual) }
            .accessibilityIdentifier("plus.plan.annual")
            VESSPlanCard(
                title: "Monthly", price: Text(verbatim: price(.monthly)), suffix: suffix(.monthly),
                period: Text(verbatim: copy(.monthly).periodLine),
                isSelected: !isSubscribed && plan == .monthly
            ) { select(.monthly) }
            .accessibilityIdentifier("plus.plan.monthly")
        }
        // Both cards as tall as the taller one.
        .fixedSize(horizontal: false, vertical: true)
    }

    /// "/year", read as "per year".
    private func suffix(_ option: Plan) -> Text {
        Text(verbatim: copy(option).priceSuffix).accessibilityLabel(copy(option).spokenPriceSuffix)
    }

    /// The chosen plan's trial: Today · In 5 days · In 7 days for Annual's
    /// week, Today · In 2 days · In 3 days for Monthly (the reminder's day
    /// from `PlusPricing.reminderLeadDays`; no middle step when it would be today).
    private func timeline(_ trial: PlusPricing.Trial) -> some View {
        let reminderDay = trial.days - PlusPricing.reminderLeadDays(trialDays: trial.days)
        return VStack(alignment: .leading, spacing: 0) {
            step("lock.open", Text("Today"), Text("Full UMEVA+, nothing charged"), isCurrent: true)
            if reminderDay >= 1 {
                // The reminder is promised only when VESS may send one.
                if reminders.canRemind {
                    step("bell", inDays(reminderDay), Text("We remind you the trial is ending"))
                } else {
                    step("calendar", inDays(reminderDay), Text("Cancel in Settings at least 24 hours before the trial ends"))
                }
            }
            step("checkmark.seal", inDays(trial.days),
                 plan == .annual ? Text("\(price(.annual)) a year starts, unless you cancel") : Text("\(price(.monthly)) a month starts, unless you cancel"),
                 isLast: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("plus.timeline")
    }

    /// "In 5 days" (automatic grammar agreement).
    private func inDays(_ days: Int) -> Text {
        Text(verbatim: PlusPlanCopy.inflected("In ^[\(days) day](inflect: true)"))
    }

    private func step(_ systemImage: String, _ title: Text, _ detail: Text,
                      isCurrent: Bool = false, isLast: Bool = false) -> some View {
        VESSTimelineStep(systemImage: systemImage, title: title, detail: detail,
                         isCurrent: isCurrent, isLast: isLast)
    }

    /// "No payment now" (trial only), the button and one plain line.
    private var action: some View {
        VStack(spacing: VESSSpacing.sm) {
            if showsTrial {
                Label {
                    Text("No payment now")
                } icon: {
                    Image(systemName: "checkmark").accessibilityHidden(true)
                }
                .vessTextStyle(.bodyS)
                .foregroundStyle(VESSColor.secondaryText)
                .accessibilityIdentifier("plus.noPayment")
            }
            Button(action: subscribe) {
                if isActivating {
                    Text("Activating…")
                } else if planStore.status == .signInNeeded {
                    Text("Sign in")
                } else if isSubscribed {
                    Text("You have UMEVA+")
                } else {
                    // "Start free trial", or "Subscribe for 39,99 €/year" without one.
                    Text(verbatim: copy(plan).buttonTitle)
                }
            }
            .buttonStyle(.vessPrimary)
            .contentTransition(.opacity)
            .disabled(isWorking || isSubscribed)
            .accessibilityIdentifier("plus.subscribe")

            // Testers only: a small caption under the button, apart from the legal text.
            if let tester = testerCaption {
                Text(tester)
                    .vessTextStyle(.caption)
                    .foregroundStyle(VESSColor.tertiaryText)
                    .accessibilityIdentifier("plus.tester")
            }
            if isSubscribed {
                link("Manage subscription", isLink: false) { showManage = true }
            } else {
                // "7 days free, then 39,99 € a year"; the full terms are below.
                Text(verbatim: copy(plan).summaryLine)
                    .vessTextStyle(.caption)
                    .foregroundStyle(VESSColor.secondaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity)
                    .accessibilityIdentifier("plus.summary")
            }
            if let message = message ?? statusMessage {
                Text(message)
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
                    .multilineTextAlignment(.center)
            }
        }
        .animation(reduceMotion ? nil : VESSMotion.selection, value: plan)
        .frame(maxWidth: .infinity)
    }

    /// The renewal terms (3.1.2) and "Terms of Use · Privacy Policy" on one
    /// small line, 44 pt each.
    private var terms: some View {
        VStack(spacing: VESSSpacing.xs) {
            if !isSubscribed {
                // "Billed yearly after the trial. Cancel any time in
                // Settings." and the renewal terms.
                Text(verbatim: copy(plan).disclosure)
                    .vessTextStyle(.caption)
                    .foregroundStyle(VESSColor.secondaryText)
                    .lineSpacing(VESSSpacing.xxs / 2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity)
                    .accessibilityIdentifier("plus.disclosure")
            }
            HStack(spacing: 0) {
                if let url = Self.termsURL {
                    link("Terms of Use") { openURL(url) }
                        .accessibilityIdentifier("plus.terms")
                    Text(verbatim: "·")
                        .vessTextStyle(.caption)
                        .foregroundStyle(VESSColor.tertiaryText)
                        .accessibilityHidden(true)
                }
                link("Privacy Policy") {
                    if let url = LegalLinks.privacyPolicy { openURL(url) } else { showPrivacy = true }
                }
                .accessibilityIdentifier("plus.privacy")
            }
        }
        .animation(reduceMotion ? nil : VESSMotion.selection, value: plan)
        .frame(maxWidth: .infinity)
    }

    /// Terms of Use and Privacy Policy open web pages, so VoiceOver calls them links.
    private func link(_ title: LocalizedStringResource, isLink: Bool = true, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .vessTextStyle(.caption)
                .foregroundStyle(VESSColor.secondaryText)
                .multilineTextAlignment(.center)
                .frame(minWidth: VESSHitTarget.minimum, minHeight: VESSHitTarget.minimum)
                .padding(.horizontal, VESSSpacing.xs)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRemoveTraits(isLink ? .isButton : [])
        .accessibilityAddTraits(isLink ? .isLink : [])
    }

    private func select(_ option: Plan) {
        withAnimation(reduceMotion ? nil : VESSMotion.selection) { plan = option }
    }

    // MARK: Prices

    private func price(_ option: Plan) -> String {
        if let product = products[option.productID] { return VESSFormat.groupThousands(product.displayPrice) }
        #if DEBUG
        return VESSFormat.groupThousands(option.fallbackPrice.formatted(.currency(code: "EUR")))
        #else
        // Never a price that isn't the App Store's.
        return "—"
        #endif
    }

    /// The price as shown: parsed from `displayPrice`, which StoreKit
    /// formats for the storefront, so the badge and the per-month line
    /// always agree with the big price.
    /// `nil` without a StoreKit product, except for DEBUG's fallbacks.
    private func amount(_ option: Plan) -> Decimal? {
        guard let product = products[option.productID] else {
            #if DEBUG
            return option.fallbackPrice
            #else
            return nil
            #endif
        }
        return (try? Decimal(product.displayPrice, format: product.priceFormatStyle)) ?? product.price
    }

    /// The per-month line and the saving (52, rounded down), or `nil`.
    private var annualExtras: PlusPricing.AnnualExtras? {
        PlusPricing.annualExtras(monthly: amount(.monthly), annual: amount(.annual))
    }

    /// "3,33 €": the annual price over 12 months, in the product's currency.
    private func monthlyEquivalent(_ perMonth: Decimal) -> String {
        if let product = products[Plan.annual.productID] {
            return perMonth.formatted(product.priceFormatStyle)
        }
        return perMonth.formatted(.currency(code: "EUR"))
    }

    /// The storefront's locale, so "52 %" is written like "39,99 €".
    private var priceLocale: Locale {
        products[Plan.annual.productID]?.priceFormatStyle.locale ?? .current
    }

    /// The plan's free trial: its introductory offer, while the user is
    /// eligible (`PlusPricing.trial`).
    private func trial(_ option: Plan) -> PlusPricing.Trial? {
        PlusPricing.trial(offerDays: offerDays(option), isEligible: introEligible)
    }

    /// The free introductory offer's length in days, from StoreKit.
    private func offerDays(_ option: Plan) -> Int? {
        if let product = products[option.productID] {
            return product.freeTrialPeriod?.days(from: AppClock.now, calendar: .current)
        }
        #if DEBUG
        return option.fallbackTrialDays
        #else
        // Never a trial the App Store doesn't offer.
        return nil
        #endif
    }

    private func copy(_ option: Plan) -> PlusPlanCopy {
        PlusPlanCopy(billing: option.billing, price: price(option), trial: trial(option))
    }

    // MARK: StoreKit

    private func load() async {
        if let loaded = try? await Product.products(for: Plan.allCases.map(\.productID)) {
            products = Dictionary(loaded.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        }
        // Eligibility is for the subscription group: one trial, either plan.
        if let subscription = (products[Plan.annual.productID] ?? products[Plan.monthly.productID])?.subscription {
            introEligible = await subscription.isEligibleForIntroOffer
        }
        #if DEBUG
        // Captures: someone who already used the free trial.
        if ProcessInfo.processInfo.arguments.contains("-plusTrialUsed") { introEligible = false }
        #endif
        await refreshEntitlement()
        #if DEBUG
        // Captures: the paywall as a subscriber sees it.
        if ProcessInfo.processInfo.arguments.contains("-plusSubscribed") { isSubscribed = true }
        #endif
    }

    private func refreshEntitlement() async {
        // Only the plus plan is "You have UMEVA+". A tester account's higher
        // limits aren't a subscription: it can still buy one.
        switch planStore.status {
        case .plus: isSubscribed = true
        case .tester: isSubscribed = false
        case .free, .activating, .otherAccount: isSubscribed = await PlusStore.isEntitled()
        // Signed out: not active here until the server says so.
        case .signInNeeded: isSubscribed = false
        }
    }

    /// The calm line for a purchase the server doesn't count yet.
    private var statusMessage: String? {
        switch planStore.status {
        case .activating: String(localized: "UMEVA+ is active. Updating your limits…")
        case .otherAccount: String(localized: "This UMEVA+ purchase belongs to another UMEVA account. Sign in with that account, or contact support.")
        case .signInNeeded: String(localized: "Sign in to use UMEVA+ on this iPhone.")
        case .tester, .free, .plus: nil
        }
    }

    /// "Test account · 50 / 30 / 30 a day", testers only, from the server.
    private var testerCaption: String? {
        guard case .tester = planStore.status, let response = planStore.response else { return nil }
        return String(localized: "Test account · \(response.limits.coach) / \(response.limits.photo) / \(response.limits.chef) a day")
    }

    private func subscribe() {
        // The purchase is tied to the account (appAccountToken), so the
        // server can check whose it is: signed out, sign in first.
        if planStore.status == .signInNeeded {
            // Already bought on this Apple Account: only the sign-in.
            showSignIn = true
            return
        }
        guard let userID = account.session.flatMap({ UUID(uuidString: $0.userID) }) else {
            continuesAfterSignIn = true
            showSignIn = true
            return
        }
        guard let product = products[plan.productID] else {
            message = String(localized: "Plans aren't available right now. Try again in a moment.")
            return
        }
        isWorking = true
        message = nil
        Task {
            defer { isWorking = false }
            do {
                switch try await PlusStore.purchase(product, accountToken: userID) {
                case .pending:
                    message = String(localized: "Waiting for approval. UMEVA+ starts as soon as it's approved.")
                case .cancelled:
                    break
                case .purchased(let transaction):
                    let isTrial = transaction.offer?.type == .introductory
                    var reminderAt: Date?
                    // The reminder follows the offer actually bought: 1 day
                    // before Monthly's 3 days end, 2 before Annual's week.
                    if isTrial, let days = product.freeTrialPeriod?.days(from: transaction.purchaseDate, calendar: .current) {
                        reminderAt = await reminders.scheduleTrialReminder(trialStartedAt: transaction.purchaseDate, trialDays: days,
                                                                           trialEndsAt: transaction.expirationDate,
                                                                           quiet: store.profile?.quietHours ?? .standard)
                    }
                    // "Activating…" until the server confirms, at most 5 s;
                    // B04 then shows, with its limits loading if need be.
                    isActivating = true
                    await confirmWithServer(timeout: 5)
                    isActivating = false
                    await refreshEntitlement()
                    if PlusWelcomeLedger().claim(transaction.originalID) {
                        welcome = PlusWelcome(id: transaction.originalID, isTrial: isTrial, endsAt: transaction.expirationDate,
                                              willAutoRenew: await willAutoRenew(product), reminderAt: reminderAt,
                                              limits: planStore.isPlus ? planStore.response?.limits : nil)
                    }
                }
            } catch PlusStore.PurchaseError.unverified {
                message = String(localized: "The App Store couldn't confirm the purchase. Try Restore in a moment.")
            } catch {
                message = String(localized: "The purchase didn't go through. Nothing was charged.")
            }
        }
    }

    /// Sends the purchase to the server and waits for its answer, at most
    /// `timeout` seconds (the plan store keeps retrying after that).
    private func confirmWithServer(timeout: TimeInterval) async {
        let store = planStore
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await store.sync(.purchase) }
            group.addTask { try? await Task.sleep(for: .seconds(timeout)) }
            await group.next()
            group.cancelAll()
        }
    }

    /// From the renewal info; true when StoreKit can't say.
    private func willAutoRenew(_ product: Product) async -> Bool {
        guard let statuses = try? await product.subscription?.status else { return true }
        for status in statuses {
            if case .verified(let renewal) = status.renewalInfo, renewal.currentProductID == product.id {
                return renewal.willAutoRenew
            }
        }
        return true
    }

    /// Never shows B04: that's only for a new purchase.
    private func restore() {
        isWorking = true
        message = nil
        Task {
            defer { isWorking = false }
            do {
                let restored = try await PlusStore.restore()
                await planStore.sync(.restore)
                message = restored
                    ? (planStore.isPlus ? String(localized: "UMEVA+ is active again.") : statusMessage)
                    : String(localized: "No UMEVA+ subscription was found for this Apple Account.")
            } catch {
                message = String(localized: "Restore didn't go through. Try again in a moment.")
            }
            await refreshEntitlement()
        }
    }
}

/// The paywall's scroll view, with the brand gradient above the title. Its own view,
/// so measuring the scroll view never updates `VESSPlusView`: that one reads
/// `dismiss` and declares a push, and on iOS 18 any update of it during
/// layout starts a navigation update that never ends (the app hangs).
private struct PlusScroll<Top: View, Rest: View>: View {
    let showsHero: Bool
    /// The header's ✕ and Restore. The header lives here, not on the
    /// paywall, so it can drop its title while the gradient is on screen.
    let close: () -> Void
    let restore: AnyView
    @ViewBuilder let top: Top
    @ViewBuilder let rest: Rest
    /// Where the title block starts on the screen (in the window: the
    /// paywall is always a full-screen cover), and how far the page is
    /// scrolled: together, where it starts at rest. The gradient reaches up
    /// from there to the screen's top edge, under the status bar and header.
    @State private var screenTop: CGFloat = 0
    @State private var scrolled: CGFloat = 0
    private var restTop: CGFloat { max(0, screenTop + scrolled) }
    /// Where the docked button's area starts on the screen, and the title
    /// block's own height (title, timeline and plans, without the gradient's
    /// room).
    @State private var visibleBottom: CGFloat = 0
    @State private var topHeight: CGFloat = 0

    /// The room the gradient takes above the title: what's left once the
    /// title block and the fade above the button fit, at most
    /// `VESSHero.maxSpace`; none below `VESSHero.minSpace`, so the block
    /// always fits on one screen without scrolling.
    private var heroSpace: CGFloat {
        guard showsHero, visibleBottom > 0, topHeight > 0 else { return 0 }
        let room = min(VESSHero.maxSpace, visibleBottom - VESSDock.scrollFade - restTop - topHeight)
        return room >= VESSHero.minSpace ? room.rounded(.down) : 0
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: VESSSpacing.xl) {
                VStack(alignment: .leading, spacing: VESSSpacing.xl) { top }
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { topHeight = $0 }
                    .padding(.top, heroSpace)
                    // The brand gradient, full width, up under the status
                    // bar and the header, fading out under the title. (The
                    // `PaywallHero` photo stays in the catalog, unused.)
                    .background(alignment: .top) {
                        if heroSpace > 0 {
                            VESSBrandGradient(placement: .hero)
                                .frame(height: restTop + heroSpace + VESSHero.titleOverlap)
                                .vessHeroFade()
                                .padding(.horizontal, -VESSSpacing.md)
                                .offset(y: -restTop)
                        }
                    }
                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { screenTop = $0 }
                rest
            }
            .padding(.horizontal, VESSSpacing.md)
            .padding(.top, VESSSpacing.xs)
            .padding(.bottom, VESSSpacing.xl)
        }
        // Captures only: start at the end of the page, below the fold.
        .defaultScrollAnchor(Self.startsAtEnd ? .bottom : nil)
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, offset in
            scrolled = offset
        }
        // The frame without its safe areas: it ends where the docked button's area starts.
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: {
            visibleBottom = $0
        }
        // Content scrolls under ✕ and Restore with the bar material. No
        // "UMEVA+" over the gradient: the title right under it is the heading.
        .vessSheetHeader("UMEVA+", leading: .close(close), trailing: restore, showsTitle: heroSpace == 0)
    }

    /// `-capturePaywallScrolled` (DEBUG only): screenshots of the page's end.
    private static var startsAtEnd: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-capturePaywallScrolled")
        #else
        false
        #endif
    }
}

/// The product's free introductory offer, as a `PlusPricing.Period`.
extension Product {
    var freeTrialPeriod: PlusPricing.Period? {
        guard let offer = subscription?.introductoryOffer, offer.paymentMode == .freeTrial else { return nil }
        let unit: PlusPricing.Period.Unit = switch offer.period.unit {
        case .day: .day
        case .week: .week
        case .month: .month
        case .year: .year
        @unknown default: .day
        }
        return PlusPricing.Period(value: offer.period.value, unit: unit)
    }
}

/// Keeps the trial reminder only while a trial (either plan's) is running
/// and set to renew: it's removed once the trial has converted (the latest
/// transaction is no longer the introductory offer) or auto-renew is off.
/// The statuses are the subscription group's, so the annual product's
/// cover Monthly too.
enum VESSPlusTrial {
    /// Cancels only on a definite "not in a renewing trial": when StoreKit
    /// can't answer (offline, an error), the reminder stays.
    static func reconcileReminder(_ reminders: ReminderService) async {
        if await isTrialRenewing() == false { reminders.cancelTrialReminder() }
    }

    /// `nil` when StoreKit couldn't say.
    static func isTrialRenewing() async -> Bool? {
        guard let products = try? await Product.products(for: [VESSPlusView.Plan.annual.productID]),
              let product = products.first,
              let subscription = product.subscription,
              let statuses = try? await subscription.status else { return nil }
        for status in statuses {
            guard status.state == .subscribed,
                  case .verified(let renewal) = status.renewalInfo,
                  case .verified(let transaction) = status.transaction else { continue }
            if transaction.offer?.type == .introductory && renewal.willAutoRenew { return true }
        }
        return false
    }
}

/// "Compare Free and VESS+": the limits side by side.
private struct VESSPlusComparison: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private struct Row: Identifiable {
        let title: LocalizedStringResource
        let free: String
        let plus: String
        var id: String { "\(title)" }
    }

    private var rows: [Row] {
        [
            Row(title: "AI Coach", free: perDay(\.coachQuestions, UMEVAPlusLimits.free), plus: perDay(\.coachQuestions, UMEVAPlusLimits.plus)),
            Row(title: "Photo and menu estimates", free: PlusLimitCopy.photo(UMEVAPlusLimits.free), plus: PlusLimitCopy.photo(UMEVAPlusLimits.plus)),
            Row(title: "AI Chef recipes", free: perDay(\.chefRecipes, UMEVAPlusLimits.free), plus: perDay(\.chefRecipes, UMEVAPlusLimits.plus)),
            Row(title: "Insights history", free: String(localized: "\(UMEVAPlusLimits.freeInsightsDays) days"), plus: String(localized: "All")),
            Row(title: "Health patterns", free: Self.none, plus: Self.included),
            // Always free: ticked in both columns.
            Row(title: "Logging, recipes, pantry, grocery, Apple Health", free: Self.included, plus: Self.included),
        ]
    }

    private static let included = "✓"
    private static let none = "—"

    private func perDay(_ limit: KeyPath<UMEVAPlusLimits.Tier, Int>, _ tier: UMEVAPlusLimits.Tier) -> String {
        PlusLimitCopy.perDay(tier[keyPath: limit])
    }

    /// Short values, never wrapped; ✓ as a symbol; flush with the
    /// column's trailing edge.
    private func value(_ text: String) -> some View {
        Group {
            if text == Self.included {
                Image(systemName: "checkmark")
            } else {
                Text(verbatim: text).monospacedDigit().fixedSize()
            }
        }
        .gridCellAnchor(.trailing)
    }

    /// The row reads as one: the title with both values.
    private func title(_ row: Row) -> some View {
        Text(row.title)
            .vessTextStyle(.bodyM)
            .foregroundStyle(VESSColor.text)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: dynamicTypeSize.isAccessibilitySize ? nil : VESSSize.rowHeight, alignment: .leading)
            .accessibilityValue(Text("Free: \(spoken(row.free)). UMEVA+: \(spoken(row.plus))"))
    }

    @ViewBuilder
    private func values(_ row: Row) -> some View {
        value(row.free).foregroundStyle(VESSColor.secondaryText)
            .accessibilityHidden(true)
        value(row.plus).foregroundStyle(VESSColor.text)
            .accessibilityHidden(true)
    }

    private func spoken(_ text: String) -> String {
        switch text {
        case Self.included: String(localized: "Included")
        case Self.none: String(localized: "Not included")
        default: text
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                // Feature, Free, UMEVA+: the values in their own columns.
                Grid(alignment: .leading, horizontalSpacing: VESSSpacing.md, verticalSpacing: 0) {
                    GridRow {
                        Color.clear.gridCellUnsizedAxes(.vertical)
                        Text("Free").gridColumnAlignment(.trailing)
                        Text("UMEVA+").gridColumnAlignment(.trailing)
                    }
                    .vessTextStyle(.caption)
                    .foregroundStyle(VESSColor.tertiaryText)
                    .padding(.bottom, VESSSpacing.xs)
                    .accessibilityHidden(true)
                    ForEach(rows) { row in
                        VESSHairline()
                        if dynamicTypeSize.isAccessibilitySize {
                            // Too narrow for three columns at these sizes:
                            // the feature on its own line, the values under
                            // their columns.
                            title(row)
                                .padding(.top, VESSSpacing.sm)
                            GridRow(alignment: .firstTextBaseline) {
                                Color.clear.gridCellUnsizedAxes(.vertical)
                                values(row)
                            }
                            .vessTextStyle(.bodyM)
                            .padding(.bottom, VESSSpacing.sm)
                        } else {
                            GridRow(alignment: .firstTextBaseline) {
                                title(row)
                                values(row)
                            }
                            .vessTextStyle(.bodyM)
                            .padding(.vertical, VESSSpacing.xs)
                        }
                    }
                    VESSHairline()
                }
                .padding(.horizontal, VESSSpacing.screenInset)
                .vessContentTop(VESSSpacing.md)
                    .padding(.bottom, VESSSpacing.xl)
            }
            .background(VESSColor.card)
            .vessSheetHeader("Free and UMEVA+", leading: .close { dismiss() })
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(VESSRadius.sheet)
    }
}

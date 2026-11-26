import Foundation
import Observation
import OSLog

/// UMEVA+ as the server sees it, the one source for what the app shows:
/// the plan, the expiry and the daily AI limits. The signed StoreKit
/// transactions go to the `entitlement` function, which verifies them with
/// Apple and answers, only: once at launch (and after each sign-in), after
/// a verified purchase, on `Transaction.updates`, after Restore, and back
/// in the foreground when the last answer is older than 15 minutes. Calls
/// in flight are merged; screens never start one. The last answer is kept
/// for offline display.
@Observable
final class PlanStore {
    private(set) var response: EntitlementResponse?
    /// StoreKit on this iPhone has a current UMEVA+ purchase.
    private(set) var storeKitHasPlus = false
    private(set) var isSyncing = false

    var status: EntitlementRules.Status {
        EntitlementRules.status(response: response, storeKitHasPlus: storeKitHasPlus, isSignedIn: account.isSignedIn)
    }

    /// UMEVA+ (or a tester account) on the server.
    var isPlus: Bool {
        switch status {
        case .plus, .tester: true
        case .free, .activating, .otherAccount, .signInNeeded: false
        }
    }

    @ObservationIgnored private let account: AccountStore
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let signedTransactions: () async -> [String]
    @ObservationIgnored private var syncTask: Task<Void, Never>?
    @ObservationIgnored private var retryTask: Task<Void, Never>?
    @ObservationIgnored private let now: () -> Date
    /// The account the launch call was made for (once per account).
    @ObservationIgnored private var sessionSyncedUserID: String?
    @ObservationIgnored private(set) var lastAnswerAt: Date?
    @ObservationIgnored private var lastAttemptAt: Date?
    /// Calls made since launch, for the log.
    @ObservationIgnored private(set) var callCount = 0
    private let logger = Logger(subsystem: AppLog.subsystem, category: "Plan")
    static let cacheKey = "plus.entitlement"

    init(account: AccountStore, defaults: UserDefaults = .standard,
         signedTransactions: @escaping () async -> [String] = { await PlusStore.signedEntitlements() },
         now: @escaping () -> Date = { .now }) {
        self.account = account
        self.defaults = defaults
        self.signedTransactions = signedTransactions
        self.now = now
        if account.isSignedIn, let data = defaults.data(forKey: Self.cacheKey) {
            response = try? JSONDecoder().decode(EntitlementResponse.self, from: data)
        }
    }

    /// The server's daily limit for a feature. Before the first answer it
    /// waits for the call in flight, never starts one. `nil` offline before
    /// any answer (screens then show no count).
    func limit(_ feature: AIFeature) async -> Int? {
        if response == nil, let syncTask { await syncTask.value }
        return response?.limits.value(for: feature)
    }

    /// The last known limit, without waiting.
    func knownLimit(_ feature: AIFeature) -> Int? {
        response?.limits.value(for: feature)
    }

    /// Why the plan is asked, for the log.
    enum Reason: String {
        case launch, purchase, transactionUpdate, restore, foreground, retry
    }

    /// One sync at a time; a second call waits for the one in flight.
    func sync(_ reason: Reason) async {
        if let syncTask { return await syncTask.value }
        let task = Task { await performSync(attempt: 0, reason: reason) }
        syncTask = task
        await task.value
        syncTask = nil
    }

    /// At launch and after a sign-in: once per account, however often the
    /// views that ask are rebuilt.
    func syncForSession() async {
        guard let userID = account.session?.userID else {
            reset()
            return
        }
        guard sessionSyncedUserID != userID else { return }
        sessionSyncedUserID = userID
        await sync(.launch)
    }

    /// Back in the foreground: only when the last answer is older than 15 min.
    func syncIfStale() async {
        guard account.isSignedIn,
              EntitlementRules.shouldRefreshOnForeground(lastAnswerAt: lastAnswerAt, lastAttemptAt: lastAttemptAt, now: now())
        else { return }
        await sync(.foreground)
    }

    /// Signed out or account deleted: nothing is assumed any more.
    func reset() {
        retryTask?.cancel()
        response = nil
        sessionSyncedUserID = nil
        lastAnswerAt = nil
        lastAttemptAt = nil
        storeKitHasPlus = false
        defaults.removeObject(forKey: Self.cacheKey)
    }

    private func performSync(attempt: Int, reason: Reason) async {
        let signed = await signedTransactions()
        guard account.isSignedIn else {
            reset()
            // Shown as "Sign in to use UMEVA+", never as active.
            storeKitHasPlus = !signed.isEmpty
            return
        }
        storeKitHasPlus = !signed.isEmpty
        isSyncing = true
        defer { isSyncing = false }
        lastAttemptAt = now()
        callCount += 1
        logger.notice("entitlement call \(self.callCount, privacy: .public) (\(reason.rawValue, privacy: .public))")
        do {
            let answer: EntitlementResponse = try await account.callFunction("entitlement", body: Request(signedTransactions: signed))
            lastAnswerAt = now()
            // New limits (UMEVA+ started or ended): counts kept from the old
            // plan ("0 left today") are no longer true; screens ask again.
            if response?.limits != answer.limits { Self.forgetCachedCounts() }
            response = answer
            if let data = try? JSONEncoder().encode(answer) { defaults.set(data, forKey: Self.cacheKey) }
            logger.notice("entitlement: plan \(answer.plan.rawValue, privacy: .public), limits \(answer.limits.coach, privacy: .public)/\(answer.limits.photo, privacy: .public)/\(answer.limits.chef, privacy: .public), \(signed.count, privacy: .public) transaction(s) sent")
            // Reason codes only; never the transactions.
            for rejection in answer.rejected {
                logger.notice("entitlement rejected: \(rejection.reason, privacy: .public)")
            }
        } catch {
            logger.notice("entitlement sync failed: \(String(describing: BackendError.from(error)), privacy: .private)")
        }
        scheduleRetry(after: attempt)
    }

    private func scheduleRetry(after attempt: Int) {
        retryTask?.cancel()
        guard EntitlementRules.shouldRetry(status), let delay = EntitlementRules.retryDelay(afterAttempt: attempt) else { return }
        retryTask = Task {
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            await performSync(attempt: attempt + 1, reason: .retry)
        }
    }

    /// The "N left today" counts Coach, Photo and AI Chef keep for the day.
    static let cachedCountKeys = ["coach.remaining", "photo.remaining", "chef.remaining"]

    static func forgetCachedCounts() {
        cachedCountKeys.forEach { UserDefaults.standard.set(-1, forKey: $0) }
    }

    nonisolated struct Request: Encodable, Sendable {
        let signedTransactions: [String]
        enum CodingKeys: String, CodingKey { case signedTransactions = "signed_transactions" }
    }
}

import Foundation
import Testing
@testable import VESS

@Suite("UMEVA+ from the server: entitlement mapping and retries")
struct EntitlementTests {
    private func decode(_ json: String) throws -> EntitlementResponse {
        try JSONDecoder().decode(EntitlementResponse.self, from: Data(json.utf8))
    }

    @Test("The server's answer maps: plan, product, expiry (JavaScript or Postgres time), limits, rejections")
    func mapping() throws {
        let plus = try decode(#"{"plan":"plus","product_id":"app.umeva.ios.plus.annual","expires_at":"2026-11-04T10:00:00.000Z","limits":{"coach":15,"photo":10,"chef":5},"rejected":[]}"#)
        #expect(plus.plan == .plus && plus.productID == "app.umeva.ios.plus.annual")
        #expect(plus.limits == .init(coach: 15, photo: 10, chef: 5))
        #expect(plus.limits.value(for: .chef) == 5)
        #expect(plus.expiresAt == EntitlementResponse.date(from: "2026-11-04T10:00:00Z"))
        let postgres = try decode(#"{"plan":"plus","product_id":"p","expires_at":"2026-11-04T10:00:00+00:00","limits":{"coach":15,"photo":10,"chef":5}}"#)
        #expect(postgres.expiresAt == plus.expiresAt && postgres.rejected.isEmpty)
        let free = try decode(#"{"plan":"free","product_id":null,"expires_at":null,"limits":{"coach":3,"photo":1,"chef":1},"rejected":[{"reason":"other_account"}]}"#)
        #expect(free.plan == .free && free.expiresAt == nil && free.rejected == [.init(reason: "other_account")])
        let tester = try decode(#"{"plan":"tester","limits":{"coach":50,"photo":30,"chef":30},"rejected":[]}"#)
        #expect(tester.plan == .tester)
        // The app's own cache round-trips.
        #expect(try JSONDecoder().decode(EntitlementResponse.self, from: JSONEncoder().encode(plus)) == plus)
    }

    @Test("What the app shows: the server decides; a valid StoreKit purchase the server doesn't count is 'activating'")
    func status() throws {
        let limits = EntitlementResponse.Limits(coach: 3, photo: 1, chef: 1)
        let free = EntitlementResponse(plan: .free, limits: limits)
        #expect(EntitlementRules.status(response: free, storeKitHasPlus: false) == .free)
        #expect(EntitlementRules.status(response: free, storeKitHasPlus: true) == .activating)
        #expect(EntitlementRules.status(response: nil, storeKitHasPlus: true) == .activating, "The call failed")
        let otherAccount = EntitlementResponse(plan: .free, limits: limits, rejected: [.init(reason: "other_account")])
        #expect(EntitlementRules.status(response: otherAccount, storeKitHasPlus: true) == .otherAccount)
        let plus = EntitlementResponse(plan: .plus, expiresAt: .distantFuture, limits: .init(coach: 15, photo: 10, chef: 5))
        #expect(EntitlementRules.status(response: plus, storeKitHasPlus: false) == .plus(expiresAt: .distantFuture), "Bought on another device")
        #expect(EntitlementRules.status(response: EntitlementResponse(plan: .tester, limits: limits), storeKitHasPlus: false) == .tester)
    }

    @Test("Signed out with a StoreKit purchase: 'sign in', never active or activating; signed out without one: free")
    func signedOutStatus() {
        #expect(EntitlementRules.status(response: nil, storeKitHasPlus: true, isSignedIn: false) == .signInNeeded)
        #expect(EntitlementRules.status(response: nil, storeKitHasPlus: false, isSignedIn: false) == .free)
        #expect(!EntitlementRules.shouldRetry(.signInNeeded))
    }

    @Test("Foreground: asks again only when the last answer is 15 min old; nothing before the launch call")
    func foregroundRule() {
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(!EntitlementRules.shouldRefreshOnForeground(lastAnswerAt: nil, lastAttemptAt: nil, now: t0))
        #expect(!EntitlementRules.shouldRefreshOnForeground(lastAnswerAt: t0, lastAttemptAt: t0, now: t0 + 14 * 60))
        #expect(EntitlementRules.shouldRefreshOnForeground(lastAnswerAt: t0, lastAttemptAt: t0, now: t0 + 15 * 60))
        #expect(EntitlementRules.shouldRefreshOnForeground(lastAnswerAt: nil, lastAttemptAt: t0, now: t0 + 15 * 60), "The launch call failed")
        #expect(!EntitlementRules.shouldRefreshOnForeground(lastAnswerAt: t0 + 10 * 60, lastAttemptAt: t0 + 10 * 60, now: t0 + 15 * 60))
    }

    @Test("Retries after 2 s, 10 s and 60 s while activating, then wait for the next launch")
    func backoff() {
        #expect(EntitlementRules.retryDelays == [2, 10, 60])
        #expect(EntitlementRules.retryDelay(afterAttempt: 0) == 2)
        #expect(EntitlementRules.retryDelay(afterAttempt: 1) == 10)
        #expect(EntitlementRules.retryDelay(afterAttempt: 2) == 60)
        #expect(EntitlementRules.retryDelay(afterAttempt: 3) == nil)
        #expect(EntitlementRules.shouldRetry(.activating))
        #expect(!EntitlementRules.shouldRetry(.otherAccount) && !EntitlementRules.shouldRetry(.free) && !EntitlementRules.shouldRetry(.tester))
    }
}

@MainActor
@Suite("Plan store against the mock server")
struct PlanStoreTests {
    private func defaults() -> UserDefaults {
        let name = "test.plan.\(UUID().uuidString)"
        return UserDefaults(suiteName: name) ?? .standard
    }

    private func account(_ scenario: AIMockTransport.Scenario, signedIn: Bool = true) -> AccountStore {
        AccountStore(config: SupabaseConfig(url: URL(string: "https://mock.vess.invalid")!, publishableKey: "mock", appleSignInEnabled: false),
                     transport: AIMockTransport(scenario: scenario),
                     store: MemorySessionStore(signedIn ? AIMockTransport.session : nil))
    }

    @Test("UMEVA+ on the server: plan, limits and badge come from the answer, and are cached")
    func plus() async {
        let defaults = defaults()
        let store = PlanStore(account: account(.plus), defaults: defaults, signedTransactions: { ["jws"] })
        await store.sync(.launch)
        #expect(store.isPlus)
        let plus = UMEVAPlusLimits.plus
        #expect(store.knownLimit(.coach) == plus.coachQuestions && store.knownLimit(.chef) == plus.chefRecipes)
        let reopened = PlanStore(account: account(.plus), defaults: defaults, signedTransactions: { [] })
        #expect(reopened.knownLimit(.photo) == plus.photoEstimates, "Shown offline from the cache")
    }

    @Test("A valid StoreKit purchase the server answers free for: activating, not an error")
    func activating() async {
        let store = PlanStore(account: account(.ok), defaults: defaults(), signedTransactions: { ["jws"] })
        await store.sync(.launch)
        #expect(store.status == .activating)
        #expect(!store.isPlus)
    }

    @Test("Restore while signed out: 'sign in', not plus, no server call; signing out clears what StoreKit said")
    func restoreSignedOut() async {
        let signedOut = PlanStore(account: account(.plus, signedIn: false), defaults: defaults(), signedTransactions: { ["jws"] })
        await signedOut.sync(.restore)
        #expect(signedOut.status == .signInNeeded)
        #expect(!signedOut.isPlus && signedOut.callCount == 0)

        let store = PlanStore(account: account(.ok), defaults: defaults(), signedTransactions: { ["jws"] })
        await store.sync(.launch)
        #expect(store.storeKitHasPlus)
        store.reset()
        #expect(!store.storeKitHasPlus)
    }

    @Test("Throttle: once per launch, calls in flight merged, screens never call, foreground only after 15 min")
    func throttle() async {
        final class Clock { var now = Date(timeIntervalSince1970: 1_800_000_000) }
        let clock = Clock()
        let store = PlanStore(account: account(.plus), defaults: defaults(), signedTransactions: { [] }, now: { clock.now })

        // A screen asking for a limit before any answer starts nothing.
        #expect(await store.limit(.coach) == nil)
        #expect(store.callCount == 0)

        // Launch, asked by views rebuilt several times: one call.
        await store.syncForSession()
        await store.syncForSession()
        await store.syncForSession()
        #expect(store.callCount == 1)
        #expect(await store.limit(.photo) == UMEVAPlusLimits.plus.photoEstimates && store.callCount == 1, "Read from the answer")

        // Purchase and Transaction.updates at the same moment: merged.
        async let purchase: Void = store.sync(.purchase)
        async let update: Void = store.sync(.transactionUpdate)
        _ = await (purchase, update)
        #expect(store.callCount == 2)

        // Back in the foreground: not before 15 min have passed.
        clock.now += 14 * 60
        await store.syncIfStale()
        #expect(store.callCount == 2)
        clock.now += 60
        await store.syncIfStale()
        #expect(store.callCount == 3)
        await store.syncIfStale()
        #expect(store.callCount == 3, "The answer is fresh again")
    }

    @Test("Signed out: nothing is assumed, nothing is sent")
    func signedOut() async {
        let store = PlanStore(account: account(.plus, signedIn: false), defaults: defaults(), signedTransactions: { [] })
        await store.sync(.launch)
        #expect(store.response == nil && store.status == .free)
        #expect(await store.limit(.coach) == nil)
    }
}

import Foundation
import StoreKit
import StoreKitTest
import Testing
@testable import VESS

@Suite("UMEVA+ entitlement rule")
struct PlusEntitlementRuleTests {
    private let ids: Set<String> = ["plus.monthly", "plus.annual"]
    private let now = Date(timeIntervalSince1970: 1_000_000)

    @Test("Active only when it's ours, not revoked, not expired and not upgraded")
    func rule() {
        let later = now.addingTimeInterval(3600), earlier = now.addingTimeInterval(-1)
        #expect(PlusEntitlementRules.isActive(productID: "plus.annual", productIDs: ids, revocationDate: nil, expirationDate: later, isUpgraded: false, now: now))
        #expect(!PlusEntitlementRules.isActive(productID: "other", productIDs: ids, revocationDate: nil, expirationDate: later, isUpgraded: false, now: now))
        #expect(!PlusEntitlementRules.isActive(productID: "plus.annual", productIDs: ids, revocationDate: earlier, expirationDate: later, isUpgraded: false, now: now), "Refunded")
        #expect(!PlusEntitlementRules.isActive(productID: "plus.annual", productIDs: ids, revocationDate: nil, expirationDate: earlier, isUpgraded: false, now: now), "Expired")
        #expect(!PlusEntitlementRules.isActive(productID: "plus.monthly", productIDs: ids, revocationDate: nil, expirationDate: later, isUpgraded: true, now: now), "Upgraded")
        #expect(!PlusEntitlementRules.isActive(productID: "plus.annual", productIDs: ids, revocationDate: nil, expirationDate: nil, isUpgraded: false, now: now))
    }
}

/// Against UMEVAPlusTests.storekit, a copy of VESS.storekit (Annual 39.99
/// with a free week, Monthly 6.99 with 3 free days).
@MainActor
@Suite("UMEVA+ with StoreKit Test", .serialized)
struct PlusStoreKitTests {
    /// The signed-in UMEVA user the purchase is made for.
    private let token = UUID()

    private func session() async throws -> SKTestSession {
        // A copy of VESS.storekit in the test bundle (the simulator can't read
        // the project folder). Keep the two the same.
        let session = try SKTestSession(configurationFileNamed: "UMEVAPlusTests")
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
        session.askToBuyEnabled = false
        try await startClean(session)
        return session
    }

    /// StoreKit Test clears asynchronously: in a full run the previous test's
    /// subscription can still be an entitlement, a transaction, or a used
    /// intro offer for a few seconds. Wait until the group is fresh again
    /// (no entitlement, no transactions, both plans offer their trial),
    /// clearing once more if the first wait isn't enough.
    private func startClean(_ session: SKTestSession) async throws {
        for _ in 0..<2 {
            if await waitUntil(seconds: 10, { await isFresh(session) }) { return }
            session.clearTransactions()
        }
        try #require(await isFresh(session), "StoreKit Test still has the previous test's transactions")
    }

    private func isFresh(_ session: SKTestSession) async -> Bool {
        guard session.allTransactions().isEmpty, await !PlusStore.isEntitled() else { return false }
        for plan in VESSPlusView.Plan.allCases {
            guard let product = try? await Product.products(for: [plan.productID]).first,
                  await product.subscription?.isEligibleForIntroOffer == true else { return false }
        }
        return true
    }

    /// Waits until the session itself has recorded `id`: expiring or approving
    /// before then acts on nothing (the purchase call returns first).
    private func recorded(_ session: SKTestSession, _ id: UInt64) async throws {
        let found = await waitUntil { session.allTransactions().contains { UInt64($0.identifier) == id } }
        try #require(found, "StoreKit Test never recorded transaction \(id)")
    }

    /// On a device, the first run after an install can find no products for
    /// a moment while the test session starts; try for up to 3 s.
    private func product(_ plan: VESSPlusView.Plan) async throws -> Product {
        for _ in 0..<10 {
            if let product = try await Product.products(for: [plan.productID]).first { return product }
            try await Task.sleep(for: .milliseconds(300))
        }
        return try #require(try await Product.products(for: [plan.productID]).first)
    }

    @Test("Annual starts with the free week and unlocks UMEVA+")
    func trial() async throws {
        let session = try await session()
        defer { session.clearTransactions() }
        guard case .purchased(let transaction) = try await PlusStore.purchase(try await product(.annual), accountToken: token) else {
            Issue.record("Not purchased"); return
        }
        #expect(transaction.offer?.type == Transaction.OfferType.introductory)
        #expect(transaction.appAccountToken == token, "Tied to the UMEVA account the server checks")
        #expect(await PlusStore.isEntitled())
    }

    @Test("The products: 39,99 € a year with a free week, 6,99 € a month with 3 free days", arguments: [
        (VESSPlusView.Plan.annual, Decimal(string: "39.99")!, PlusPricing.Period(value: 1, unit: .week), 7),
        (VESSPlusView.Plan.monthly, Decimal(string: "6.99")!, PlusPricing.Period(value: 3, unit: .day), 3),
    ])
    func products(plan: VESSPlusView.Plan, price: Decimal, period: PlusPricing.Period, days: Int) async throws {
        let session = try await session()
        defer { session.clearTransactions() }
        let product = try await product(plan)
        // What the paywall reads: the display price, parsed in its own
        // format (StoreKit Test's `price` drops the cents in the AUT
        // storefront: 39, not 39.99).
        #expect(try Decimal(product.displayPrice, format: product.priceFormatStyle) == price, "\(product.displayPrice)")
        #expect(product.freeTrialPeriod == period)
        #expect(product.freeTrialPeriod?.days(from: .now, calendar: .current) == days)
    }

    @Test("Each plan: the free trial first, then a renewal that's paid, on the same subscription", arguments: VESSPlusView.Plan.allCases)
    func trialThenRenewal(plan: VESSPlusView.Plan) async throws {
        let session = try await session()
        defer { session.clearTransactions() }
        let product = try await product(plan)
        #expect(await product.subscription?.isEligibleForIntroOffer == true, "Eligible before any purchase")
        guard case .purchased(let trial) = try await PlusStore.purchase(product, accountToken: token) else {
            Issue.record("Not purchased"); return
        }
        #expect(trial.offer?.type == Transaction.OfferType.introductory, "Starts with the free trial")
        #expect(await PlusStore.isEntitled())

        try session.forceRenewalOfSubscription(productIdentifier: plan.productID)
        let renewed = try await latestTransaction(plan, after: trial.id)
        #expect(renewed.offer == nil, "The renewal is the paid period, not the trial")
        #expect(renewed.originalID == trial.originalID)
        #expect(await PlusStore.isEntitled())
    }

    @Test("After one trial, neither plan offers another (one trial per subscription group)")
    func oneTrial() async throws {
        let session = try await session()
        defer { session.clearTransactions() }
        guard case .purchased(let transaction) = try await PlusStore.purchase(try await product(.monthly), accountToken: token) else {
            Issue.record("Not purchased"); return
        }
        try await recorded(session, transaction.id)
        #expect(await waitUntil { await (try? await product(.annual))?.subscription?.isEligibleForIntroOffer == false })
        #expect(await (try? await product(.monthly))?.subscription?.isEligibleForIntroOffer == false)
    }

    @Test("A renewal keeps the same original transaction and stays active")
    func renewal() async throws {
        let session = try await session()
        defer { session.clearTransactions() }
        guard case .purchased(let first) = try await PlusStore.purchase(try await product(.monthly), accountToken: token) else {
            Issue.record("Not purchased"); return
        }
        try session.forceRenewalOfSubscription(productIdentifier: VESSPlusView.Plan.monthly.productID)
        let renewed = try await latestTransaction(.monthly, after: first.id)
        #expect(renewed.originalID == first.originalID)
        #expect(await PlusStore.isEntitled())
    }

    @Test("A refund revokes it")
    func refund() async throws {
        let session = try await session()
        defer { session.clearTransactions() }
        guard case .purchased(let transaction) = try await PlusStore.purchase(try await product(.monthly), accountToken: token) else {
            Issue.record("Not purchased"); return
        }
        try session.refundTransaction(identifier: UInt(transaction.id))
        #expect(await waitUntil { await !PlusStore.isEntitled() })
    }

    @Test("An expired subscription doesn't unlock it")
    func expiry() async throws {
        let session = try await session()
        defer { session.clearTransactions() }
        guard case .purchased(let transaction) = try await PlusStore.purchase(try await product(.monthly), accountToken: token) else {
            Issue.record("Not purchased"); return
        }
        try await recorded(session, transaction.id)
        #expect(await PlusStore.isEntitled(), "Active before it expires")
        try session.expireSubscription(productIdentifier: VESSPlusView.Plan.monthly.productID)
        #expect(await waitUntil { await !PlusStore.isEntitled() })
    }

    @Test("Ask to Buy is pending and unlocks nothing until approved")
    func askToBuy() async throws {
        let session = try await session()
        defer { session.clearTransactions() }
        session.askToBuyEnabled = true
        guard case .pending = try await PlusStore.purchase(try await product(.monthly), accountToken: token) else {
            Issue.record("Not pending"); return
        }
        #expect(await !PlusStore.isEntitled())
        #expect(await waitUntil { session.allTransactions().contains { $0.pendingAskToBuyConfirmation } })
        let pending = try #require(session.allTransactions().first { $0.pendingAskToBuyConfirmation })
        try session.approveAskToBuyTransaction(identifier: pending.identifier)
        #expect(await waitUntil { await PlusStore.isEntitled() })
    }

    // MARK: Helpers

    private func latestTransaction(_ plan: VESSPlusView.Plan, after id: UInt64) async throws -> Transaction {
        for _ in 0..<50 {
            if case .verified(let transaction) = await Transaction.latest(for: plan.productID), transaction.id != id {
                return transaction
            }
            try await Task.sleep(for: .milliseconds(100))
        }
        throw CancellationError()
    }

    /// StoreKit Test applies some changes asynchronously.
    private func waitUntil(seconds: Int = 5, _ condition: () async -> Bool) async -> Bool {
        for _ in 0..<(seconds * 10) {
            if await condition() { return true }
            try? await Task.sleep(for: .milliseconds(100))
        }
        return false
    }
}

import Foundation
import Observation
import OSLog

/// The `prices` request (Redesign/docs/PRICES-API.md): the country code and
/// the items. Nothing else.
nonisolated struct PricesRequest: Encodable, Equatable, Sendable {
    nonisolated struct Item: Encodable, Equatable, Sendable {
        let id: String
        var barcode: String?
        var usdaNDB: String?
        var usdaDescription: String?
        /// Normalised, for foods with no barcode or USDA number.
        var name: String?
        let grams: Double

        enum CodingKeys: String, CodingKey {
            case id, barcode, name, grams
            case usdaNDB = "usda_ndb"
            case usdaDescription = "usda_description"
        }
    }

    let country: String
    let items: [Item]

    static let maxItems = 100
    static let maxGrams = 100_000.0
}

/// `200` from `prices`.
nonisolated struct PricesResponse: Decodable, Sendable {
    nonisolated struct Item: Decodable, Sendable {
        let id: String
        let status: String
        let amount: Double?
        let basis: PriceQuote.Basis?
        let unitGrams: Double?
        let source: PriceQuote.Source?
        let reports: Int?
        let confidence: PriceQuote.Confidence?
        let asOf: String?

        enum CodingKeys: String, CodingKey {
            case id, status, amount, basis, source, reports, confidence
            case unitGrams = "unit_grams"
            case asOf = "as_of"
        }
    }

    let currency: String
    let cacheSeconds: Int?
    let items: [Item]

    enum CodingKeys: String, CodingKey {
        case currency, items
        case cacheSeconds = "cache_seconds"
    }

    /// Each priced item's quote by `id`. Unknown items, and "ok" items
    /// missing a field, aren't in it.
    var quotes: [String: PriceQuote] {
        var result: [String: PriceQuote] = [:]
        for item in items where item.status == "ok" {
            guard let amount = item.amount, amount >= 0, let basis = item.basis, let source = item.source,
                  let confidence = item.confidence else { continue }
            result[item.id] = PriceQuote(amount: amount, basis: basis, unitGrams: item.unitGrams, source: source,
                                         reports: item.reports, confidence: confidence, asOf: item.asOf, currency: currency)
        }
        return result
    }
}

/// Approximate prices, kept on this iPhone per country and item. Asked only
/// with an account, while prices aren't hidden, for items missing or
/// expired; on an error the cached ones (up to 30 days) stay.
@Observable
final class PriceStore {
    nonisolated struct Cached: Codable, Equatable, Sendable {
        /// `nil`: the server had no price.
        var quote: PriceQuote?
        var fetchedAt: Date
        var maxAge: TimeInterval
    }

    /// "CZ|u:11457" → its price.
    private(set) var cache: [String: Cached]
    /// Items whose last request failed (offline, server error): no longer
    /// "loading", so their line goes away instead of waiting forever.
    private(set) var failed: Set<String> = []
    /// You › Where you shop › Show prices, off. Stops every request.
    var isHidden: Bool {
        didSet { defaults.set(isHidden, forKey: Self.hiddenKey) }
    }

    @ObservationIgnored private let account: AccountStore
    @ObservationIgnored private let usda: GenericFoodDatabase
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let country: () -> String?
    @ObservationIgnored private var inFlight: Set<String> = []
    @ObservationIgnored private var retryAfter: Date?
    private let logger = Logger(subsystem: AppLog.subsystem, category: "Prices")

    static let cacheKey = "prices.cache"
    static let hiddenKey = "prices.hidden"
    static let defaultMaxAge: TimeInterval = 7 * 86_400
    static let unknownMaxAge: TimeInterval = 86_400
    /// Offline or on an error, prices up to this old are still shown.
    static let staleLimit: TimeInterval = 30 * 86_400
    static let errorBackoff: TimeInterval = 60

    init(account: AccountStore, usda: GenericFoodDatabase, defaults: UserDefaults = .standard,
         now: @escaping () -> Date = { .now }, country: @escaping () -> String? = { ShoppingLocation.current()?.countryCode }) {
        self.account = account
        self.usda = usda
        self.defaults = defaults
        self.now = now
        self.country = country
        self.isHidden = defaults.bool(forKey: Self.hiddenKey)
        self.cache = defaults.data(forKey: Self.cacheKey).flatMap { try? JSONDecoder().decode([String: Cached].self, from: $0) } ?? [:]
    }

    /// Prices can be shown: signed in, and not hidden.
    var isAvailable: Bool { !isHidden && account.isSignedIn }

    /// Signed out with prices on: "Sign in to see prices" in their place.
    var needsSignIn: Bool { !isHidden && !account.isSignedIn }

    /// No answer yet for this item in the current country: its line is
    /// reserved (a placeholder), so nothing jumps when the price arrives.
    func isPending(_ item: PriceItem) -> Bool {
        guard isAvailable, let country = country() else { return false }
        let key = Self.key(country, item)
        return cache[key] == nil && !failed.contains(key)
    }

    /// The cached price for the current country, up to 30 days old.
    func quote(for item: PriceItem) -> PriceQuote? {
        guard isAvailable, let country = country(), let cached = cache[Self.key(country, item)],
              now().timeIntervalSince(cached.fetchedAt) <= Self.staleLimit else { return nil }
        return cached.quote
    }

    func total(_ lines: [PriceLine]) -> PriceTotal? {
        isAvailable ? PriceRules.total(lines, quote: quote(for:)) : nil
    }

    /// Asks for the lines' items that are missing or expired, at most 100
    /// a request. Screens call it when they appear.
    func load(_ lines: [PriceLine]) async {
        guard isAvailable, let country = country() else { return }
        if let retryAfter, now() < retryAfter {
            // Still backing off: what isn't answered yet isn't loading either.
            failed.formUnion(lines.compactMap(\.item).map { Self.key(country, $0) })
            return
        }
        var due: [(item: PriceItem, grams: Double)] = []
        for line in lines {
            guard let item = line.item, let grams = line.grams, grams > 0 else { continue }
            let key = Self.key(country, item)
            guard !inFlight.contains(key), !due.contains(where: { $0.item == item }) else { continue }
            if let cached = cache[key], now().timeIntervalSince(cached.fetchedAt) < cached.maxAge { continue }
            due.append((item, min(grams, PricesRequest.maxGrams)))
        }
        guard !due.isEmpty else { return }
        await usda.load()
        let items: [PricesRequest.Item] = due.compactMap { entry in
            switch entry.item {
            case .barcode(let code):
                return PricesRequest.Item(id: entry.item.id, barcode: code, grams: entry.grams)
            case .usda(let ndb):
                guard let food = usda.food(ndb: ndb) else { return nil }
                return PricesRequest.Item(id: entry.item.id, usdaNDB: ndb, usdaDescription: String(food.name.prefix(200)), grams: entry.grams)
            case .name(let name):
                return PricesRequest.Item(id: entry.item.id, name: name, grams: entry.grams)
            }
        }
        let keys = items.map { "\(country)|\($0.id)" }
        inFlight.formUnion(keys)
        defer { inFlight.subtract(keys) }
        for start in stride(from: 0, to: items.count, by: PricesRequest.maxItems) {
            let batch = Array(items[start..<min(start + PricesRequest.maxItems, items.count)])
            do {
                let response: PricesResponse = try await account.callFunction("prices", body: PricesRequest(country: country, items: batch))
                let quotes = response.quotes
                let fetchedAt = now()
                let maxAge = response.cacheSeconds.map(TimeInterval.init) ?? Self.defaultMaxAge
                for item in batch {
                    failed.remove("\(country)|\(item.id)")
                    let quote = quotes[item.id]
                    cache["\(country)|\(item.id)"] = Cached(quote: quote, fetchedAt: fetchedAt, maxAge: quote == nil ? min(Self.unknownMaxAge, maxAge) : maxAge)
                }
            } catch {
                logger.error("prices failed: \(String(describing: error), privacy: .private)")
                retryAfter = now().addingTimeInterval(Self.errorBackoff)
                failed.formUnion(items[start...].map { "\(country)|\($0.id)" })
                break
            }
        }
        save()
    }

    /// Delete all data.
    func clear() {
        cache = [:]
        defaults.removeObject(forKey: Self.cacheKey)
    }

    private func save() {
        let limit = now().addingTimeInterval(-Self.staleLimit)
        cache = cache.filter { $0.value.fetchedAt >= limit }
        if let data = try? JSONEncoder().encode(cache) { defaults.set(data, forKey: Self.cacheKey) }
    }

    private static func key(_ country: String, _ item: PriceItem) -> String {
        "\(country)|\(item.id)"
    }
}

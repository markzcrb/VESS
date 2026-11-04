import Foundation

/// Swap candidates for the product check, per category and shopping country,
/// kept for 7 days: one small JSON file per pair in Caches (the system may
/// clear it; the next check fetches again).
nonisolated struct SwapCandidateCache: Sendable {
    static let maxAge: TimeInterval = 7 * 86_400

    private struct Entry: Codable {
        var fetchedAt: Date
        var products: [ProductFacts]
    }

    let directory: URL

    init(directory: URL = URL.cachesDirectory.appending(path: "product-swaps", directoryHint: .isDirectory)) {
        self.directory = directory
    }

    /// The cached products, if younger than 7 days.
    func products(category: String, countryTag: String?, now: Date) -> [ProductFacts]? {
        guard let data = try? Data(contentsOf: fileURL(category: category, countryTag: countryTag)),
              let entry = try? JSONDecoder().decode(Entry.self, from: data),
              now.timeIntervalSince(entry.fetchedAt) < Self.maxAge
        else { return nil }
        return entry.products
    }

    func store(_ products: [ProductFacts], category: String, countryTag: String?, now: Date) {
        guard let data = try? JSONEncoder().encode(Entry(fetchedAt: now, products: products)) else { return }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? data.write(to: fileURL(category: category, countryTag: countryTag), options: .atomic)
    }

    /// Delete all data: the categories scanned and the country are in the names.
    func clear() {
        try? FileManager.default.removeItem(at: directory)
    }

    private func fileURL(category: String, countryTag: String?) -> URL {
        let key = "\(category)|\(countryTag ?? "any")"
        let name = key.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? key.filter(\.isLetter)
        return directory.appending(path: String(name.prefix(200)) + ".json")
    }
}

extension OpenFoodFactsClient {
    /// Products in `category` sold where the user shops, from the cache when
    /// it's younger than 7 days. The country is matched here, on the phone:
    /// only the category goes to Open Food Facts.
    func swapCandidates(category: String, countryTag: String?, cache: SwapCandidateCache, now: Date = .now) async throws -> [ProductFacts] {
        if let cached = cache.products(category: category, countryTag: countryTag, now: now) {
            return cached
        }
        let products = try await products(inCategory: category)
            .filter { product in countryTag.map(product.countryTags.contains) ?? true }
        cache.store(products, category: category, countryTag: countryTag, now: now)
        return products
    }
}

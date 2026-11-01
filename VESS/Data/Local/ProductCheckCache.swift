import Foundation

/// The last product check for each barcode, so a product scanned before
/// still shows its check offline. One small JSON file per barcode in
/// Caches (the system may clear it; then the check needs a connection).
/// "Delete all data" removes it.
nonisolated struct ProductCheckCache: Sendable {
    nonisolated struct Entry: Codable, Equatable, Sendable {
        var savedAt: Date
        var product: ProductFacts
    }

    let directory: URL

    init(directory: URL = Self.defaultDirectory) {
        self.directory = directory
    }

    static let defaultDirectory = URL.cachesDirectory.appending(path: "product-checks", directoryHint: .isDirectory)

    func entry(barcode: String) -> Entry? {
        guard let url = fileURL(barcode: barcode),
              let data = try? Data(contentsOf: url)
        else { return nil }
        return try? JSONDecoder().decode(Entry.self, from: data)
    }

    /// Saved under the barcode as scanned, which Open Food Facts may report
    /// in another form (leading zeros).
    func store(_ product: ProductFacts, barcode: String, now: Date) {
        guard let url = fileURL(barcode: barcode),
              let data = try? JSONEncoder().encode(Entry(savedAt: now, product: product))
        else { return }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }

    func clear() {
        try? FileManager.default.removeItem(at: directory)
    }

    /// Digits only: a barcode never names another path.
    private func fileURL(barcode: String) -> URL? {
        let digits = barcode.filter { $0.isASCII && $0.isNumber }
        guard !digits.isEmpty, digits.count == barcode.count else { return nil }
        return directory.appending(path: digits + ".json")
    }
}

/// A product check as shown: fresh, or the saved one when Open Food Facts
/// can't be reached.
nonisolated struct ProductCheckLookup: Equatable, Sendable {
    let product: ProductFacts
    /// Set when the check is the saved one: why the fresh one failed (the
    /// existing offline message) and when it was saved.
    let unavailable: FoodProviderError?
    let savedAt: Date?
}

extension OpenFoodFactsClient {
    /// The product check for `barcode`, saved for next time. When Open Food
    /// Facts can't be reached (offline, timeout, busy, server error), the
    /// saved check for this barcode, if any. "Not found" and an invalid
    /// barcode are never answered from the cache.
    func productCheck(barcode: String, cache: ProductCheckCache) async throws -> ProductCheckLookup {
        let code = barcode.trimmingCharacters(in: .whitespaces)
        do {
            let product = try await productFacts(barcode: barcode)
            cache.store(product, barcode: code, now: product.food.createdAt) // When it was retrieved.
            return ProductCheckLookup(product: product, unavailable: nil, savedAt: nil)
        } catch let error as FoodProviderError {
            switch error {
            case .notFound, .invalidBarcode:
                throw error
            case .offline, .timedOut, .rateLimited, .server, .invalidResponse:
                guard let saved = cache.entry(barcode: code) else { throw error }
                return ProductCheckLookup(product: saved.product, unavailable: error, savedAt: saved.savedAt)
            }
        }
    }
}

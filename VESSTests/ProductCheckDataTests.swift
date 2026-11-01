import Foundation
import Testing
@testable import VESS

private enum ProductFixture {
    static let now = Date(timeIntervalSince1970: 1_800_000_000)

    static let colaJSON = """
    {"code":"5449000000996","status":"success","product":{"code":"5449000000996","product_name":"Cola",
    "brands":"Brand","quantity":"330 ml","serving_size":"330 ml","serving_quantity":330,
    "image_front_small_url":"https://images.openfoodfacts.org/images/products/544/900/000/0996/front_en.200.jpg",
    "nutriscore_grade":"E","nova_group":4,"additives_tags":["en:e150d","en:e338"],
    "allergens_tags":[],"traces_tags":["en:nuts"],"ingredients_analysis_tags":["en:palm-oil-free","en:maybe-vegan","en:vegetarian"],
    "categories_tags":["en:beverages","en:carbonated-drinks","en:colas","pt:bebidas"],
    "countries_tags":["en:slovakia","en:czech-republic"],
    "nutriments":{"energy-kcal_100g":42,"proteins_100g":0,"carbohydrates_100g":10.6,"fat_100g":0,
    "saturated-fat_100g":0,"sugars_100g":10.6,"salt_100g":0}}}
    """

    static func hit(code: String, grade: String, countries: [String]) -> String {
        let countries = countries.map { "\"\($0)\"" }.joined(separator: ",")
        return #"{"code":"\#(code)","product_name":"P\#(code)","nutriscore_grade":"\#(grade)","countries_tags":[\#(countries)],"nutriments":{"energy-kcal_100g":1}}"#
    }

    static func facts(_ fields: [String: Any]) -> ProductFacts? {
        var product: [String: Any] = ["code": "12345678", "product_name": "X"]
        product.merge(fields) { $1 }
        return OpenFoodFactsMapper.productFacts(from: product, code: nil, retrievedAt: now)
    }
}

// MARK: - Mapping

@Suite("Product check: Open Food Facts fields")
struct ProductFactsMappingTests {
    @Test("Every product check field is read as reported")
    func complete() throws {
        let json = try #require(try JSONSerialization.jsonObject(with: Data(ProductFixture.colaJSON.utf8)) as? [String: Any])
        let product = try #require(json["product"] as? [String: Any])
        let facts = try #require(OpenFoodFactsMapper.productFacts(from: product, code: nil, retrievedAt: ProductFixture.now))

        #expect(facts.food.name == "Cola")
        #expect(facts.barcode == "5449000000996")
        #expect(facts.quantity == "330 ml")
        #expect(facts.imageURL?.host() == "images.openfoodfacts.org")
        #expect(facts.nutriScore == .e)
        #expect(facts.novaGroup == 4)
        #expect(facts.additiveTags == ["en:e150d", "en:e338"])
        #expect(facts.traceTags == ["en:nuts"])
        #expect(facts.countryTags == ["en:slovakia", "en:czech-republic"])
        #expect(facts.servingQuantity == 330)
        #expect(facts.servingSize == "330 ml")
        #expect(facts.sugarsGrams == 10.6)
        #expect(facts.saltGrams == 0)
        #expect(facts.mostSpecificCategory == "en:colas")
        #expect(facts.isDrink)
        #expect(facts.palmOil == .no)
        #expect(facts.vegan == .maybe)
        #expect(facts.vegetarian == .yes)
    }

    @Test("Missing or unusable fields stay unknown, never made up")
    func missing() throws {
        let facts = try #require(ProductFixture.facts([
            "nutriscore_grade": "unknown", "nova_group": 0, "image_front_small_url": "http://insecure.example/x.jpg",
            "serving_size": "1 bar", "nutriments": ["sodium_100g": 0.4],
        ]))
        #expect(facts.nutriScore == nil)
        #expect(facts.novaGroup == nil)
        #expect(facts.imageURL == nil)
        #expect(facts.servingQuantity == nil)
        #expect(facts.servingSize == nil)
        #expect(facts.fatGrams == nil)
        #expect(facts.sugarsGrams == nil)
        #expect(facts.saltGrams?.isApproximately(1.0) == true) // From sodium × 2.5.
        #expect(facts.additiveTags.isEmpty)
        #expect(facts.mostSpecificCategory == nil)
        #expect(!facts.isDrink)
        #expect(facts.palmOil == nil)
        #expect(facts.vegan == nil)
        #expect(ProductFixture.facts(["nutriscore_grade": "not-applicable"])?.nutriScore == nil)
        #expect(ProductFixture.facts(["nova_group": "5"])?.novaGroup == nil)
        #expect(ProductFixture.facts(["nova_group": "3"])?.novaGroup == 3)
    }

    @Test("Products without a name or code are skipped")
    func unusable() {
        #expect(OpenFoodFactsMapper.productFacts(from: ["code": "123"], code: nil, retrievedAt: .now) == nil)
    }
}

// MARK: - Client

@Suite("Product check: Open Food Facts requests")
struct ProductCheckClientTests {
    private func client(_ http: StubHTTPClient) -> OpenFoodFactsClient {
        OpenFoodFactsClient(http: http, now: { ProductFixture.now }, countryTag: { "en:slovakia" })
    }

    private func queryItems(_ request: URLRequest?) -> [String: String] {
        let items = request?.url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false)?.queryItems } ?? []
        return Dictionary(items.map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { first, _ in first })
    }

    @Test("A product lookup asks for the product check's fields")
    func productFields() async throws {
        let http = StubHTTPClient(.response(status: 200, body: ProductFixture.colaJSON))
        let facts = try await client(http).productFacts(barcode: "5449000000996")
        #expect(facts.nutriScore == .e)

        let fields = Set(queryItems(http.requests.first)["fields"]?.split(separator: ",").map(String.init) ?? [])
        for field in ["product_name", "brands", "quantity", "image_front_small_url", "nutriscore_grade", "nova_group",
                      "additives_tags", "allergens_tags", "traces_tags", "ingredients_analysis_tags", "categories_tags",
                      "nutriments", "serving_quantity", "serving_size", "countries_tags"] {
            #expect(fields.contains(field), "missing \(field)")
        }
    }

    @Test("Not found and invalid barcodes behave as for logging")
    func productErrors() async {
        await #expect(throws: FoodProviderError.notFound) {
            try await client(StubHTTPClient(.response(status: 404, body: ""))).productFacts(barcode: "12345678")
        }
        await #expect(throws: FoodProviderError.invalidBarcode) {
            try await client(StubHTTPClient()).productFacts(barcode: "12")
        }
    }

    @Test("The category search sends the category, sorted by Nutri-Score, 100 a page, never the country")
    func categoryRequest() async throws {
        let body = #"{"hits":[\#(ProductFixture.hit(code: "11111111", grade: "a", countries: ["en:france"]))]}"#
        let http = StubHTTPClient(.response(status: 200, body: body))
        let products = try await client(http).products(inCategory: "en:colas")
        #expect(products.map(\.barcode) == ["11111111"])

        let request = try #require(http.requests.first)
        #expect(request.url?.host() == "search.openfoodfacts.org")
        let items = queryItems(request)
        #expect(items["q"] == #"categories_tags:"en:colas""#)
        #expect(items["sort_by"] == "nutriscore_grade")
        #expect(items["page_size"] == "100")
        #expect(request.url?.absoluteString.localizedCaseInsensitiveContains("slovakia") == false)
    }

    @Test("Swap candidates: only products sold in the user's country, cached for 7 days per category and country")
    func swapCache() async throws {
        let directory = URL.temporaryDirectory.appending(path: "swaps-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let cache = SwapCandidateCache(directory: directory)
        let body = #"{"hits":[\#(ProductFixture.hit(code: "11111111", grade: "a", countries: ["en:slovakia"])),\#(ProductFixture.hit(code: "22222222", grade: "b", countries: ["en:france"]))]}"#
        let http = StubHTTPClient(
            .response(status: 200, body: body),
            .response(status: 200, body: body),
            .response(status: 200, body: body)
        )
        let client = client(http)
        let now = ProductFixture.now

        let first = try await client.swapCandidates(category: "en:colas", countryTag: "en:slovakia", cache: cache, now: now)
        #expect(first.map(\.barcode) == ["11111111"])

        // Within 7 days: from the cache, no request.
        let cached = try await client.swapCandidates(category: "en:colas", countryTag: "en:slovakia", cache: cache, now: now.addingTimeInterval(6 * 86_400))
        #expect(cached.map(\.barcode) == ["11111111"])
        #expect(http.requests.count == 1)

        // Another country is its own entry.
        let france = try await client.swapCandidates(category: "en:colas", countryTag: "en:france", cache: cache, now: now)
        #expect(france.map(\.barcode) == ["22222222"])
        #expect(http.requests.count == 2)

        // After 7 days it's fetched again.
        _ = try await client.swapCandidates(category: "en:colas", countryTag: "en:slovakia", cache: cache, now: now.addingTimeInterval(SwapCandidateCache.maxAge))
        #expect(http.requests.count == 3)
    }
}

// MARK: - Nutrient levels

@Suite("Product check: FSA nutrient levels")
struct NutrientLevelsTests {
    @Test("At the low line is low, just above is moderate, at the high line moderate, above it high",
          arguments: NutrientLevels.Nutrient.allCases)
    func boundaries(nutrient: NutrientLevels.Nutrient) throws {
        let threshold = try #require(NutrientLevels.thresholds[nutrient])
        for isDrink in [false, true] {
            let factor = isDrink ? 0.5 : 1
            let low = threshold.low * factor
            let high = threshold.high * factor
            #expect(NutrientLevels.level(nutrient, grams: 0, isDrink: isDrink) == .low)
            #expect(NutrientLevels.level(nutrient, grams: low, isDrink: isDrink) == .low)
            #expect(NutrientLevels.level(nutrient, grams: low + 0.01, isDrink: isDrink) == .moderate)
            #expect(NutrientLevels.level(nutrient, grams: high, isDrink: isDrink) == .moderate)
            #expect(NutrientLevels.level(nutrient, grams: high + 0.01, isDrink: isDrink) == .high)
        }
    }

    @Test("The FSA numbers per 100 g")
    func table() throws {
        let fat = try #require(NutrientLevels.thresholds[.fat])
        let saturated = try #require(NutrientLevels.thresholds[.saturatedFat])
        let sugars = try #require(NutrientLevels.thresholds[.sugars])
        let salt = try #require(NutrientLevels.thresholds[.salt])
        #expect(fat == (3.0, 17.5))
        #expect(saturated == (1.5, 5.0))
        #expect(sugars == (5.0, 22.5))
        #expect(salt == (0.3, 1.5))
        #expect(NutrientLevels.drinkFactor == 0.5)
        // A drink with 12 g sugar is high (over 11.25 g); the same food would be moderate.
        #expect(NutrientLevels.level(.sugars, grams: 12, isDrink: true) == .high)
        #expect(NutrientLevels.level(.sugars, grams: 12, isDrink: false) == .moderate)
    }

    @Test("Only nutrients the product reports get a level")
    func fromProduct() throws {
        let facts = try #require(ProductFixture.facts(["nutriments": ["sugars_100g": 30, "fat_100g": 2]]))
        #expect(NutrientLevels.levels(of: facts) == [.sugars: .high, .fat: .low])
    }
}

// MARK: - Additives table

@Suite("Product check: additives table")
struct AdditivesTableTests {
    @Test("The bundled table loads, with its version")
    func loads() {
        #expect(AdditivesTable.count > 700)
        #expect(AdditivesTable.version?.count == 10) // "2026-10-30"
    }

    @Test("Lookup by Open Food Facts tag: name, functions, EFSA risk only where present")
    func lookup() throws {
        let citric = try #require(AdditivesTable.additive(tag: "en:e330"))
        #expect(citric.eNumber == "E330")
        #expect(citric.name == "Citric acid")
        #expect(citric.functions.contains("antioxidant"))
        #expect(citric.risk == nil)

        let nitrite = try #require(AdditivesTable.additive(tag: "EN:E250"))
        #expect(nitrite.name == "Sodium nitrite")
        #expect(nitrite.risk == .high)

        #expect(AdditivesTable.additive(tag: "en:e99999") == nil)
        #expect(AdditivesTable.additives(for: ["en:e330", "en:unknown", "en:e250"]).map(\.eNumber) == ["E330", "E250"])
    }
}

// MARK: - Saved checks

@Suite("Product check: saved check for offline")
struct ProductCheckCacheTests {
    private func client(_ http: StubHTTPClient) -> OpenFoodFactsClient {
        OpenFoodFactsClient(http: http, now: { ProductFixture.now }, countryTag: { "en:slovakia" })
    }

    private func cache() -> ProductCheckCache {
        ProductCheckCache(directory: URL.temporaryDirectory.appending(path: "checks-\(UUID().uuidString)"))
    }

    @Test("A fresh check is saved; offline, the saved one is shown with the reason and its date")
    func offline() async throws {
        let cache = cache()
        defer { cache.clear() }
        let http = StubHTTPClient(
            .response(status: 200, body: ProductFixture.colaJSON),
            .failure(URLError(.notConnectedToInternet)),
            .failure(URLError(.timedOut))
        )
        let client = client(http)

        let fresh = try await client.productCheck(barcode: "5449000000996", cache: cache)
        #expect(fresh.unavailable == nil)
        #expect(fresh.savedAt == nil)
        #expect(cache.entry(barcode: "5449000000996")?.savedAt == ProductFixture.now)

        let saved = try await client.productCheck(barcode: "5449000000996", cache: cache)
        #expect(saved.product == fresh.product)
        #expect(saved.unavailable == .offline)
        #expect(saved.savedAt == ProductFixture.now)

        let timedOut = try await client.productCheck(barcode: "5449000000996", cache: cache)
        #expect(timedOut.unavailable == .timedOut)
    }

    @Test("Offline without a saved check, not found and invalid barcodes are errors, never a saved check")
    func errors() async throws {
        let cache = cache()
        defer { cache.clear() }
        await #expect(throws: FoodProviderError.offline) {
            try await client(StubHTTPClient(.failure(URLError(.notConnectedToInternet)))).productCheck(barcode: "5449000000996", cache: cache)
        }

        _ = try await client(StubHTTPClient(.response(status: 200, body: ProductFixture.colaJSON))).productCheck(barcode: "5449000000996", cache: cache)
        await #expect(throws: FoodProviderError.notFound) {
            try await client(StubHTTPClient(.response(status: 404, body: ""))).productCheck(barcode: "5449000000996", cache: cache)
        }
        await #expect(throws: FoodProviderError.invalidBarcode) {
            try await client(StubHTTPClient()).productCheck(barcode: "12", cache: cache)
        }
    }

    @Test("Only digit barcodes name a file, and clear removes every saved check")
    func files() throws {
        let cache = cache()
        let product = try #require(ProductFixture.facts([:]))
        cache.store(product, barcode: "../12345678", now: ProductFixture.now)
        #expect(cache.entry(barcode: "../12345678") == nil)
        cache.store(product, barcode: "12345678", now: ProductFixture.now)
        #expect(cache.entry(barcode: "12345678")?.product == product)
        cache.clear()
        #expect(cache.entry(barcode: "12345678") == nil)
        #expect(!FileManager.default.fileExists(atPath: cache.directory.path()))
    }
}

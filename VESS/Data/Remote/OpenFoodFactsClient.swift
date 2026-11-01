import Foundation

/// Open Food Facts, read-only.
///
/// - Product lookup: `GET https://world.openfoodfacts.org/api/v3/product/{barcode}`
/// - Text search: `GET https://search.openfoodfacts.org/search?q=…` (Search-a-licious;
///   the product server has no full-text search).
///
/// Reads need no account or key, only a descriptive User-Agent. Published
/// limits are 15 product reads and 10 searches per minute per IP; the client
/// stays within them locally and also honors HTTP 429.
///
/// Data is © Open Food Facts contributors, under the Open Database License
/// (ODbL). It is community-contributed and not verified; VESS shows it as such.
/// The product check shows the small front photo, which is under CC BY-SA
/// (Open Food Facts contributors).
///
/// - Category search (swaps): Search-a-licious with `categories_tags:"…"`,
///   sorted by Nutri-Score. Only the category is sent, never the country.
actor OpenFoodFactsClient: RemoteFoodProvider {
    nonisolated let name = "Open Food Facts"

    nonisolated struct Configuration: Sendable {
        var productHost = "world.openfoodfacts.org"
        var searchHost = "search.openfoodfacts.org"
        /// Identifies the app to Open Food Facts, as their API terms require,
        /// with UMEVA's public contact page. Never a user's personal data.
        var userAgent = "UMEVA/\(OpenFoodFactsClient.appVersion) (iOS; https://umeva.app/contact)"
        var timeout: TimeInterval = 10
        var productReadsPerMinute = 15
        var searchesPerMinute = 10
    }

    nonisolated static let licenseName = "Open Database License (ODbL)"
    nonisolated static let attribution = "Product data from Open Food Facts, available under the Open Database License."

    private let configuration: Configuration
    private let http: HTTPClient
    private let now: @Sendable () -> Date
    /// Open Food Facts' tag for where the user shops ("en:czech-republic").
    private let countryTag: @Sendable () -> String?
    private var productLimiter: RateLimiter
    private var searchLimiter: RateLimiter

    init(
        configuration: Configuration = Configuration(),
        http: HTTPClient = URLSessionHTTPClient(),
        now: @escaping @Sendable () -> Date = { .now },
        countryTag: @escaping @Sendable () -> String? = { ShoppingLocation.current()?.openFoodFactsCountryTag }
    ) {
        self.configuration = configuration
        self.http = http
        self.now = now
        self.countryTag = countryTag
        self.productLimiter = RateLimiter(limit: configuration.productReadsPerMinute)
        self.searchLimiter = RateLimiter(limit: configuration.searchesPerMinute)
    }

    nonisolated static var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    /// Fields requested from the API. Keeping the list short keeps responses small.
    nonisolated static let fields = ([
        "code", "brands", "quantity",
        "serving_size", "serving_quantity", "nutriments", "nutrition_data_per",
        "allergens_tags", "nova_group", "ingredients_text", "countries_tags", "categories_tags",
        "image_front_small_url", "nutriscore_grade", "additives_tags", "traces_tags", "ingredients_analysis_tags",
    ] + OpenFoodFactsMapper.nameFields()).joined(separator: ",")

    /// The most products one category search returns.
    nonisolated static let categoryPageSize = 100

    // MARK: RemoteFoodProvider

    func product(barcode: String) async throws -> Food {
        let (product, code) = try await productObject(barcode: barcode)
        guard let food = OpenFoodFactsMapper.food(from: product, code: code, retrievedAt: now()) else {
            throw FoodProviderError.notFound
        }
        return food
    }

    func search(_ query: String, limit: Int) async throws -> [Food] {
        let trimmed = InputLimits.clamp(query.trimmingCharacters(in: .whitespacesAndNewlines), to: InputLimits.foodSearch)
        guard trimmed.count >= 2 else { return [] }
        if let wait = searchLimiter.acquire(at: now()) {
            throw FoodProviderError.rateLimited(retryAfter: wait)
        }

        var components = URLComponents()
        components.scheme = "https"
        components.host = configuration.searchHost
        components.path = "/search"
        components.queryItems = [
            URLQueryItem(name: "q", value: trimmed),
            URLQueryItem(name: "page_size", value: String(min(max(limit, 1), 50))),
            URLQueryItem(name: "fields", value: Self.fields),
        ]

        let (data, response) = try await send(components)
        guard response.statusCode == 200 else { throw Self.error(for: response) }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let hits = json["hits"] as? [[String: Any]]
        else {
            throw FoodProviderError.invalidResponse
        }
        let retrievedAt = now()
        return Self.soldFirst(hits, in: countryTag())
            .compactMap { OpenFoodFactsMapper.food(from: $0, code: nil, retrievedAt: retrievedAt) }
    }

    // MARK: Product check

    /// The product with the product check's fields.
    func productFacts(barcode: String) async throws -> ProductFacts {
        let (product, code) = try await productObject(barcode: barcode)
        guard let facts = OpenFoodFactsMapper.productFacts(from: product, code: code, retrievedAt: now()) else {
            throw FoodProviderError.notFound
        }
        return facts
    }

    /// Up to 100 products in a category ("en:colas"), best Nutri-Score first.
    /// Filtering by country, allergies and diet happens on the phone.
    func products(inCategory category: String) async throws -> [ProductFacts] {
        let tag = category.trimmingCharacters(in: .whitespaces).lowercased()
        guard !tag.isEmpty, !tag.contains("\"") else { return [] }
        if let wait = searchLimiter.acquire(at: now()) {
            throw FoodProviderError.rateLimited(retryAfter: wait)
        }

        var components = URLComponents()
        components.scheme = "https"
        components.host = configuration.searchHost
        components.path = "/search"
        components.queryItems = [
            URLQueryItem(name: "q", value: "categories_tags:\"\(tag)\""),
            URLQueryItem(name: "sort_by", value: "nutriscore_grade"),
            URLQueryItem(name: "page_size", value: String(Self.categoryPageSize)),
            URLQueryItem(name: "fields", value: Self.fields),
        ]

        let (data, response) = try await send(components)
        guard response.statusCode == 200 else { throw Self.error(for: response) }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let hits = json["hits"] as? [[String: Any]]
        else {
            throw FoodProviderError.invalidResponse
        }
        let retrievedAt = now()
        return hits.compactMap { OpenFoodFactsMapper.productFacts(from: $0, code: nil, retrievedAt: retrievedAt) }
    }

    /// The raw product object and its normalized barcode. A code Open Food
    /// Facts may hold in another form gets one more try
    /// (`BarcodeVariants`): at most 2 requests a scan, both within the
    /// rate limit. When the limit leaves no room for the second, the first
    /// answer ("not found") stands.
    private func productObject(barcode: String) async throws -> ([String: Any], String) {
        let code = barcode.filter(\.isNumber)
        guard (8...14).contains(code.count), code.count == barcode.trimmingCharacters(in: .whitespaces).count else {
            throw FoodProviderError.invalidBarcode
        }
        let codes = BarcodeVariants.lookupCodes(code)
        for (index, candidate) in codes.enumerated() {
            let isLast = index == codes.count - 1
            do {
                return try await productObject(code: candidate, isRetry: index > 0)
            } catch FoodProviderError.notFound where !isLast {
                continue
            }
        }
        throw FoodProviderError.notFound
    }

    private func productObject(code: String, isRetry: Bool) async throws -> ([String: Any], String) {
        if let wait = productLimiter.acquire(at: now()) {
            // A second try never turns "not found" into "too many lookups".
            if isRetry { throw FoodProviderError.notFound }
            throw FoodProviderError.rateLimited(retryAfter: wait)
        }

        var components = URLComponents()
        components.scheme = "https"
        components.host = configuration.productHost
        components.path = "/api/v3/product/\(code)"
        components.queryItems = [URLQueryItem(name: "fields", value: Self.fields)]

        let (data, response) = try await send(components)
        switch response.statusCode {
        case 200:
            break
        case 404:
            throw FoodProviderError.notFound
        default:
            throw Self.error(for: response)
        }

        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw FoodProviderError.invalidResponse
        }
        // v3 reports "success" / "success_with_warnings" / "failure"; v2 used 1 / 0.
        if let status = json["status"] as? String, status == "failure" { throw FoodProviderError.notFound }
        if let status = json["status"] as? Int, status == 0 { throw FoodProviderError.notFound }
        guard let product = json["product"] as? [String: Any] else { throw FoodProviderError.notFound }
        return (product, code)
    }

    /// Products sold where the user shops first, otherwise in Open Food
    /// Facts' order. Done here, so the country isn't sent to Open Food Facts.
    nonisolated static func soldFirst(_ hits: [[String: Any]], in countryTag: String?) -> [[String: Any]] {
        guard let countryTag else { return hits }
        let sold = hits.filter { ($0["countries_tags"] as? [String])?.contains(countryTag) == true }
        let others = hits.filter { ($0["countries_tags"] as? [String])?.contains(countryTag) != true }
        return sold + others
    }

    // MARK: Networking

    private func send(_ components: URLComponents) async throws -> (Data, HTTPURLResponse) {
        guard let url = components.url else { throw FoodProviderError.invalidResponse }
        var request = URLRequest(url: url, timeoutInterval: configuration.timeout)
        request.setValue(configuration.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        do {
            let (data, response) = try await http.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse else { throw FoodProviderError.invalidResponse }
            return (data, httpResponse)
        } catch let error as FoodProviderError {
            throw error
        } catch let error as URLError {
            throw Self.error(for: error)
        } catch {
            throw FoodProviderError.invalidResponse
        }
    }

    nonisolated static func error(for response: HTTPURLResponse) -> FoodProviderError {
        switch response.statusCode {
        case 404: .notFound
        case 429: .rateLimited(retryAfter: (response.value(forHTTPHeaderField: "Retry-After")).flatMap(TimeInterval.init))
        case 500...599: .server(status: response.statusCode)
        default: .invalidResponse
        }
    }

    nonisolated static func error(for error: URLError) -> FoodProviderError {
        switch error.code {
        case .timedOut: .timedOut
        case .notConnectedToInternet, .networkConnectionLost, .cannotFindHost, .cannotConnectToHost,
             .dataNotAllowed, .internationalRoamingOff, .dnsLookupFailed:
            .offline
        default: .invalidResponse
        }
    }
}

/// The forms a scanned barcode may have in Open Food Facts, best first, at
/// most two:
/// - UPC-E (8 digits, number system 0 or 1, from the camera): as scanned,
///   then expanded to UPC-A, written as 13 digits with a leading 0 (how
///   Open Food Facts stores UPC-A).
/// - UPC-A (12 digits): with the leading 0.
/// - 13 digits starting with 0: as scanned, then without it.
/// Anything else (EAN-13, EAN-8, ITF-14): as scanned.
nonisolated enum BarcodeVariants {
    static func lookupCodes(_ code: String) -> [String] {
        switch code.count {
        case 8:
            guard let upcA = upcA(fromUPCE: code) else { return [code] }
            return [code, "0" + upcA]
        case 12:
            return ["0" + code]
        case 13 where code.hasPrefix("0"):
            return [code, String(code.dropFirst())]
        default:
            return [code]
        }
    }

    /// UPC-E → UPC-A: the manufacturer and product digits by the last
    /// digit of the six; `nil` when the number system isn't 0 or 1 (an
    /// EAN-8) or the check digit doesn't match.
    static func upcA(fromUPCE code: String) -> String? {
        let digits = code.compactMap(\.wholeNumberValue)
        guard digits.count == 8, digits[0] == 0 || digits[0] == 1 else { return nil }
        let s = Array(digits[1...6])
        let body: [Int] = switch s[5] {
        case 0, 1, 2: [s[0], s[1], s[5], 0, 0, 0, 0, s[2], s[3], s[4]]
        case 3: [s[0], s[1], s[2], 0, 0, 0, 0, 0, s[3], s[4]]
        case 4: [s[0], s[1], s[2], s[3], 0, 0, 0, 0, 0, s[4]]
        default: [s[0], s[1], s[2], s[3], s[4], 0, 0, 0, 0, s[5]]
        }
        let eleven = [digits[0]] + body
        guard checkDigit(eleven) == digits[7] else { return nil }
        return (eleven + [digits[7]]).map(String.init).joined()
    }

    /// A camera read worth looking up: digits only, and for EAN-8, UPC-E,
    /// UPC-A, EAN-13 and GTIN-14 a matching check digit. A read that fails
    /// is a misread: the scanner drops it and keeps scanning, so it never
    /// shows "not found" for a code that isn't on the pack.
    static func isValidRead(_ code: String) -> Bool {
        let digits = code.compactMap(\.wholeNumberValue)
        guard !digits.isEmpty, digits.count == code.count else { return false }
        switch digits.count {
        case 8:
            return checkDigit(Array(digits.dropLast())) == digits[7] || upcA(fromUPCE: code) != nil
        case 12, 13, 14:
            return checkDigit(Array(digits.dropLast())) == digits[digits.count - 1]
        default:
            return (8...14).contains(digits.count)
        }
    }

    /// The UPC-A / EAN check digit for the digits before it.
    static func checkDigit(_ digits: [Int]) -> Int {
        // From the right: weights 3, 1, 3, …
        let sum = digits.reversed().enumerated().reduce(0) { $0 + $1.element * ($1.offset.isMultiple(of: 2) ? 3 : 1) }
        return (10 - sum % 10) % 10
    }
}

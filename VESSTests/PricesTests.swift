import Foundation
import Testing
@testable import VESS

@MainActor
@Suite("Prices")
struct PricesTests {
    private let config = SupabaseConfig(url: URL(string: "https://example.supabase.co")!, publishableKey: "pk", appleSignInEnabled: false)

    private func quote(_ amount: Double, _ basis: PriceQuote.Basis = .kg, unitGrams: Double? = nil, currency: String = "EUR") -> PriceQuote {
        PriceQuote(amount: amount, basis: basis, unitGrams: unitGrams, source: .typical, reports: nil, confidence: .medium, asOf: nil, currency: currency)
    }

    private func defaults() -> UserDefaults {
        let name = "PricesTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test("A total adds the priced lines and counts the rest as without a price; none priced shows nothing")
    func aggregation() throws {
        let quotes: [PriceItem: PriceQuote] = [
            .usda(ndb: "15015"): quote(14.90),
            .usda(ndb: "01123"): quote(0.30, .unit, unitGrams: 50),
        ]
        let lines = [
            PriceLine(item: .usda(ndb: "15015"), grams: 400),   // 5,96
            PriceLine(item: .usda(ndb: "01123"), grams: 200),   // 4 eggs: 1,20
            PriceLine(item: .usda(ndb: "99999"), grams: 100),   // no price
            PriceLine(item: nil, grams: 195),                    // skyr: no USDA food
        ]
        let total = try #require(PriceRules.total(lines) { quotes[$0] })
        #expect(abs(total.amount - 7.16) < 0.0001)
        #expect(total.currency == "EUR")
        #expect(total.unpriced == 2)
        #expect(PriceRules.total(Array(lines.suffix(2))) { quotes[$0] } == nil, "Nothing priced: nothing shown")
        // A quote in another currency (the country changed) doesn't mix in.
        let mixed = PriceRules.total(Array(lines.prefix(2))) { $0 == .usda(ndb: "01123") ? quote(7.5, .unit, unitGrams: 50, currency: "CZK") : quotes[$0] }
        #expect(mixed?.currency == "EUR" && mixed?.unpriced == 1)
    }

    @Test("Recipe lines: optional and to-taste ingredients aren't counted; label-only and typed ingredients go by name")
    func recipeLines() {
        let cod = Recipe.Ingredient(name: "Cod", quantity: 400, unit: .gram, grams: 400, source: .usda(ndb: "15015"))
        let salt = Recipe.Ingredient(name: "Salt", source: .usda(ndb: "02047"))
        let onions = Recipe.Ingredient(name: "Spring onions", quantity: 2, unit: .piece, grams: 30, source: .usda(ndb: "11291"), isOptional: true)
        let skyr = Recipe.Ingredient(name: "Skyr", quantity: 195, unit: .gram, grams: 195, source: .label("Typical label"))
        #expect(PriceRules.line(for: cod, scale: 0.5) == PriceLine(item: .usda(ndb: "15015"), grams: 200))
        #expect(PriceRules.line(for: salt, scale: 1) == nil)
        #expect(PriceRules.line(for: onions, scale: 1) == nil)
        #expect(PriceRules.line(for: skyr, scale: 1) == PriceLine(item: .name("skyr"), grams: 195))
    }

    @Test("Names are normalised as the server does, and kept to 62 characters so the id fits in 64")
    func names() {
        #expect(PriceRules.nameItem("Skyr (Icelandic), 0 %!") == .name("skyr icelandic 0"))
        #expect(PriceRules.normalisedName("  Crème\tFRAÎCHE ") == "crème fraîche")
        #expect(PriceRules.normalisedName("ﬁsh-sauce") == "fish sauce", "NFKC: the ligature is two letters")
        #expect(PriceRules.nameItem("!!!") == nil)
        let long = PriceRules.normalisedName(String(repeating: "smoked mackerel ", count: 10))
        #expect(long.utf16.count <= 62 && !long.hasSuffix(" "))
        #expect(PriceItem.name(long).id.utf16.count <= 64)
        #expect(PriceRules.line(name: "Rye crackers", quantity: 200, unit: .gram, match: { _ in nil }) == PriceLine(item: .name("rye crackers"), grams: 200))
    }

    @Test("A grocery line from a planned recipe is priced as the recipe's ingredient, pieces by its grams per piece")
    func groceryLines() {
        let eggs = Recipe.Ingredient(name: "Eggs", quantity: 2, unit: .piece, grams: 100, source: .usda(ndb: "01123"))
        #expect(PriceRules.line(name: "eggs", quantity: 6, unit: .piece, ingredients: [eggs]) { _ in nil } == PriceLine(item: .usda(ndb: "01123"), grams: 300))
        #expect(PriceRules.line(name: "Eggs", quantity: 0.5, unit: .kilogram, ingredients: [eggs]) { _ in nil }.grams == 500)
        #expect(PriceRules.line(name: "Bread", quantity: 1, unit: .piece, ingredients: [eggs]) { _ in nil } == PriceLine(item: .name("bread"), grams: nil), "By name; a piece count alone has no grams")
    }

    @Test("Prices read with ≈ in the country's currency: cents below 100, whole units above, thousands grouped")
    func formatting() {
        let germany = Locale(identifier: "de_DE"), czech = Locale(identifier: "cs_CZ")
        #expect(VESSFormat.approximatePrice(6.8, currency: "EUR", locale: germany) == "≈\u{00A0}6,80\u{00A0}€")
        #expect(VESSFormat.price(1240.4, currency: "CZK", locale: czech) == "1\u{202F}240\u{00A0}Kč")
        #expect(VESSFormat.price(24.45, currency: "CZK", locale: czech) == "24,45\u{00A0}Kč")
        #expect(VESSFormat.price(3.4, currency: "EUR", locale: Locale(identifier: "en_IE")) == "€3.40")
    }

    @Test("The mock answers as PRICES-API.md: Open Prices for barcodes, the typical table, AI estimates, unknowns")
    func mockSources() throws {
        let body = try JSONEncoder().encode(PricesRequest(country: "CZ", items: [
            .init(id: "b:8594001021000", barcode: "8594001021000", grams: 500),
            .init(id: "u:01123", usdaNDB: "01123", usdaDescription: "Egg, whole, raw, fresh", grams: 100),
            .init(id: "u:11457", usdaNDB: "11457", usdaDescription: "Spinach, raw", grams: 100),
            .init(id: "u:09040", usdaNDB: "09040", usdaDescription: "Bananas, raw", grams: 120),
            .init(id: "u:02047", usdaNDB: "02047", usdaDescription: "Salt, table", grams: 5),
            .init(id: "n:skyr", name: "skyr", grams: 150),
        ]))
        let answer = PricesMock.respond(to: body)
        #expect(answer.status == 200)
        let response = try JSONDecoder().decode(PricesResponse.self, from: JSONSerialization.data(withJSONObject: answer.body))
        #expect(response.currency == "CZK")
        #expect(response.cacheSeconds == 604_800)
        #expect(response.items.map(\.id) == ["b:8594001021000", "u:01123", "u:11457", "u:09040", "u:02047", "n:skyr"], "In request order")
        let quotes = response.quotes
        #expect(quotes["b:8594001021000"]?.source == .openPrices && quotes["b:8594001021000"]?.reports == 14)
        #expect(quotes["u:01123"]?.basis == .unit && quotes["u:01123"]?.unitGrams == 50 && quotes["u:01123"]?.amount == 7.5)
        #expect(quotes["u:11457"]?.source == .typical && quotes["u:11457"]?.confidence == .medium)
        #expect(quotes["u:09040"]?.source == .aiEstimate && quotes["u:09040"]?.confidence == .low)
        #expect(quotes["u:02047"] == nil, "Unknown")
        #expect(quotes["n:skyr"]?.source == .aiEstimate, "Names: typical table or AI estimate only")
        #expect(response.items.first { $0.id == "u:11457" }?.unitGrams == nil, "unit_grams only with the unit basis")
    }

    @Test("The mock refuses what the server refuses: bad_country, bad_items, too_many_items")
    func mockValidation() throws {
        func status(_ json: [String: Any]) throws -> (Int, String?) {
            let answer = PricesMock.respond(to: try JSONSerialization.data(withJSONObject: json))
            return (answer.status, answer.body["error"] as? String)
        }
        let item: [String: Any] = ["id": "u:11457", "usda_ndb": "11457", "usda_description": "Spinach, raw", "grams": 100]
        #expect(try status(["country": "cz", "items": [item]]) == (400, "bad_country"))
        #expect(try status(["country": "Czechia", "items": [item]]) == (400, "bad_country"))
        #expect(try status(["country": "CZ", "items": [[String: Any]]()]) == (400, "bad_items"))
        #expect(try status(["country": "CZ", "items": [item, item]]) == (400, "bad_items"), "Duplicate id")
        #expect(try status(["country": "CZ", "items": [item.merging(["barcode": "8594001021000"]) { $1 }]]) == (400, "bad_items"), "Both")
        #expect(try status(["country": "CZ", "items": [item.merging(["grams": 0]) { $1 }]]) == (400, "bad_items"))
        #expect(try status(["country": "CZ", "items": [item.filter { $0.key != "usda_description" }]]) == (400, "bad_items"))
        #expect(try status(["country": "CZ", "items": (0...100).map { item.merging(["id": "u:\($0)"]) { $1 } }]) == (400, "too_many_items"))
        #expect(try status(["country": "CZ", "items": (1...100).map { item.merging(["id": "u:\($0)"]) { $1 } }]).0 == 200, "100 is fine")
        #expect(try status(["country": "AQ", "items": [item]]) == (400, "bad_country"), "No currency for it")
        #expect(PricesMock.respond(to: Data("not json".utf8)).body["error"] as? String == "bad_items")
        let skyr: [String: Any] = ["id": "n:skyr", "name": "Skyr!", "grams": 150]
        #expect(try status(["country": "CZ", "items": [skyr]]).0 == 200)
        #expect(try status(["country": "CZ", "items": [skyr.merging(["name": "!!!"]) { $1 }]]) == (400, "bad_items"), "Empty once normalised")
        #expect(try status(["country": "CZ", "items": [skyr.merging(["name": String(repeating: "a", count: 81)]) { $1 }]]) == (400, "bad_items"))
        #expect(try status(["country": "CZ", "items": [skyr.merging(["usda_ndb": "11457", "usda_description": "Spinach, raw"]) { $1 }]]) == (400, "bad_items"), "Name and NDB")
        #expect(try status(["country": "CZ", "items": [["id": "b:1", "barcode": "123456", "grams": 1]]]).0 == 200, "6 digits, 1 gram")
        #expect(try status(["country": "CZ", "items": [["id": "b:1", "barcode": "12345", "grams": 1]]]) == (400, "bad_items"))
        #expect(try status(["country": "CZ", "items": [item.merging(["usda_ndb": "11a57"]) { $1 }]]) == (400, "bad_items"))
        #expect(try status(["country": "CZ", "items": [item.merging(["grams": true]) { $1 }]]) == (400, "bad_items"))
        #expect(try status(["country": "CZ", "items": [item]]).0 == 200)
    }

    @Test("The store sends the country and items only, with the user's JWT; caches; asks nothing hidden or signed out")
    func store() async throws {
        let response = #"{"currency":"CZK","cache_seconds":604800,"items":[{"id":"u:15015","status":"ok","amount":372.5,"basis":"kg","source":"typical","reports":null,"confidence":"medium","as_of":"2026-09-01"},{"id":"b:8594001021000","status":"unknown"}]}"#
        let transport = ScriptedTransport([(200, response)])
        let session = AuthSession(accessToken: "user-jwt", refreshToken: "r", expiresAt: Date().addingTimeInterval(3600),
                                  userID: "u1", email: "mark@example.com", provider: "email")
        let account = AccountStore(config: config, transport: transport, store: MemorySessionStore(session))
        var country = "CZ"
        let prices = PriceStore(account: account, usda: GenericFoodDatabase(), defaults: defaults(), country: { country })
        let lines = [PriceLine(item: .usda(ndb: "15015"), grams: 400), PriceLine(item: .barcode("8594001021000"), grams: 500),
                     PriceLine(item: .name("skyr"), grams: 150), PriceLine(item: nil, grams: 100)]

        #expect(prices.isPending(.usda(ndb: "15015")), "Before the answer: the line is reserved")
        await prices.load(lines)
        #expect(!prices.isPending(.usda(ndb: "15015")) && !prices.isPending(.barcode("8594001021000")), "Answered, priced or unknown")
        let request = try #require(transport.requests.first)
        #expect(request.url?.path() == "/functions/v1/prices")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer user-jwt")
        let json = try #require(try JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: Any])
        #expect(Set(json.keys) == ["country", "items"], "No city, no user data")
        #expect(json["country"] as? String == "CZ")
        let items = try #require(json["items"] as? [[String: Any]])
        #expect(Set(items[0].keys) == ["id", "usda_ndb", "usda_description", "grams"])
        #expect(items[0]["usda_description"] as? String == "Fish, cod, Atlantic, raw")
        #expect(Set(items[1].keys) == ["id", "barcode", "grams"])
        #expect(items[2]["id"] as? String == "n:skyr" && Set(items[2].keys) == ["id", "name", "grams"])

        let total = try #require(prices.total(lines))
        #expect(abs(total.amount - 149) < 0.001 && total.currency == "CZK" && total.unpriced == 3, "the unknown barcode, skyr unanswered, the line without an item")

        await prices.load(lines)
        #expect(transport.requests.count == 1, "Cached for 7 days; the unknown for a day")

        country = "DE"
        #expect(prices.total(lines) == nil, "Another country's prices aren't used")
        country = "CZ"
        prices.isHidden = true
        #expect(prices.total(lines) == nil)
        await prices.load([PriceLine(item: .usda(ndb: "11457"), grams: 100)])
        #expect(transport.requests.count == 1, "Hidden: no request")

        let signedOut = PriceStore(account: AccountStore(config: config, transport: transport, store: MemorySessionStore()),
                                   usda: GenericFoodDatabase(), defaults: defaults(), country: { "CZ" })
        await signedOut.load(lines)
        #expect(transport.requests.count == 1, "Signed out: no request")
        #expect(signedOut.needsSignIn && signedOut.total(lines) == nil, "Signed out: 'Sign in to see prices', no price, no error")
        #expect(!prices.needsSignIn, "Signed in")
        signedOut.isHidden = true
        #expect(!signedOut.needsSignIn, "Hidden: nothing at all")
    }

    @Test("On an error the store keeps what it had and shows no new prices")
    func errors() async throws {
        let transport = ScriptedTransport([(429, #"{"error":"rate_limited"}"#)])
        let account = AccountStore(config: config, transport: transport, store: MemorySessionStore(AIMockTransport.session))
        let prices = PriceStore(account: account, usda: GenericFoodDatabase(), defaults: defaults(), country: { "CZ" })
        let lines = [PriceLine(item: .barcode("8594001021000"), grams: 500)]
        #expect(prices.isPending(.barcode("8594001021000")))
        await prices.load(lines)
        #expect(prices.total(lines) == nil)
        #expect(!prices.isPending(.barcode("8594001021000")), "Offline or an error: the line goes away, it doesn't load forever")
        await prices.load(lines)
        #expect(transport.requests.count == 1, "Waits a minute before asking again")
    }
}

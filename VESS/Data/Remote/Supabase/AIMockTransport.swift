#if DEBUG
import Foundation

/// `-aiMock`: canned answers from "the server", so captures and UI tests never
/// need the network or an account. `-aiMockScenario <name>` picks one:
/// `ok` (default), `limit` (429), `offline`, `upstream` (502),
/// `notConfigured` (503), `empty` (photo finds no food), `lowConfidence`,
/// `chefConflict` (the chef's draft uses soy sauce, for the on-device check),
/// `plus` and `tester` (the entitlement's plan).
/// `-aiMockSignedOut` starts signed out; any email code but 000000 works.
nonisolated struct AIMockTransport: HTTPTransport {
    enum Scenario: String, Sendable {
        case ok, limit, offline, upstream, notConfigured, busy, empty, lowConfidence, chefConflict, plus, tester
        /// As `ok`, without the "(Sample answer.)" line: App Store screenshots.
        case screenshots
    }

    let scenario: Scenario

    static func fromLaunchArguments(_ arguments: [String]) -> AIMockTransport {
        let name = arguments.firstIndex(of: "-aiMockScenario").flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil }
        return AIMockTransport(scenario: name.flatMap(Scenario.init(rawValue:)) ?? .ok)
    }

    /// The session a signed-in mock starts with.
    static let session = AuthSession(
        accessToken: "mock-access", refreshToken: "mock-refresh",
        expiresAt: Date().addingTimeInterval(3600), userID: "00000000-0000-0000-0000-000000000001",
        email: "mark@example.com", provider: "email"
    )

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        try await Task.sleep(for: .milliseconds(450))
        let path = request.url?.path() ?? ""
        if scenario == .offline, path.contains("/functions/") { throw URLError(.notConnectedToInternet) }

        switch true {
        case path.hasSuffix("/auth/v1/otp"):
            return reply(200, [:])
        case path.hasSuffix("/auth/v1/verify"):
            let body = (try? JSONSerialization.jsonObject(with: request.httpBody ?? Data())) as? [String: Any]
            if body?["token"] as? String == "000000" {
                return reply(403, ["error_code": "otp_expired", "msg": "Token has expired or is invalid"])
            }
            return reply(200, sessionJSON(email: body?["email"] as? String ?? "mark@example.com", provider: "email"))
        case path.hasSuffix("/auth/v1/token"):
            let provider = request.url?.query()?.contains("id_token") == true ? "apple" : "email"
            return reply(200, sessionJSON(email: provider == "apple" ? "privaterelay@appleid.example" : "mark@example.com", provider: provider))
        case path.hasSuffix("/auth/v1/logout"):
            return reply(204, [:])
        case path.hasSuffix("/functions/v1/delete-account"):
            return reply(200, ["deleted": true])
        // The plan: free with the mock's own beta limits (so the canned
        // counts stay as they are), or UMEVA+ with `-aiMockScenario plus`.
        case path.hasSuffix("/functions/v1/entitlement"):
            if scenario == .plus {
                return reply(200, ["plan": "plus", "product_id": "app.umeva.ios.plus.annual", "expires_at": "2026-11-04T10:00:00.000Z",
                                   "limits": ["coach": 15, "photo": 10, "chef": 5], "rejected": [[String: String]]()])
            }
            if scenario == .tester {
                return reply(200, ["plan": "tester", "limits": ["coach": 50, "photo": 30, "chef": 30], "rejected": [[String: String]]()])
            }
            return reply(200, ["plan": "free", "limits": ["coach": 20, "photo": 10, "chef": 10], "rejected": [[String: String]]()])
        // Prices (PRICES-API.md): not an AI use, so `limit` is its own 429.
        case path.hasSuffix("/functions/v1/prices"):
            switch scenario {
            case .limit: return reply(429, ["error": "rate_limited"])
            case .notConfigured: return reply(503, ["error": "not_configured"])
            default:
                let answer = PricesMock.respond(to: request.httpBody)
                return reply(answer.status, answer.body)
            }
        case path.contains("/functions/v1/"):
            // Coach answers after 1.5 s, so the typing dots can be seen.
            if path.hasSuffix("/coach") { try? await Task.sleep(for: .seconds(1.5)) }
            return functionReply(path)
        // Today's usage: two AI Chef recipes so far, ten a day.
        case path.hasSuffix("/rest/v1/ai_usage"):
            return rawReply(200, scenario == .limit ? #"[{"count":10}]"# : #"[{"count":2}]"#)
        case path.hasSuffix("/rest/v1/rpc/ai_daily_limit"):
            return rawReply(200, "10")
        default:
            return reply(404, ["error": "not_found"])
        }
    }

    private func functionReply(_ path: String) -> (Data, HTTPURLResponse) {
        switch scenario {
        case .limit: return reply(429, ["error": "daily_limit", "remaining": 0])
        case .upstream: return reply(502, ["error": "upstream"])
        case .notConfigured: return reply(503, ["error": "not_configured"])
        case .busy: return reply(503, ["error": "service_busy"])
        default: break
        }
        if path.hasSuffix("/coach") {
            return reply(200, [
                "reply": "Protein is a little under your target so far, with dinner still to come. The miso cod you planned would bring it to about **132 g** of your 140 g.\n\n- Add skyr or edamame as a snack\n- *Water* is a little behind your usual pace\n\n[[chart:protein:7d]]\n\nLast night was close to your usual.\n\n[[chart:sleep:today]]\n[[chart:resting_hr:7d]]" + (scenario == .screenshots ? "" : "\n(Sample answer.)"),
                "remaining": 17,
            ])
        }
        if path.hasSuffix("/chef") {
            func ingredient(_ name: String, _ amount: Double, _ unit: String, _ grams: Double, _ hint: String) -> [String: Any] {
                ["name": name, "amount": amount, "unit": unit, "grams": grams, "from_pantry": true, "usda_hint": hint]
            }
            var ingredients = [
                ingredient("Jasmine rice", 150, "g", 150, "Rice, white, long-grain, regular, raw"),
                ingredient("Bok choy", 2, "piece", 250, "Cabbage, chinese (pak-choi), raw"),
                ingredient("Baby spinach", 100, "g", 100, "Spinach, raw"),
                ingredient("Eggs", 4, "piece", 200, "Egg, whole, raw, fresh"),
                ingredient("White miso", 1, "tbsp", 17, "Miso"),
                ingredient("Spring onions", 2, "piece", 30, "Onions, spring or scallions, raw"),
            ]
            if scenario == .chefConflict {
                ingredients.append(ingredient("Soy sauce", 1, "tbsp", 16, "Soy sauce made from soy and wheat (shoyu)"))
            }
            return reply(200, [
                "recipe": [
                    "name": "Bok choy, spinach and miso egg rice", "minutes": 20, "servings": 2,
                    "ingredients": ingredients,
                    "steps": [
                        "Rinse and cook the rice. Meanwhile halve the bok choy.",
                        "Whisk the miso with a splash of hot water.",
                        "Fry the eggs. Wilt the bok choy and spinach in the same pan, 2 minutes.",
                        "Spoon the greens and eggs over the rice, drizzle the miso and top with spring onions.",
                    ],
                    "tip": "Day-old rice fries best.",
                ],
                "remaining": 7,
                "estimated": true,
            ])
        }
        if path.hasSuffix("/menu") {
            if scenario == .empty {
                return reply(200, ["title": "", "dishes": [Any](), "note": "No dishes found.", "remaining": 8])
            }
            func dish(_ name: String, _ section: String, _ text: String, _ grams: Double, _ kcal: Double, _ protein: Double, _ carbs: Double, _ fat: Double,
                      _ ingredients: [String], _ allergens: [String], _ contains: [String], _ confidence: String = "medium") -> [String: Any] {
                ["name": name, "section": section, "menu_text": text, "portion_g": grams, "kcal": kcal, "protein_g": protein, "carbs_g": carbs, "fat_g": fat,
                 "ingredients": ingredients, "allergens": allergens, "contains": contains, "confidence": confidence]
            }
            // The ten dishes of M02's menu.
            return reply(200, [
                "title": "The evening menu",
                "dishes": [
                    dish("Roasted beet salad", "Appetizer", "Roasted Beet Salad (V) · 16", 250, 360, 10, 26, 24, ["Beetroot", "goat cheese", "rocket", "balsamic dressing"], ["milk"], ["dairy"]),
                    dish("Heirloom tomato bruschetta", "Appetizer", "Heirloom Tomato Bruschetta (V) · 14", 180, 320, 9, 40, 14, ["Sourdough bread", "tomatoes", "basil", "olive oil", "garlic"], ["gluten"], []),
                    dish("Beef carpaccio with arugula", "Appetizer", "Beef Carpaccio with Arugula · 22", 150, 290, 24, 3, 20, ["Beef tenderloin", "rocket", "parmesan", "olive oil", "lemon"], ["milk"], ["meat", "dairy"]),
                    dish("Moules marinières", "Appetizer", "Moules Marinières · 19", 400, 480, 36, 24, 22, ["Mussels", "white wine", "shallots", "butter", "parsley", "bread"], ["molluscs", "milk", "gluten", "sulphites"], ["molluscs", "dairy", "alcohol"]),
                    dish("Wild mushroom soup", "Appetizer", "Wild Mushroom Soup (V) · 15", 300, 260, 6, 18, 18, ["Mixed mushrooms", "cream", "onion", "stock"], ["milk", "celery"], ["dairy"]),
                    dish("Pan-seared duck breast", "Main course", "Pan-Seared Duck Breast with Cherry Port · 38", 350, 720, 44, 30, 46, ["Duck breast", "cherries", "port", "potatoes"], ["sulphites"], ["poultry", "alcohol"]),
                    dish("Grilled ribeye with herb butter", "Main course", "Grilled Ribeye Steak with Herb Butter (GF) · 46", 400, 880, 58, 20, 64, ["Ribeye steak", "herb butter", "fries"], ["milk"], ["meat", "dairy"]),
                    dish("Wild mushroom risotto", "Main course", "Wild Mushroom Risotto with Truffle Oil (V, GF) · 32", 380, 640, 14, 78, 28, ["Arborio rice", "mixed mushrooms", "parmesan", "butter", "truffle oil"], ["milk"], ["dairy"]),
                    dish("Salmon fillet with asparagus and lemon", "Main course", "Salmon Filet with Asparagus & Lemon · 36", 380, 560, 42, 14, 34, ["Salmon", "asparagus", "butter", "lemon", "potatoes"], ["fish", "milk"], ["fish", "dairy"]),
                    dish("Rack of lamb with mint sauce", "Main course", "Rack of Lamb with Mint Sauce · 48", 400, 820, 52, 22, 56, ["Lamb", "mint sauce", "potatoes", "green beans"], [], ["meat"], "low"),
                ],
                "note": "Desserts weren't listed.",
                "remaining": 9,
            ])
        }
        if path.hasSuffix("/food-photo") {
            if scenario == .empty {
                return reply(200, ["items": [Any](), "note": "No food visible.", "remaining": 8, "estimated": true])
            }
            let low = scenario == .lowConfidence
            return reply(200, [
                "items": [
                    ["name": "Grilled salmon", "amount": 150, "unit": "g", "kcal": 312, "protein_g": 34, "carbs_g": 0, "fat_g": 19, "confidence": "high"],
                    ["name": "Brown rice, cooked", "amount": 180, "unit": "g", "kcal": 202, "protein_g": 4.7, "carbs_g": 42, "fat_g": 1.6, "confidence": low ? "medium" : "high"],
                    ["name": "Sesame dressing", "amount": 15, "unit": "g", "kcal": 68, "protein_g": 0.5, "carbs_g": 2.1, "fat_g": 6.4, "confidence": low ? "low" : "medium"],
                ],
                "note": low ? "The dressing is hard to see; check its amount." : "",
                "remaining": 9,
                "estimated": true,
            ])
        }
        return reply(404, ["error": "not_found"])
    }

    private func sessionJSON(email: String, provider: String) -> [String: Any] {
        [
            "access_token": "mock-access-\(UUID().uuidString)",
            "refresh_token": "mock-refresh-\(UUID().uuidString)",
            "token_type": "bearer",
            "expires_in": 3600,
            "expires_at": Date().addingTimeInterval(3600).timeIntervalSince1970,
            "user": ["id": Self.session.userID, "email": email, "app_metadata": ["provider": provider]],
        ]
    }

    private func rawReply(_ status: Int, _ body: String) -> (Data, HTTPURLResponse) {
        let response = HTTPURLResponse(url: URL(string: "https://mock.vess.invalid")!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"])!
        return (Data(body.utf8), response)
    }

    private func reply(_ status: Int, _ body: [String: Any]) -> (Data, HTTPURLResponse) {
        let data = (try? JSONSerialization.data(withJSONObject: body)) ?? Data()
        let response = HTTPURLResponse(url: URL(string: "https://mock.vess.invalid")!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"])!
        return (data, response)
    }
}
#endif

#if DEBUG
/// The `prices` function as Redesign/docs/PRICES-API.md describes it:
/// requests are checked the same way (400 `bad_country`, `bad_items`), and
/// answers have the same shape. Barcodes come from Open Prices (14
/// reports), a few staples from the typical table, other USDA foods from an
/// AI estimate; salt and barcodes starting 400000 have no price. Amounts
/// are made-up euro prices per kg in the country's currency at a fixed rate.
nonisolated enum PricesMock {
    static func respond(to body: Data?) -> (status: Int, body: [String: Any]) {
        guard let json = body.flatMap({ try? JSONSerialization.jsonObject(with: $0) }) as? [String: Any],
              let country = json["country"] as? String, country.count == 2, country == country.uppercased(),
              ShoppingLocation.isCountry(country) else {
            return (400, ["error": "bad_country"])
        }
        guard let items = json["items"] as? [[String: Any]], (1...PricesRequest.maxItems).contains(items.count) else {
            return (400, ["error": "bad_items"])
        }
        var ids = Set<String>()
        for item in items {
            guard let id = item["id"] as? String, !id.isEmpty, id.count <= 64, ids.insert(id).inserted,
                  let grams = item["grams"] as? Double, grams > 0, grams <= PricesRequest.maxGrams else {
                return (400, ["error": "bad_items"])
            }
            let barcode = item["barcode"] as? String
            let ndb = item["usda_ndb"] as? String
            switch (barcode, ndb) {
            case (let code?, nil):
                guard [8, 12, 13].contains(code.count), code.allSatisfy(\.isNumber) else { return (400, ["error": "bad_items"]) }
            case (nil, _?):
                guard let description = item["usda_description"] as? String, !description.isEmpty, description.count <= 200 else {
                    return (400, ["error": "bad_items"])
                }
            default:
                return (400, ["error": "bad_items"])
            }
        }
        let currency = Locale(identifier: "en_\(country)").currency?.identifier ?? "EUR"
        let rate = rates[currency] ?? 1
        let answers: [[String: Any]] = items.map { item in
            let id = item["id"] as? String ?? ""
            if let code = item["barcode"] as? String {
                if code.hasPrefix("400000") { return ["id": id, "status": "unknown"] }
                return quote(id, euros: 4 + Double(seed(code) % 80) / 10, rate: rate, source: "open_prices", reports: 14, confidence: "high")
            }
            let ndb = item["usda_ndb"] as? String ?? ""
            if ndb == saltNDB { return ["id": id, "status": "unknown"] }
            if let typical = typical[ndb] {
                return quote(id, euros: typical.euros, rate: rate, source: "typical", confidence: "medium", unitGrams: typical.unitGrams)
            }
            return quote(id, euros: 2 + Double(seed(ndb) % 120) / 10, rate: rate, source: "ai_estimate", confidence: "low")
        }
        return (200, ["currency": currency, "cache_seconds": 604_800, "items": answers])
    }

    private static func quote(_ id: String, euros: Double, rate: Double, source: String, reports: Int? = nil,
                              confidence: String, unitGrams: Double? = nil) -> [String: Any] {
        var answer: [String: Any] = [
            "id": id, "status": "ok", "amount": (euros * rate * 100).rounded() / 100,
            "basis": unitGrams == nil ? "kg" : "unit", "source": source, "reports": reports ?? NSNull(),
            "confidence": confidence, "as_of": "2026-10-12",
        ]
        if let unitGrams { answer["unit_grams"] = unitGrams }
        return answer
    }

    private static func seed(_ text: String) -> Int {
        text.unicodeScalars.reduce(0) { ($0 * 31 + Int($1.value)) % 9973 }
    }

    private static let saltNDB = "02047"
    /// Euros per kg, or per piece with `unitGrams` (an egg).
    private static let typical: [String: (euros: Double, unitGrams: Double?)] = [
        "01123": (0.30, 50), "20044": (2.40, nil), "11457": (9.50, nil), "15015": (14.90, nil), "15076": (24.00, nil),
    ]
    private static let rates: [String: Double] = ["CZK": 25, "PLN": 4.3, "GBP": 0.85, "USD": 1.1, "CHF": 0.95, "SEK": 11.5]
}
#endif

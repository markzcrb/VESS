#if DEBUG
import Foundation

/// `-aiMock`: canned answers from "the server", so captures and UI tests never
/// need the network or an account. `-aiMockScenario <name>` picks one:
/// `ok` (default), `limit` (429), `slowDown` (429 slow_down, the burst
/// limit), `offline`, `upstream` (502),
/// `notConfigured` (503), `empty` (photo finds no food), `lowConfidence`,
/// `chefConflict` (the chef's draft uses soy sauce, for the on-device check),
/// `plus` and `tester` (the entitlement's plan), `otpFails` (the email code
/// can't be sent: GoTrue's 500 when the email service rejects it).
/// `-aiMockSignedOut` starts signed out; any email code but 000000 works.
nonisolated struct AIMockTransport: HTTPTransport {
    enum Scenario: String, Sendable {
        case ok, limit, slowDown, offline, upstream, notConfigured, busy, empty, lowConfidence, chefConflict, plus, tester, otpFails
        /// As `ok`, without the "(Sample answer.)" line: App Store screenshots.
        case screenshots
        /// As `screenshots`, with a Coach answer that ends at its protein
        /// chart, so the website's capture shows the whole answer (SiteCaptures).
        case site
        /// As `screenshots`, with the marketing captures' plate (salmon, rice,
        /// green salad, sesame dressing) as the photo estimate.
        case marketing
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
            if scenario == .otpFails {
                return reply(500, ["code": 500, "error_code": "unexpected_failure", "msg": "Error sending magic link email"])
            }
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
                                   "limits": ["coach": UMEVAPlusLimits.plus.coachQuestions, "photo": UMEVAPlusLimits.plus.photoEstimates,
                                              "chef": UMEVAPlusLimits.plus.chefRecipes], "rejected": [[String: String]]()])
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
        case .slowDown: return reply(429, ["error": "slow_down", "retry_after": 5])
        case .upstream: return reply(502, ["error": "upstream"])
        case .notConfigured: return reply(503, ["error": "not_configured"])
        case .busy: return reply(503, ["error": "service_busy"])
        default: break
        }
        if path.hasSuffix("/coach") {
            if scenario == .site {
                return reply(200, [
                    "reply": "Protein is a little under your target so far, with dinner still to come. The miso cod you planned would bring it to about **132 g** of your 140 g.\n\n- Add skyr or edamame as a snack\n- *Water* is a little behind your usual pace\n\n[[chart:protein:7d]]",
                    "remaining": 17,
                ])
            }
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
        // A supermarket receipt: food and drink lines only (DATA.md: pescatarian, nut-free).
        if path.hasSuffix("/receipt-scan") {
            if scenario == .empty { return reply(200, ["items": [Any](), "remaining": 8]) }
            func item(_ name: String, _ quantity: Double?, _ unit: String?) -> [String: Any] {
                var item: [String: Any] = ["name": name]
                if let quantity { item["quantity"] = quantity }
                if let unit { item["unit"] = unit }
                return item
            }
            return reply(200, [
                "items": [
                    item("Greek yoghurt", 2, "piece"), item("Salmon fillets", 400, "g"), item("Baby spinach", 1, "pack"),
                    item("Oat milk", 1, "l"), item("Cherry tomatoes", 250, "g"), item("Sourdough bread", 1, "piece"),
                    item("Bananas", nil, nil), item("", 1, "piece"),
                ],
                "remaining": 8,
            ])
        }
        if path.hasSuffix("/food-photo") {
            if scenario == .empty {
                return reply(200, ["items": [Any](), "note": "No food visible.", "remaining": 8, "estimated": true])
            }
            if scenario == .marketing {
                return reply(200, [
                    "items": [
                        ["name": "Grilled salmon", "amount": 140, "unit": "g", "kcal": 291, "protein_g": 31, "carbs_g": 0, "fat_g": 18, "confidence": "high", "drink_kind": "none", "caffeine_mg": 0, "abv_percent": 0],
                        ["name": "White rice, cooked", "amount": 180, "unit": "g", "kcal": 234, "protein_g": 4.9, "carbs_g": 51, "fat_g": 0.5, "confidence": "high", "drink_kind": "none", "caffeine_mg": 0, "abv_percent": 0],
                        ["name": "Green salad", "amount": 90, "unit": "g", "kcal": 16, "protein_g": 1.2, "carbs_g": 2.8, "fat_g": 0.2, "confidence": "high", "drink_kind": "none", "caffeine_mg": 0, "abv_percent": 0],
                        ["name": "Sesame dressing", "amount": 15, "unit": "g", "kcal": 68, "protein_g": 0.5, "carbs_g": 2.1, "fat_g": 6.4, "confidence": "medium", "drink_kind": "none", "caffeine_mg": 0, "abv_percent": 0],
                    ],
                    "note": "",
                    "remaining": 9,
                    "estimated": true,
                ])
            }
            let low = scenario == .lowConfidence
            return reply(200, [
                "items": [
                    ["name": "Grilled salmon", "amount": 150, "unit": "g", "kcal": 312, "protein_g": 34, "carbs_g": 0, "fat_g": 19, "confidence": "high", "drink_kind": "none", "caffeine_mg": 0, "abv_percent": 0],
                    ["name": "Brown rice, cooked", "amount": 180, "unit": "g", "kcal": 202, "protein_g": 4.7, "carbs_g": 42, "fat_g": 1.6, "confidence": low ? "medium" : "high", "drink_kind": "none", "caffeine_mg": 0, "abv_percent": 0],
                    ["name": "Sesame dressing", "amount": 15, "unit": "g", "kcal": 68, "protein_g": 0.5, "carbs_g": 2.1, "fat_g": 6.4, "confidence": low ? "low" : "medium", "drink_kind": "none", "caffeine_mg": 0, "abv_percent": 0],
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
/// The `prices` function as supabase/functions/prices and PRICES-API.md
/// describe it: the same checks in the same order (bad_country,
/// bad_items, too_many_items), the same currencies, names normalised the
/// same way, answers in request order. Barcodes come from Open Prices (14
/// reports), a few staples from the typical table, other USDA and name
/// items from an AI estimate; salt and barcodes starting 400000 have no
/// price. Amounts are made-up euro prices per kg at a fixed rate.
nonisolated enum PricesMock {
    static func respond(to body: Data?) -> (status: Int, body: [String: Any]) {
        guard let body, let parsed = try? JSONSerialization.jsonObject(with: body, options: [.fragmentsAllowed]) else {
            return (400, ["error": "bad_items"])
        }
        let json = parsed as? [String: Any]
        guard let country = json?["country"] as? String, country.count == 2,
              country.unicodeScalars.allSatisfy({ ("A"..."Z").contains($0) }) else {
            return (400, ["error": "bad_country"])
        }
        guard let items = json?["items"] as? [[String: Any]], !items.isEmpty else { return (400, ["error": "bad_items"]) }
        guard items.count <= PricesRequest.maxItems else { return (400, ["error": "too_many_items"]) }
        var ids = Set<String>()
        var keys: [String] = []
        for item in items {
            guard let id = item["id"] as? String, !id.isEmpty, id.utf16.count <= 64, !ids.contains(id),
                  let number = item["grams"] as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(), case let grams = number.doubleValue, grams > 0, grams <= PricesRequest.maxGrams else {
                return (400, ["error": "bad_items"])
            }
            let present = ["barcode", "usda_ndb", "name"].filter { item[$0] != nil && !(item[$0] is NSNull) }
            guard present.count == 1 else { return (400, ["error": "bad_items"]) }
            ids.insert(id)
            switch present[0] {
            case "barcode":
                guard let code = item["barcode"] as? String, (6...14).contains(code.count), code.allSatisfy({ ("0"..."9").contains($0) }) else {
                    return (400, ["error": "bad_items"])
                }
                keys.append("b:\(code)")
            case "usda_ndb":
                guard let ndb = item["usda_ndb"] as? String, (1...8).contains(ndb.count), ndb.allSatisfy({ ("0"..."9").contains($0) }),
                      let description = item["usda_description"] as? String,
                      !description.trimmingCharacters(in: .whitespaces).isEmpty, description.utf16.count <= 200 else {
                    return (400, ["error": "bad_items"])
                }
                keys.append("u:\(ndb)")
            default:
                guard let raw = item["name"] as? String else { return (400, ["error": "bad_items"]) }
                let name = serverNormalised(raw)
                guard !name.isEmpty, name.utf16.count <= 80 else { return (400, ["error": "bad_items"]) }
                keys.append("n:\(name)")
            }
        }
        guard let currency = currencies[country] else { return (400, ["error": "bad_country"]) }
        let rate = rates[currency] ?? 1
        let answers: [[String: Any]] = zip(items, keys).map { item, key in
            let id = item["id"] as? String ?? ""
            if key.hasPrefix("b:") {
                if key.hasPrefix("b:400000") { return ["id": id, "status": "unknown"] }
                return quote(id, euros: 4 + Double(seed(key) % 80) / 10, rate: rate, source: "open_prices", reports: 14, confidence: "high")
            }
            if key == "u:\(saltNDB)" { return ["id": id, "status": "unknown"] }
            if let typical = typical[key] {
                return quote(id, euros: typical.euros, rate: rate, source: "typical", confidence: "medium", unitGrams: typical.unitGrams)
            }
            return quote(id, euros: 2 + Double(seed(key) % 120) / 10, rate: rate, source: "ai_estimate", confidence: "low")
        }
        return (200, ["currency": currency, "cache_seconds": 604_800, "items": answers])
    }

    /// The server's normalisation, without the app's 62-character cap.
    private static func serverNormalised(_ raw: String) -> String {
        let folded = raw.lowercased().precomposedStringWithCompatibilityMapping
        let spaced = String(String.UnicodeScalarView(folded.unicodeScalars.map { scalar -> Unicode.Scalar in
            switch scalar.properties.generalCategory {
            case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter,
                 .decimalNumber, .letterNumber, .otherNumber: scalar
            default: " "
            }
        }))
        return spaced.split(separator: " ").joined(separator: " ")
    }

    private static func quote(_ id: String, euros: Double, rate: Double, source: String, reports: Int? = nil,
                              confidence: String, unitGrams: Double? = nil) -> [String: Any] {
        var answer: [String: Any] = [
            "id": id, "status": "ok", "amount": (euros * rate * 100).rounded() / 100,
            "basis": unitGrams == nil ? "kg" : "unit", "source": source, "reports": reports ?? NSNull(),
            "confidence": confidence, "as_of": "2026-10-12",
        ]
        // As the server: `unit_grams` only with the unit basis.
        if let unitGrams { answer["unit_grams"] = unitGrams }
        return answer
    }

    private static func seed(_ text: String) -> Int {
        text.unicodeScalars.reduce(0) { ($0 * 31 + Int($1.value)) % 9973 }
    }

    private static let saltNDB = "02047"
    /// Euros per kg, or per piece with `unitGrams` (an egg), by item key.
    private static let typical: [String: (euros: Double, unitGrams: Double?)] = [
        "u:01123": (0.30, 50), "u:20044": (2.40, nil), "u:11457": (9.50, nil), "u:15015": (14.90, nil), "u:15076": (24.00, nil),
    ]
    private static let rates: [String: Double] = ["CZK": 25, "PLN": 4.3, "GBP": 0.85, "USD": 1.1, "CHF": 0.95, "SEK": 11.5]

    /// The server's countries and currencies (supabase/functions/prices).
    private static let currencies: [String: String] = {
        var table: [String: String] = [:]
        for code in ["AT", "BE", "HR", "CY", "EE", "FI", "FR", "DE", "GR", "IE", "IT", "LV", "LT", "LU", "MT", "NL", "PT", "SK",
                     "SI", "ES", "MC", "SM", "VA", "AD", "ME", "XK"] { table[code] = "EUR" }
        let others = "CZ:CZK PL:PLN HU:HUF RO:RON BG:BGN DK:DKK SE:SEK NO:NOK IS:ISK CH:CHF LI:CHF GB:GBP UA:UAH RS:RSD BA:BAM MK:MKD AL:ALL MD:MDL GE:GEL AM:AMD TR:TRY IL:ILS US:USD CA:CAD MX:MXN BR:BRL AR:ARS CL:CLP CO:COP PE:PEN AU:AUD NZ:NZD JP:JPY KR:KRW CN:CNY HK:HKD TW:TWD SG:SGD MY:MYR TH:THB ID:IDR PH:PHP VN:VND IN:INR AE:AED SA:SAR QA:QAR ZA:ZAR EG:EGP MA:MAD KZ:KZT RU:RUB BY:BYN"
        for pair in others.split(separator: " ") {
            let parts = pair.split(separator: ":")
            table[String(parts[0])] = String(parts[1])
        }
        return table
    }()
}
#endif

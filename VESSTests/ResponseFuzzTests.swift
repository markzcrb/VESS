import Foundation
import Testing
@testable import VESS

/// Release audit 3.6: decoding never crashes on unexpected JSON from any
/// function. Each response type starts from a valid sample; every key is
/// removed or replaced with null, wrong types, huge values and huge arrays,
/// and the result is decoded and run through the app's own processing.
@MainActor
@Suite("Server responses: fuzz")
struct ResponseFuzzTests {
    private static let odd: [Any] = [
        NSNull(), "", "x", -1, 0, 1e300, -1e300, true, [Any](), [String: Any](),
        String(repeating: "ü", count: 20_000), Array(repeating: 1, count: 10_000),
    ]

    /// The sample, then one variant per key and odd value (plus a missing
    /// key), at the top level and inside the first element of each array.
    private static func variants(_ json: String) throws -> [Data] {
        let base = try #require(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
        var objects: [[String: Any]] = [base]
        func mutate(_ object: [String: Any], write: ([String: Any]) -> [String: Any]) {
            for key in object.keys {
                var removed = object
                removed.removeValue(forKey: key)
                objects.append(write(removed))
                for value in odd {
                    var changed = object
                    changed[key] = value
                    objects.append(write(changed))
                }
            }
        }
        mutate(base) { $0 }
        for (key, value) in base {
            if let array = value as? [[String: Any]], let first = array.first {
                mutate(first) { changed in var copy = base; copy[key] = [changed] + array.dropFirst(); return copy }
                var huge = base
                huge[key] = Array(repeating: first, count: 10_000)
                objects.append(huge)
            }
            if let nested = value as? [String: Any] {
                mutate(nested) { changed in var copy = base; copy[key] = changed; return copy }
                for (innerKey, innerValue) in nested {
                    if let array = innerValue as? [[String: Any]], let first = array.first {
                        mutate(first) { changed in
                            var inner = nested; inner[innerKey] = [changed]
                            var copy = base; copy[key] = inner; return copy
                        }
                    }
                }
            }
        }
        var data = try objects.map { try JSONSerialization.data(withJSONObject: $0) }
        data += [Data(), Data("null".utf8), Data("[]".utf8), Data("{".utf8), Data((0..<512).map { UInt8(($0 * 37) % 256) })]
        return data
    }

    private func each(_ json: String, _ body: (Data) -> Void) throws {
        let all = try Self.variants(json)
        #expect(all.count > 20)
        for data in all { body(data) }
    }

    private let decoder = JSONDecoder()
    private let date = Date(timeIntervalSince1970: 1_793_000_000)

    @Test("food-photo")
    func photo() throws {
        try each(PhotoDrinkTests.v11) { data in
            guard let response = try? decoder.decode(PhotoEstimateResponse.self, from: data) else { return }
            let items = PhotoEstimateRules.items(from: response)
            _ = PhotoEstimateRules.entries(items, userID: UUID(), meal: .lunch, at: date)
            _ = PhotoEstimateRules.drinkLogs(items, userID: UUID(), at: date)
            _ = PhotoEstimateRules.total(items)
        }
    }

    @Test("menu")
    func menu() throws {
        let json = #"{"title":"Menu","dishes":[{"name":"Sesame noodles","section":"Mains","menu_text":"Sesame noodles","portion_g":300,"kcal":600,"protein_g":20,"carbs_g":80,"fat_g":20,"ingredients":["noodles"],"allergens":["sesame"],"contains":["fish"],"confidence":"medium"}],"note":"","remaining":8}"#
        try each(json) { data in
            guard let response = try? decoder.decode(MenuScanResponse.self, from: data) else { return }
            let dishes = MenuRules.dishes(from: response)
            let rows = MenuRules.rows(dishes, preferences: NutritionPreferences(diet: .pescatarian), allergies: [.nuts])
            _ = MenuRules.list(rows, filter: .best, caloriesLeft: 800, proteinLeft: 40, energyTarget: 2000)
            _ = MenuRules.bestProtein(rows, caloriesLeft: 800)
        }
    }

    @Test("chef")
    func chef() throws {
        let json = #"{"recipe":{"name":"Rice","minutes":20,"servings":2,"ingredients":[{"name":"Rice","amount":150,"unit":"g","grams":150,"from_pantry":true,"usda_hint":"Rice, white"}],"steps":["Cook."],"tip":"Hot."},"remaining":7,"estimated":true}"#
        try each(json) { data in
            guard let response = try? decoder.decode(ChefResponse.self, from: data) else { return }
            _ = ChefDraftBuilder.build(response, meal: .dinner, preferences: NutritionPreferences(diet: .pescatarian), allergies: [.nuts],
                                       pantry: [], search: { _ in nil }, food: { _ in nil })
        }
    }

    @Test("coach")
    func coach() throws {
        try each(#"{"reply":"**Protein** is fine.\n- one\n[[chart:protein:7d]]","remaining":3}"#) { data in
            guard let reply = try? decoder.decode(CoachReply.self, from: data) else { return }
            _ = CoachReplyFormat.blocks(reply.reply)
        }
    }

    @Test("entitlement")
    func entitlement() throws {
        let json = #"{"plan":"plus","product_id":"app.umeva.ios.plus.annual","expires_at":"2026-11-04T10:00:00.000Z","limits":{"coach":15,"photo":10,"chef":5},"rejected":[{"id":"1","reason":"x"}]}"#
        try each(json) { data in
            guard let response = try? decoder.decode(EntitlementResponse.self, from: data) else { return }
            _ = EntitlementRules.status(response: response, storeKitHasPlus: false)
        }
    }

    @Test("prices")
    func prices() throws {
        let json = #"{"currency":"CZK","cache_seconds":604800,"items":[{"id":"u:1","status":"ok","amount":10,"basis":"unit","unit_grams":50,"source":"typical","reports":null,"confidence":"medium","as_of":"2026-09-01"}]}"#
        try each(json) { data in
            guard let response = try? decoder.decode(PricesResponse.self, from: data) else { return }
            for quote in response.quotes.values { _ = quote.price(grams: 100) }
        }
    }

    @Test("auth session and error bodies")
    func auth() throws {
        let json = #"{"access_token":"a","refresh_token":"r","expires_in":3600,"expires_at":1793003600,"token_type":"bearer","user":{"id":"u1","email":"m@example.com","app_metadata":{"provider":"email"}}}"#
        try each(json) { data in
            _ = try? AuthClient.decodeSession(data, now: date)
            for status in [400, 401, 429, 500, 502, 503] { _ = BackendError.from(status: status, data: data) }
        }
    }

    @Test("slow_down with Retry-After: always slow_down, 1–60 s")
    func slowDown() throws {
        let headers: [String?] = [nil, "5", "", "abc", "-1", "99999999999999999999"]
        try each(#"{"error":"slow_down","retry_after":5}"#) { data in
            for header in headers {
                let error = BackendError.from(status: 429, data: data, retryAfterHeader: header)
                guard case .slowDown(let seconds) = error else { continue }  // the error key itself mutated
                #expect((1...60).contains(seconds))
            }
        }
        // An intact code with any retry_after is never the daily limit.
        for value in Self.odd {
            let data = try JSONSerialization.data(withJSONObject: ["error": "slow_down", "retry_after": value])
            if case .slowDown = BackendError.from(status: 429, data: data, retryAfterHeader: "5") {} else {
                Issue.record("retry_after \(type(of: value)) turned slow_down into another error")
            }
        }
    }

    @Test("Open Food Facts products")
    func openFoodFacts() throws {
        let json = #"{"code":"5449000000996","product_name":"Cola","brands":"X","quantity":"500 ml","serving_size":"250 ml","nutriments":{"energy-kcal_100g":42,"proteins_100g":0,"sugars_100g":10.6},"allergens_tags":["en:milk"],"countries_tags":["en:slovakia"]}"#
        for data in try Self.variants(json) {
            guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { continue }
            _ = OpenFoodFactsMapper.food(from: object, code: object["code"] as? String, retrievedAt: date)
        }
    }
}

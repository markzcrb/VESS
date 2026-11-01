import Foundation
import Testing
import SwiftUI
@testable import VESS

@Suite("Product check: For you")
struct ProductFitTests {
    private func product(_ fields: [String: Any]) throws -> ProductFacts {
        var product: [String: Any] = ["code": "12345678", "product_name": "Choco Crunch cereal"]
        product.merge(fields) { $1 }
        return try #require(OpenFoodFactsMapper.productFacts(from: product, code: nil, retrievedAt: .now))
    }

    private func check(_ product: ProductFacts, diet: Diet = .noRestrictions, avoid: [String] = [], allergies: Set<Allergen> = []) -> ProductFit {
        ProductFit.check(product, preferences: NutritionPreferences(diet: diet, avoidIngredients: avoid), allergies: allergies)
    }

    @Test("Allergens in the product that are the user's allergies, in the regulation's order")
    func allergens() throws {
        let cereal = try product(["allergens_tags": ["en:milk", "en:gluten", "en:soybeans"]])
        let fit = check(cereal, allergies: [.milk, .gluten, .nuts])
        #expect(fit.allergens == [.gluten, .milk])
        #expect(fit.traces.isEmpty)
        #expect(fit.hasAllergyMatch)
        #expect(fit.hasConflict)
        #expect(!fit.allowsSwap)

        #expect(check(cereal, allergies: [.nuts]).allergens.isEmpty)
        #expect(!check(cereal).hasConflict)
    }

    @Test("\"May contain\" traces count, but not twice when the product contains the allergen")
    func traces() throws {
        let cereal = try product(["allergens_tags": ["en:gluten"], "traces_tags": ["en:nuts", "en:gluten", "en:peanuts"]])
        let fit = check(cereal, allergies: [.nuts, .gluten])
        #expect(fit.allergens == [.gluten])
        #expect(fit.traces == [.nuts])

        let tracesOnly = check(cereal, allergies: [.nuts])
        #expect(tracesOnly.allergens.isEmpty)
        #expect(tracesOnly.traces == [.nuts])
        #expect(tracesOnly.hasAllergyMatch)
        #expect(!tracesOnly.allowsSwap)
    }

    @Test("An allergen typed into \"Ingredients you don't eat\" counts as an allergy")
    func avoidedAllergen() throws {
        let cereal = try product(["allergens_tags": ["en:milk"], "ingredients_text": "Wheat, sugar, milk powder"])
        let fit = check(cereal, avoid: ["Dairy"])
        #expect(fit.allergens == [.milk])
        #expect(fit.avoid.isEmpty)
    }

    @Test("Other don't-eat items are matched as whole words in the name and ingredients")
    func avoid() throws {
        let cereal = try product(["ingredients_text": "Wheat flour, sugar, cocoa, glucose syrup, flavourings"])
        #expect(check(cereal, avoid: ["Glucose syrup", "Coriander"]).avoid == ["Glucose syrup"])
        #expect(check(cereal, avoid: ["Choco"]).avoid == ["Choco"]) // From the name.
        #expect(check(cereal, avoid: ["Coco"]).avoid.isEmpty) // Not part of "cocoa".
        #expect(check(cereal, avoid: ["Glucose syrup"]).hasConflict)
        #expect(!check(cereal, avoid: ["Glucose syrup"]).hasAllergyMatch)
    }

    @Test("Vegan and vegetarian from the ingredient analysis; unclear data is unknown, not a fit")
    func veganVegetarian() throws {
        let vegan = try product(["ingredients_analysis_tags": ["en:vegan", "en:vegetarian"]])
        let vegetarian = try product(["ingredients_analysis_tags": ["en:non-vegan", "en:vegetarian"]])
        let maybe = try product(["ingredients_analysis_tags": ["en:maybe-vegan", "en:maybe-vegetarian"]])
        let meat = try product(["ingredients_analysis_tags": ["en:non-vegan", "en:non-vegetarian"]])
        let none = try product([:])

        #expect(check(vegan, diet: .vegan).dietFit == .fits)
        #expect(check(vegetarian, diet: .vegan).dietFit == .doesNotFit)
        #expect(check(maybe, diet: .vegan).dietFit == .unknown)
        #expect(check(none, diet: .vegan).dietFit == .unknown)

        #expect(check(vegan, diet: .vegetarian).dietFit == .fits)
        #expect(check(vegetarian, diet: .vegetarian).dietFit == .fits)
        #expect(check(maybe, diet: .vegetarian).dietFit == .unknown)
        #expect(check(meat, diet: .vegetarian).dietFit == .doesNotFit)
        #expect(check(meat, diet: .vegetarian).hasConflict)
        #expect(!check(maybe, diet: .vegetarian).hasConflict)

        // Not a conflict, but not offered as a swap either.
        #expect(!check(maybe, diet: .vegetarian).allowsSwap)
        #expect(check(vegetarian, diet: .vegetarian).allowsSwap)
        #expect(check(none).allowsSwap) // No diet set: nothing to check.
    }

    @Test("Pescatarian: vegetarian fits, meat categories don't, fish categories do, else unknown")
    func pescatarian() throws {
        let vegetarian = try product(["ingredients_analysis_tags": ["en:vegetarian"]])
        let tuna = try product(["ingredients_analysis_tags": ["en:non-vegetarian"], "categories_tags": ["en:seafood", "en:fishes", "en:tunas"]])
        let ham = try product(["ingredients_analysis_tags": ["en:non-vegetarian"], "categories_tags": ["en:meats", "en:prepared-meats", "en:hams"]])
        let unclear = try product(["ingredients_analysis_tags": ["en:non-vegetarian"], "categories_tags": ["en:soups"]])

        #expect(check(vegetarian, diet: .pescatarian).dietFit == .fits)
        #expect(check(tuna, diet: .pescatarian).dietFit == .fits)
        #expect(check(ham, diet: .pescatarian).dietFit == .doesNotFit)
        #expect(check(unclear, diet: .pescatarian).dietFit == .unknown)
    }

    @Test("No diet line without a diet the data can answer")
    func noDiet() throws {
        let ham = try product(["categories_tags": ["en:meats"]])
        for diet in [Diet.noRestrictions, .flexitarian] {
            let fit = check(ham, diet: diet)
            #expect(fit.diet == nil)
            #expect(fit.dietFit == nil)
            #expect(!fit.hasConflict)
        }
    }

    @Test("Open Food Facts allergen tags map to the 14 allergens")
    func tags() {
        let tags = ["en:gluten", "en:crustaceans", "en:eggs", "en:fish", "en:peanuts", "en:soybeans", "en:milk", "en:nuts", "en:celery",
                    "en:mustard", "en:sesame-seeds", "en:sulphur-dioxide-and-sulphites", "en:lupin", "en:molluscs"]
        #expect(tags.compactMap(Allergen.init(openFoodFactsTag:)) == Allergen.allCases)
        #expect(Allergen(openFoodFactsTag: "EN:SESAME-SEEDS") == .sesame)
        #expect(Allergen(openFoodFactsTag: "en:kiwi") == nil)
    }
}

@Suite("Product check: better swaps")
struct ProductSwapsTests {
    /// Nutri-Score and NOVA set the score: C + NOVA 4 + no additives = 50.
    private func product(_ code: String, _ name: String, grade: String?, nova: Int? = 4, _ fields: [String: Any] = [:]) throws -> ProductFacts {
        var product: [String: Any] = ["code": code, "product_name": name, "countries_tags": ["en:slovakia"]]
        if let grade { product["nutriscore_grade"] = grade }
        if let nova { product["nova_group"] = nova }
        product.merge(fields) { $1 }
        return try #require(OpenFoodFactsMapper.productFacts(from: product, code: nil, retrievedAt: .now))
    }

    private func swaps(_ scanned: ProductFacts, _ candidates: [ProductFacts], diet: Diet = .noRestrictions,
                       allergies: Set<Allergen> = []) -> [ProductSwaps.Swap] {
        ProductSwaps.better(than: scanned, candidates: candidates,
                            preferences: NutritionPreferences(diet: diet), allergies: allergies)
    }

    @Test("Only products that score higher, best first, at most 3")
    func betterAndTopThree() throws {
        let scanned = try product("10000000", "Choco Crunch", grade: "c")              // 50
        let candidates = [
            try product("20000001", "Same score", grade: "c"),                         // 50: not better
            try product("20000002", "Muesli", grade: "a", nova: 3),                    // 90
            try product("20000003", "Worse", grade: "d"),                              // 35
            try product("20000004", "Oat flakes", grade: "a", nova: 1),                // 100
            try product("20000005", "Corn flakes", grade: "b"),                        // 65
            try product("20000006", "Bran", grade: "b", nova: 3),                      // 75
            try product("20000007", "No grade", grade: nil),                           // no score
        ]
        let result = swaps(scanned, candidates)
        #expect(result.map(\.product.food.name) == ["Oat flakes", "Muesli", "Bran"])
        #expect(result.map(\.score.total) == [100, 90, 75])
        #expect(result.count == ProductSwaps.limit)
    }

    @Test("Swaps never break the user's allergies (traces included) or diet")
    func allergiesAndDiet() throws {
        let scanned = try product("10000000", "Choco Crunch", grade: "c")
        let candidates = [
            try product("20000001", "With gluten", grade: "a", ["allergens_tags": ["en:gluten"]]),
            try product("20000002", "May contain nuts", grade: "a", ["traces_tags": ["en:nuts"]]),
            try product("20000003", "With gelatine", grade: "a", ["ingredients_analysis_tags": ["en:non-vegetarian"]]),
            try product("20000004", "Plain", grade: "b"),
        ]
        let result = swaps(scanned, candidates, diet: .vegetarian, allergies: [.gluten, .nuts])
        // "Plain" has no ingredient analysis: unclear for a vegetarian, so left out.
        #expect(result.isEmpty)
        let plainVegetarian = try product("20000005", "Plain vegetarian", grade: "b", ["ingredients_analysis_tags": ["en:vegetarian"]])
        let withDiet = swaps(scanned, candidates + [plainVegetarian], diet: .vegetarian, allergies: [.gluten, .nuts])
        #expect(withDiet.map(\.product.food.name) == ["Plain vegetarian"])
        #expect(withDiet.first?.fitsAllergies == true)
        // Without a diet there's nothing to check: gelatine and "Plain" are offered.
        #expect(swaps(scanned, candidates, allergies: [.gluten, .nuts]).map(\.product.food.name) == ["With gelatine", "Plain"])
        #expect(swaps(scanned, candidates).allSatisfy { !$0.fitsAllergies })
        #expect(swaps(scanned, candidates).count == 3)
    }

    @Test("The scanned product itself and duplicates are skipped; no score means no swaps")
    func skipped() throws {
        let scanned = try product("10000000", "Choco Crunch", grade: "c")
        let better = try product("20000001", "Oats", grade: "a")
        #expect(swaps(scanned, [scanned, better, better]).map(\.product.barcode) == ["20000001"])
        #expect(swaps(try product("10000000", "Unknown", grade: nil), [better]).isEmpty)
    }

    @Test("Country filtering happens before: candidates from the cache are only those sold where the user shops")
    func country() async throws {
        let directory = URL.temporaryDirectory.appending(path: "swaps-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let cache = SwapCandidateCache(directory: directory)
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let slovak = try product("20000001", "Oats SK", grade: "a")
        let french = try product("20000002", "Oats FR", grade: "a", ["countries_tags": ["en:france"]])
        cache.store([slovak], category: "en:cereals", countryTag: "en:slovakia", now: now)
        cache.store([french], category: "en:cereals", countryTag: "en:france", now: now)
        let candidates = try #require(cache.products(category: "en:cereals", countryTag: "en:slovakia", now: now))
        let scanned = try product("10000000", "Choco Crunch", grade: "c")
        #expect(swaps(scanned, candidates).map(\.product.food.name) == ["Oats SK"])
    }
}

@Suite("Product check: in your day")
struct ProductDayImpactTests {
    private func product(_ fields: [String: Any]) throws -> ProductFacts {
        var product: [String: Any] = ["code": "12345678", "product_name": "Cereal",
                                      "nutriments": ["energy-kcal_100g": 380, "proteins_100g": 8, "carbohydrates_100g": 72, "fat_100g": 6, "sugars_100g": 24]]
        product.merge(fields) { $1 }
        return try #require(OpenFoodFactsMapper.productFacts(from: product, code: nil, retrievedAt: .now))
    }

    @Test("One serving from Open Food Facts: kcal against what's left today, protein, sugar against 50 g")
    func serving() throws {
        let day = ProductDayImpact(try product(["serving_quantity": 40, "serving_size": "40 g"]), caloriesRemaining: 1_520)
        #expect(day.servingAmount == 40)
        #expect(day.servingLabel == "40 g")
        #expect(day.calories?.isApproximately(152) == true)
        #expect(day.proteinGrams?.isApproximately(3.2) == true)
        #expect(day.sugarGrams?.isApproximately(9.6) == true)
        #expect(day.shareOfRemaining?.isApproximately(0.1) == true)
        #expect(day.shareOfSugarLine?.isApproximately(0.192) == true)
        #expect(!day.isAboveTarget)
    }

    @Test("No serving size: 100 g; nothing left today: no share, above the target")
    func fallbacks() throws {
        let day = ProductDayImpact(try product(["serving_size": "1 bowl"]), caloriesRemaining: -25)
        #expect(day.servingAmount == 100)
        #expect(day.servingLabel == nil)
        #expect(day.calories?.isApproximately(380) == true)
        #expect(day.shareOfRemaining == nil)
        #expect(day.isAboveTarget)
    }

    @Test("Values the product data doesn't have stay unknown")
    func missing() throws {
        let day = ProductDayImpact(try product(["nutriments": ["energy-kcal_100g": 50]]), caloriesRemaining: 1_000)
        #expect(day.sugarGrams == nil)
        #expect(day.shareOfSugarLine == nil)
    }
}

@MainActor
@Suite("Product check: In your day values")
struct ProductDayValueLineTests {
    /// The rendered height of a value line in a card's width.
    private func height(_ value: String, width: CGFloat) -> CGFloat {
        let renderer = ImageRenderer(content: ProductDayValueLine(value: value, unit: "g").frame(width: width, alignment: .leading))
        renderer.proposedSize = ProposedViewSize(width: width, height: nil)
        return renderer.uiImage?.size.height ?? 0
    }

    @Test("\"21,8 g\" and \"999,9 g\" stay on one line in the narrowest card (no taller than \"1 g\")")
    func oneLine() {
        // A card at 402 pt is about 91 pt inside; at 60 pt "999,9 g" only fits by shrinking.
        let oneLine = height("1", width: 60)
        #expect(oneLine > 0)
        #expect(height("21,8", width: 60) <= oneLine)
        #expect(height("999,9", width: 60) <= oneLine) // Shrunk, not wrapped (a wrap is twice as tall).
    }
}

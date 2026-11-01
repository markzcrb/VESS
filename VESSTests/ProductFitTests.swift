import Foundation
import Testing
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

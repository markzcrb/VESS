import Foundation
import Testing
@testable import VESS

/// A pantry item added to a recipe carries its USDA food's nutrition, in
/// grams or in pieces; one with no food is named, never counted as 0 kcal.
@MainActor
@Suite("Recipes: pantry ingredients")
struct PantryIngredientTests {
    static let foods = GenericFoodDatabase(foods: (try? GenericFoodDatabase.bundled()) ?? [])

    private func item(_ name: String, _ quantity: Double, _ unit: QuantityUnit) -> InventoryItem {
        InventoryItem(
            id: UUID(), name: name, quantity: quantity, unit: unit, purchaseDate: nil, expirationDate: nil,
            category: .protein, location: .fridge, notes: nil, status: .available, reminderSnoozedUntil: nil
        )
    }

    /// The ingredient as Add ingredient makes it, at the starting amount.
    private func ingredient(for item: InventoryItem) -> Recipe.Ingredient {
        let choice = IngredientChoice(kind: .pantry(item, Self.foods.food(for: item)))
        let start = choice.startingAmount
        return choice.ingredient(count: start.count, unit: choice.units[start.unitIndex])
    }

    private func perServing(_ ingredients: [Recipe.Ingredient], servings: Int = 1) -> (nutrition: NutritionFacts, isPartial: Bool) {
        RecipeNutritionCalculator.perServing(ingredients: ingredients, servings: servings) { Self.foods.food(ndb: $0)?.per100g }
    }

    @Test("Cod fillets in grams: the cut is ignored, so it matches USDA cod and counts its kcal")
    func grams() throws {
        let cod = item("Cod fillets", 400, .gram)
        let food = try #require(Self.foods.food(for: cod))
        #expect(food.name == "Fish, cod, Atlantic, raw")

        let ingredient = ingredient(for: cod)
        #expect(ingredient.grams == 400)
        #expect(ingredient.source == .usda(ndb: food.id))
        let result = perServing([ingredient])
        #expect(!result.isPartial)
        #expect(abs(result.nutrition.calories - food.per100g.calories * 4) < 0.5)
        let missing = RecipeNutritionCalculator.missing(in: [ingredient]) { Self.foods.food(ndb: $0)?.per100g }
        #expect(missing.isEmpty)
    }

    @Test("Cod fillets in pieces: 2 pieces start as 2 × USDA's 1 fillet, not 100 g")
    func pieces() throws {
        let cod = item("Cod fillets", 2, .piece)
        let food = try #require(Self.foods.food(for: cod))
        let fillet = try #require(food.portions.first { $0.label == "1 fillet" })

        let ingredient = ingredient(for: cod)
        #expect(ingredient.unit == .piece)
        #expect(ingredient.quantity == 2)
        #expect(ingredient.grams == 2 * fillet.amount)
        let result = perServing([ingredient], servings: 2)
        #expect(!result.isPartial)
        #expect(abs(result.nutrition.calories - food.per100g.calories * fillet.amount / 100) < 0.5)
    }

    @Test("Avocado in pieces: 2 × USDA's 1 fruit")
    func avocadoPieces() throws {
        let avocado = item("Avocado", 2, .piece)
        let food = try #require(Self.foods.food(for: avocado))
        let fruit = try #require(food.portions.first { $0.label.hasPrefix("1 fruit") })
        let ingredient = ingredient(for: avocado)
        #expect(ingredient.grams == 2 * fruit.amount)
        #expect(!perServing([ingredient]).isPartial)
    }

    @Test("Pieces whose food has no whole-item portion still carry nutrition, at 100 g")
    func piecesWithoutPortion() throws {
        let tofu = GenericFood(
            id: "test.tofu", name: "Tofu, firm",
            per100g: NutritionFacts(calories: 144, proteinGrams: 17, carbohydrateGrams: 3, fatGrams: 9),
            portions: [ServingOption(label: "1 cup", amount: 250)]
        )
        let foods = GenericFoodDatabase(foods: [tofu])
        let block = item("Tofu", 2, .piece)
        let choice = IngredientChoice(kind: .pantry(block, foods.food(for: block)))
        #expect(choice.per100 != nil)
        let start = choice.startingAmount
        #expect(start.unitIndex == 0 && start.count == 100)
        let ingredient = choice.ingredient(count: start.count, unit: choice.units[start.unitIndex])
        #expect(ingredient.grams == 100)
        #expect(ingredient.per100?.calories == 144)
    }

    @Test("An item with no nutrition data is named as missing and makes the total partial")
    func missing() {
        let cod = ingredient(for: item("Cod fillets", 400, .gram))
        let unknown = ingredient(for: item("Zzyzx relish", 200, .gram))
        #expect(unknown.per100 == nil)
        let missing = RecipeNutritionCalculator.missing(in: [cod, unknown]) { Self.foods.food(ndb: $0)?.per100g }
        #expect(missing.map(\.name) == ["Zzyzx relish"])
        #expect(perServing([cod, unknown]).isPartial)
    }

    @Test("Whole-item portions, not measures")
    func oneItem() {
        #expect(IngredientChoice.isOneItem(ServingOption(label: "1 fillet", amount: 231)))
        #expect(IngredientChoice.isOneItem(ServingOption(label: "1 medium", amount: 118)))
        #expect(!IngredientChoice.isOneItem(ServingOption(label: "1 cup, cubes", amount: 150)))
        #expect(!IngredientChoice.isOneItem(ServingOption(label: "3 oz", amount: 85)))
    }
}

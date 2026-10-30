import Foundation
import Testing
@testable import VESS

@Suite("Vitamins, minerals and the full label")
struct NutrientsTests {
    static let usda: [String: NutritionFacts] = Dictionary(
        ((try? GenericFoodDatabase.bundled()) ?? []).map { ($0.id, $0.per100g) }, uniquingKeysWith: { first, _ in first }
    )

    private func value(_ ndb: String, _ nutrient: Micronutrient) -> Double? {
        Self.usda[ndb]?.additional[nutrient.id]
    }

    @Test("The bundled data has USDA SR28's values per 100 g for 5 known foods; a value USDA lacks stays unknown")
    func converter() {
        // Egg, whole, raw, fresh
        #expect(value("01123", .cholesterol) == 372)
        #expect(value("01123", .vitaminD) == 2)
        #expect(value("01123", .selenium) == 30.7)
        #expect(value("01123", .vitaminB12) == 0.89)
        // Apples, raw, with skin
        #expect(value("09003", .vitaminC) == 4.6)
        #expect(value("09003", .potassium) == 107)
        // Spinach, raw
        #expect(value("11457", .vitaminK) == 482.9)
        #expect(value("11457", .iron) == 2.71)
        #expect(value("11457", .folate) == 194)
        #expect(value("11457", .vitaminA) == 469)
        // Milk, whole, 3.25 %
        #expect(value("01077", .calcium) == 113)
        #expect(value("01077", .vitaminB12) == 0.45)
        // Fish, salmon, Atlantic, wild, raw: no vitamin D or K in SR28
        #expect(value("15076", .potassium) == 490)
        #expect(value("15076", .vitaminB12) == 3.18)
        #expect(value("15076", .vitaminD) == nil)
        #expect(value("15076", .vitaminK) == nil)
        // The macros are unchanged.
        #expect(Self.usda["01123"]?.calories == 143)
    }

    @Test("The common foods in search carry their USDA food's vitamins and minerals")
    func starterFoods() throws {
        let spinach = try #require(StarterCatalog.foods.first { $0.name == "Spinach" })
        #expect(spinach.nutrition.additional[Micronutrient.vitaminK.id] == 482.9)
        #expect(spinach.nutrition.additional[Micronutrient.iron.id] == 2.71)
        #expect(spinach.nutrition.calories == 23, "Macros as before")
        #expect(StarterCatalog.foods.allSatisfy { !$0.nutrition.additional.isEmpty }, "Every common food has some")
    }

    @MainActor
    @Test("USDA in logging search: at most 20, none repeating a common food, short names with the full one under them, under 100 ms")
    func usdaSearch() throws {
        let database = GenericFoodDatabase(foods: try GenericFoodDatabase.bundled())
        let results = FoodSearchHome.usdaResults("spinach", in: database, excluding: [])
        #expect(!results.isEmpty && results.count <= 20)
        #expect(!results.contains { $0.sourceInfo?.externalID == "11457" }, "Raw spinach is a common food")
        let oats = try #require(database.food(ndb: "08120"))
        #expect(oats.shortName == "Cereals, oats")
        #expect(oats.loggableFood.detail == oats.name)
        #expect(oats.loggableFood.id == oats.loggableFood.id, "Stable ID")
        // Search speed with the table loaded: the slowest of 10 common queries.
        let queries = ["spinach", "chicken breast", "rice", "yogurt", "apple", "salmon", "bread", "cheese", "egg", "oat"]
        var slowest = 0.0
        for query in queries {
            let start = Date()
            _ = FoodSearchHome.usdaResults(query, in: database, excluding: [])
            slowest = max(slowest, Date().timeIntervalSince(start))
        }
        #expect(slowest < 0.1, "Slowest search \(Int(slowest * 1000)) ms")
    }

    @Test("The EU NRVs (Regulation 1169/2011, Annex XIII) and % NRV")
    func nrv() {
        let expected: [Micronutrient: Double] = [
            .vitaminA: 800, .vitaminD: 5, .vitaminE: 12, .vitaminK: 75, .vitaminC: 80, .thiamin: 1.1, .riboflavin: 1.4,
            .niacin: 16, .vitaminB6: 1.4, .folate: 200, .vitaminB12: 2.5, .pantothenicAcid: 6, .potassium: 2000,
            .calcium: 800, .phosphorus: 700, .magnesium: 375, .iron: 14, .zinc: 10, .copper: 1, .manganese: 2, .selenium: 55,
        ]
        for nutrient in Micronutrient.allCases {
            #expect(nutrient.nrv == expected[nutrient], "\(nutrient)")
        }
        #expect(NutritionLabel.percentOfNRV(40, .vitaminC) == 50)
        #expect(NutritionLabel.percentOfNRV(nil, .vitaminC) == nil)
        #expect(NutritionLabel.percentOfNRV(3, .cholesterol) == nil, "No NRV, no %")
        #expect(abs(NutritionLabel.salt(fromSodiumMilligrams: 400) - 1) < 1e-9, "Salt = sodium × 2.5")
    }

    @Test("A missing value is a row with no value (shown as —), never 0")
    func label() {
        var facts = NutritionFacts(calories: 100, proteinGrams: 1, carbohydrateGrams: 1, fatGrams: 1, fiberGrams: nil, sugarGrams: 2, sodiumMilligrams: nil)
        facts.additional[Micronutrient.vitaminC.id] = 8
        let rows = NutritionLabel.sections(facts).flatMap(\.rows)
        #expect(rows.first { $0.id == "fibre" }?.value == nil)
        #expect(rows.first { $0.id == "salt" }?.value == nil)
        #expect(rows.first { $0.id == "vitamin_c" }?.percentOfNRV == 10)
        #expect(rows.first { $0.id == "iron" }?.value == nil)
        #expect(NutritionLabel.sections(facts).map(\.section) == [.carbohydrates, .fat, .other, .vitamins, .minerals])
    }

    @Test("Recipes: ingredients that know a nutrient add up; one that doesn't makes it partial; none knowing it leaves it unknown")
    func recipeAggregation() throws {
        let egg = Recipe.Ingredient(name: "Egg", grams: 100, source: .usda(ndb: "01123"))
        let label = Recipe.Ingredient(name: "Oat drink", grams: 200, source: .label("Label"),
                                      per100: NutritionFacts(calories: 46, proteinGrams: 1, carbohydrateGrams: 6.7, fatGrams: 1.5))
        let both = RecipeNutritionCalculator.perServing(ingredients: [egg, label], servings: 2) { Self.usda[$0] }.nutrition
        #expect(both.additional[Micronutrient.cholesterol.id] == 186, "372 mg over 2 servings")
        #expect(both.partialNutrients?.contains(Micronutrient.cholesterol.id) == true, "The oat drink has no data")
        let alone = RecipeNutritionCalculator.perServing(ingredients: [egg], servings: 1) { Self.usda[$0] }.nutrition
        #expect(alone.partialNutrients == nil)
        let none = RecipeNutritionCalculator.perServing(ingredients: [label], servings: 1) { Self.usda[$0] }.nutrition
        #expect(none.additional[Micronutrient.vitaminC.id] == nil, "Unknown, not 0")
    }

    @Test("A day's total: known values add up, foods without data make it partial")
    func dayTotals() {
        var a = NutritionFacts(calories: 100, proteinGrams: 1, carbohydrateGrams: 1, fatGrams: 1, fiberGrams: 3, sugarGrams: nil, sodiumMilligrams: 100)
        a.additional[Micronutrient.iron.id] = 2
        let b = NutritionFacts(calories: 200, proteinGrams: 1, carbohydrateGrams: 1, fatGrams: 1, fiberGrams: nil, sugarGrams: nil, sodiumMilligrams: 50)
        let total = NutrientTotals.total([a, b])
        #expect(total.additional[Micronutrient.iron.id] == 2)
        #expect(total.partialNutrients?.contains(Micronutrient.iron.id) == true)
        #expect(total.partialNutrients?.contains(NutrientID(rawValue: "fibre")) == true)
        #expect(total.partialNutrients?.contains(NutrientID(rawValue: "sodium")) != true, "Both know sodium")
        #expect(total.sugarGrams == nil)
        let week = NutrientTotals.average(total, days: 2)
        #expect(week.additional[Micronutrient.iron.id] == 1)
        #expect(week.partialNutrients == total.partialNutrients)
    }

    @Test("Amounts keep fewer decimals as they grow; traces and % read calmly")
    func formatting() {
        #expect(VESSFormat.nutrient(372, unit: .milligrams).hasSuffix("\u{00A0}mg"))
        #expect(VESSFormat.nutrient(372, unit: .milligrams).hasPrefix("372"))
        #expect(VESSFormat.nutrient(12.44, unit: .milligrams).filter(\.isNumber) == "124")
        #expect(VESSFormat.nutrient(0.072, unit: .milligrams).filter(\.isNumber) == "007")
        #expect(VESSFormat.nutrient(0.004, unit: .micrograms).hasPrefix("<"))
        #expect(VESSFormat.nutrient(160, unit: .micrograms).hasSuffix("µg"))
        #expect(VESSFormat.percentOfNRV(18.4).hasPrefix("18"))
        #expect(VESSFormat.percentOfNRV(0.2).hasPrefix("<1"))
    }

    @Test("Open Food Facts nutrients in grams become each nutrient's unit")
    func openFoodFacts() throws {
        let product: [String: Any] = [
            "code": "1", "product_name": "Test", "nutriments": [
                "energy-kcal_100g": 50, "proteins_100g": 1, "carbohydrates_100g": 10, "fat_100g": 0.5,
                "vitamin-c_100g": 0.012, "calcium_100g": 0.12, "vitamin-d_100g": 0.0000015, "cholesterol_100g": 0.01,
            ],
        ]
        let food = try #require(OpenFoodFactsMapper.food(from: product, code: "1", retrievedAt: .now))
        let facts = food.nutrition
        #expect(abs((facts.additional[Micronutrient.vitaminC.id] ?? 0) - 12) < 1e-6, "12 mg")
        #expect(abs((facts.additional[Micronutrient.calcium.id] ?? 0) - 120) < 1e-6, "120 mg")
        #expect(abs((facts.additional[Micronutrient.vitaminD.id] ?? 0) - 1.5) < 1e-6, "1.5 µg")
        #expect(abs((facts.additional[Micronutrient.cholesterol.id] ?? 0) - 10) < 1e-6, "10 mg")
        #expect(facts.additional[Micronutrient.iron.id] == nil)
    }

    // MARK: Drinks

    private static let foods: [String: GenericFood] = Dictionary(
        ((try? GenericFoodDatabase.bundled()) ?? []).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first }
    )

    @Test("A drink log saved before its type was kept decodes with the type unknown and its values unchanged")
    func drinkLogMigration() throws {
        let log = DrinkPreset.milk.drink(name: "Milk").log(userID: UUID(), volumeMilliliters: 250, at: Date(timeIntervalSince1970: 1_790_000_000))
        #expect(log.drinkPreset == .milk, "New logs keep the drink")
        var json = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(log)) as? [String: Any])
        json.removeValue(forKey: "drinkPreset")
        let old = try JSONDecoder().decode(HydrationLog.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(old.drinkPreset == nil)
        var expected = log
        expected.drinkPreset = nil
        #expect(old == expected, "Volume, kcal, sugar, caffeine and share unchanged")
    }

    @Test("A glass of milk adds its USDA calcium and B12 to Nutrients; kcal and sugars as logged")
    func milkAddsMicros() throws {
        let log = DrinkPreset.milk.drink(name: "Milk").log(userID: UUID(), volumeMilliliters: 250, at: .now)
        let facts = try #require(log.nutrients(usda: { Self.foods[$0] }))
        // 01174: 120 mg calcium and 0.53 µg B12 per 100 g; 250 ml is 257.5 g.
        #expect(abs((facts.additional[Micronutrient.calcium.id] ?? 0) - 309) < 0.01)
        #expect(abs((facts.additional[Micronutrient.vitaminB12.id] ?? 0) - 1.3648) < 0.001)
        #expect(facts.calories == log.calories)
        #expect(facts.sugarGrams == log.sugarGrams)
        #expect(facts.proteinGrams == log.proteinGrams, "Drinks' macros as in the day's totals")
        // Water, tea, coffee and alcohol keep their handling.
        #expect(DrinkPreset.water.usdaLink == nil && DrinkPreset.latte.usdaLink == nil && DrinkPreset.beer.usdaLink == nil)
        let water = DrinkPreset.water.drink(name: "Water").log(userID: UUID(), volumeMilliliters: 500, at: .now)
        #expect(water.nutrients(usda: { Self.foods[$0] }) == nil)
        // Every link points at a food in the bundle.
        for preset in DrinkPreset.allCases {
            if let link = preset.usdaLink { #expect(Self.foods[link.ndb] != nil, "\(preset)") }
        }
    }

    @Test("An old milk log without a type adds kcal and sugars only, so calcium shows as partial")
    func oldDrinkLogStaysPartial() throws {
        var old = DrinkPreset.milk.drink(name: "Milk").log(userID: UUID(), volumeMilliliters: 250, at: .now)
        old.drinkPreset = nil
        let drink = try #require(old.nutrients(usda: { Self.foods[$0] }))
        #expect(drink.additional.isEmpty)
        let yogurt = NutritionFacts(calories: 100, proteinGrams: 10, carbohydrateGrams: 4, fatGrams: 3,
                                    additional: [Micronutrient.calcium.id: 110])
        let total = NutrientTotals.total([yogurt, drink])
        #expect(total.additional[Micronutrient.calcium.id] == 110)
        #expect(total.partialNutrients?.contains(Micronutrient.calcium.id) == true)
    }
}

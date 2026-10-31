import Foundation
import Testing
@testable import VESS

/// A scanned drink (Open Food Facts categories, alcohol and caffeine) is
/// logged as a drink, so Hydration, Caffeine and Alcohol count it.
@Suite("Barcode drinks")
struct BarcodeDrinkTests {
    private let date = Date(timeIntervalSince1970: 1_793_000_000)

    private func product(_ categories: [String], kcal: Double, alcohol: Double? = nil, caffeine: Double? = nil) throws -> Food {
        var nutriments: [String: Any] = ["energy-kcal_100g": kcal, "proteins_100g": 0.3, "carbohydrates_100g": 4, "fat_100g": 0, "sugars_100g": 3]
        if let alcohol { nutriments["alcohol_100g"] = alcohol }
        if let caffeine { nutriments["caffeine_100g"] = caffeine }
        let json: [String: Any] = ["code": "1234567890123", "product_name": "Test", "quantity": "330 ml", "nutriments": nutriments, "categories_tags": categories]
        return try #require(OpenFoodFactsMapper.food(from: json, code: "1234567890123", retrievedAt: date))
    }

    @Test("Coffee, tea, beer, wine, soda and energy drinks are drinks; food isn't")
    func kinds() throws {
        #expect(try product(["en:beverages", "en:beers"], kcal: 43, alcohol: 5).drink == FoodDrink(type: .alcohol, caffeineMilligramsPer100Milliliters: 0, abvPercent: 5))
        #expect(try product(["en:wines", "en:red-wines"], kcal: 83, alcohol: 12.5).drink?.abvPercent == 12.5)
        #expect(try product(["en:beverages", "en:coffees"], kcal: 2, caffeine: 0.04).drink == FoodDrink(type: .coffee, caffeineMilligramsPer100Milliliters: 40, abvPercent: 0))
        #expect(try product(["en:teas"], kcal: 1, caffeine: 0.02).drink?.type == .tea)
        #expect(try product(["en:sodas", "en:colas"], kcal: 42, caffeine: 0.01).drink?.type == .softDrink)
        #expect(try product(["en:energy-drinks", "en:sodas"], kcal: 45, caffeine: 0.032).drink?.type == .energyDrink, "Energy drink over soda")
        #expect(try product(["en:biscuits"], kcal: 480).drink == nil)
    }

    @Test("A 500 ml beer and a 250 ml energy drink log as drinks: volume, kcal, alcohol grams, caffeine, share toward water")
    func logs() throws {
        let beer = try product(["en:beers"], kcal: 43, alcohol: 5)
        let beerLog = try #require(beer.drink).log(of: beer, milliliters: 500, userID: UUID(), at: date)
        #expect(beerLog.isAlcoholic && beerLog.volumeMilliliters == 500 && beerLog.calories == 215)
        #expect(abs((beerLog.alcoholGrams ?? 0) - 500 * 0.05 * 0.789) < 0.001 && beerLog.hydrationContributionPercent == 0)
        let energy = try product(["en:energy-drinks"], kcal: 45, caffeine: 0.032)
        let energyLog = try #require(energy.drink).log(of: energy, milliliters: 250, userID: UUID(), at: date)
        #expect(abs(energyLog.caffeineMilligrams - 80) < 0.001 && energyLog.alcoholGrams == nil)
        #expect(energyLog.hydrationContributionPercent == DrinkType.energyDrink.defaultHydrationContributionPercent)
        #expect(energyLog.sugarGrams == 7.5 && energyLog.calories == 112.5)
    }

    @Test("Foods saved before drinks were kept decode with no drink")
    func oldFoods() throws {
        var food = try product(["en:beers"], kcal: 43, alcohol: 5)
        var json = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(food)) as? [String: Any])
        json.removeValue(forKey: "drink")
        food = try JSONDecoder().decode(Food.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(food.drink == nil)
    }
}

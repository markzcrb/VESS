import Foundation
import Testing
@testable import VESS

/// food-photo v11 marks drinks (drink_kind, caffeine_mg, abv_percent); the
/// app logs them as drinks so Hydration, Caffeine and Alcohol count them.
@Suite("Photo estimates: drinks")
struct PhotoDrinkTests {
    /// Exactly what supabase/functions/food-photo (v11) returns: every item
    /// carries the three drink fields, "none" / 0 for food.
    static let v11 = #"""
    {"items":[
      {"name":"Grilled salmon","amount":150,"unit":"g","kcal":312,"protein_g":34,"carbs_g":0,"fat_g":19,"confidence":"high","drink_kind":"none","caffeine_mg":0,"abv_percent":0},
      {"name":"Cappuccino","amount":180,"unit":"ml","kcal":70,"protein_g":4,"carbs_g":6,"fat_g":3,"confidence":"medium","drink_kind":"coffee","caffeine_mg":75,"abv_percent":0},
      {"name":"Beer","amount":500,"unit":"ml","kcal":215,"protein_g":2,"carbs_g":18,"fat_g":0,"confidence":"high","drink_kind":"alcohol","caffeine_mg":0,"abv_percent":5},
      {"name":"Water","amount":330,"unit":"ml","kcal":0,"protein_g":0,"carbs_g":0,"fat_g":0,"confidence":"high","drink_kind":"water","caffeine_mg":0,"abv_percent":0},
      {"name":"Milk","amount":250,"unit":"g","kcal":125,"protein_g":8,"carbs_g":12,"fat_g":5,"confidence":"medium","drink_kind":"milk","caffeine_mg":0,"abv_percent":0}
    ],"note":"","remaining":9,"estimated":true}
    """#

    private let date = Date(timeIntervalSince1970: 1_793_000_000)

    @Test("Drinks become drink logs, food stays food: volume, kcal and macros from the estimate, caffeine and alcohol for the amount")
    func drinksAreDrinks() throws {
        let response = try JSONDecoder().decode(PhotoEstimateResponse.self, from: Data(Self.v11.utf8))
        let items = PhotoEstimateRules.items(from: response)
        let entries = PhotoEstimateRules.entries(items, userID: UUID(), meal: .dinner, at: date)
        #expect(entries.map(\.foodName) == ["Grilled salmon"], "Only the food is a food entry")

        let logs = PhotoEstimateRules.drinkLogs(items, userID: UUID(), at: date)
        #expect(logs.map(\.drinkName) == ["Cappuccino", "Beer", "Water", "Milk"])
        let cappuccino = try #require(logs.first)
        #expect(cappuccino.drinkType == .coffee && cappuccino.volumeMilliliters == 180)
        #expect(cappuccino.caffeineMilligrams == 75 && cappuccino.calories == 70 && cappuccino.proteinGrams == 4)
        #expect(cappuccino.hydrationContributionPercent == DrinkType.coffee.defaultHydrationContributionPercent)
        let beer = logs[1]
        #expect(beer.isAlcoholic && beer.hydrationContributionPercent == 0)
        #expect(abs((beer.alcoholGrams ?? 0) - 500 * 0.05 * 0.789) < 0.001, "19.7 g: about 2 standard drinks")
        #expect(logs[2].drinkPreset == .water && logs[2].hydrationContributionPercent == 100)
        let milk = logs[3]
        #expect(milk.drinkPreset == .milk && milk.volumeMilliliters == 250, "Grams of a drink are taken as ml; milk links to its USDA food")

        // Changing the amount on the review screen scales caffeine too.
        var edited = items
        edited[1].amount = 360
        #expect(PhotoEstimateRules.drinkLogs(edited, userID: UUID(), at: date).first?.caffeineMilligrams == 150)
    }

    @Test("A drink counts in water, caffeine and the day's energy and protein, never twice")
    func countsOnce() throws {
        let items = PhotoEstimateRules.items(from: try JSONDecoder().decode(PhotoEstimateResponse.self, from: Data(Self.v11.utf8)))
        let entries = PhotoEstimateRules.entries(items, userID: UUID(), meal: .dinner, at: date)
        let logs = PhotoEstimateRules.drinkLogs(items, userID: UUID(), at: date)
        let targets = NutritionTargets(calories: 2000, proteinGrams: 120, carbohydrateGrams: 220, fatGrams: 70)
        let day = DaySummary(entries: entries, hydrationLogs: logs, targets: targets, waterTargetMilliliters: 2000,
                             day: date, now: date, calendar: TestClock.utc)
        #expect(day.consumed.calories == 312 + 70 + 215 + 0 + 125)
        #expect(day.consumed.proteinGrams == 34 + 4 + 2 + 0 + 8)
        #expect(abs(day.hydration.consumedMilliliters - (180 * 0.8 + 330 + 250 * 0.85)) < 0.001, "Beer counts 0")
        #expect(CaffeineModel.total(logs, on: date, calendar: TestClock.utc) == 75)
    }

    @Test("An older server (no drink fields) or unknown values: everything is food, nothing breaks")
    func lenient() throws {
        let old = #"{"items":[{"name":"Tea","amount":250,"unit":"ml","kcal":2,"protein_g":0,"carbs_g":0,"fat_g":0,"confidence":"high"}],"note":"","remaining":3}"#
        let oldItems = PhotoEstimateRules.items(from: try JSONDecoder().decode(PhotoEstimateResponse.self, from: Data(old.utf8)))
        #expect(oldItems.first?.drink == nil)
        let odd = #"{"items":[{"name":"Mystery","amount":200,"unit":"ml","kcal":90,"protein_g":1,"carbs_g":20,"fat_g":0,"confidence":"low","drink_kind":"potion","caffeine_mg":"lots","abv_percent":null}],"note":null,"remaining":null}"#
        let oddItems = PhotoEstimateRules.items(from: try JSONDecoder().decode(PhotoEstimateResponse.self, from: Data(odd.utf8)))
        #expect(oddItems.count == 1 && oddItems.first?.drink == nil, "An unknown kind is food; a string caffeine is ignored")
    }
}

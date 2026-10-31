import Foundation

/// `200 { items, note, remaining, estimated }` from the food-photo function.
nonisolated struct PhotoEstimateResponse: Decodable, Equatable, Sendable {
    struct Item: Decodable, Equatable, Sendable {
        let name: String
        let amount: Double
        let unit: String
        let kcal: Double
        let proteinG: Double
        let carbsG: Double
        let fatG: Double
        let confidence: String
        /// food-photo v11: "none" for food, else water, coffee, tea, alcohol,
        /// soft_drink, energy_drink, juice, milk, smoothie or other_drink.
        /// Missing or unreadable (an older server): food.
        var drinkKind: String? = nil
        /// Caffeine in this portion, mg.
        var caffeineMg: Double? = nil
        /// Alcohol by volume, for alcoholic drinks.
        var abvPercent: Double? = nil

        enum CodingKeys: String, CodingKey {
            case name, amount, unit, kcal, confidence
            case proteinG = "protein_g"
            case carbsG = "carbs_g"
            case fatG = "fat_g"
            case drinkKind = "drink_kind"
            case caffeineMg = "caffeine_mg"
            case abvPercent = "abv_percent"
        }

        init(name: String, amount: Double, unit: String, kcal: Double, proteinG: Double, carbsG: Double, fatG: Double,
             confidence: String, drinkKind: String? = nil, caffeineMg: Double? = nil, abvPercent: Double? = nil) {
            self.name = name
            self.amount = amount
            self.unit = unit
            self.kcal = kcal
            self.proteinG = proteinG
            self.carbsG = carbsG
            self.fatG = fatG
            self.confidence = confidence
            self.drinkKind = drinkKind
            self.caffeineMg = caffeineMg
            self.abvPercent = abvPercent
        }

        /// The drink fields are read leniently: a wrong type is ignored, never fatal.
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            name = try c.decode(String.self, forKey: .name)
            amount = try c.decode(Double.self, forKey: .amount)
            unit = try c.decode(String.self, forKey: .unit)
            kcal = try c.decode(Double.self, forKey: .kcal)
            proteinG = try c.decode(Double.self, forKey: .proteinG)
            carbsG = try c.decode(Double.self, forKey: .carbsG)
            fatG = try c.decode(Double.self, forKey: .fatG)
            confidence = try c.decode(String.self, forKey: .confidence)
            drinkKind = try? c.decodeIfPresent(String.self, forKey: .drinkKind)
            caffeineMg = try? c.decodeIfPresent(Double.self, forKey: .caffeineMg)
            abvPercent = try? c.decodeIfPresent(Double.self, forKey: .abvPercent)
        }
    }

    let items: [Item]
    let note: String?
    let remaining: Int?
}

/// A photographed drink: logged as a drink, so it counts in Hydration,
/// Caffeine and Alcohol (and its kcal and macros in the day, as every drink's).
nonisolated struct PhotoDrink: Equatable, Sendable {
    let type: DrinkType
    /// The built-in drink it matches, for its share toward water and its
    /// USDA vitamins and minerals; `nil` for coffee, alcohol and others.
    let preset: DrinkPreset?
    /// Caffeine per ml.
    var caffeinePerMilliliter: Double
    var abvPercent: Double

    /// `nil` for food ("none", missing or unknown).
    init?(kind: String?, caffeineMg: Double?, abvPercent: Double?, milliliters: Double) {
        let match: (DrinkType, DrinkPreset?)? = switch kind {
        case "water": (.water, .water)
        case "coffee": (.coffee, nil)
        case "tea": (.tea, .tea)
        case "alcohol": (.alcohol, nil)
        case "soft_drink": (.softDrink, .softDrink)
        case "energy_drink": (.energyDrink, .energyDrink)
        case "juice": (.juice, .juice)
        case "milk": (DrinkPreset.milk.type, .milk)
        case "smoothie": (DrinkPreset.smoothie.type, .smoothie)
        case "other_drink": (.custom, nil)
        default: nil
        }
        guard let match else { return nil }
        type = match.0
        preset = match.1
        caffeinePerMilliliter = milliliters > 0 ? max(caffeineMg ?? 0, 0) / milliliters : 0
        self.abvPercent = type == .alcohol ? min(max(abvPercent ?? 0, 0), 96) : 0
    }

    /// The share toward water this drink counts at, by default.
    var defaultContributionPercent: Double {
        preset?.defaultHydrationContributionPercent ?? type.defaultHydrationContributionPercent
    }
}

/// One item on the review screen. Nutrition is kept per unit (g or ml), so
/// changing the amount scales everything; the server's confidence stays.
nonisolated struct EstimatedItem: Identifiable, Equatable, Sendable {
    enum Confidence: String, Sendable { case high, medium, low }

    let id: UUID
    var name: String
    var amount: Double
    var isMilliliters: Bool
    /// Per gram or millilitre.
    var perUnit: NutritionFacts
    var confidence: Confidence
    /// Added by hand on the review screen: not an estimate, kcal typed.
    var isManual = false
    /// A drink (food-photo v11): saved as a drink log, not a food entry.
    var drink: PhotoDrink?

    /// Low confidence is highlighted as "Check this".
    var needsCheck: Bool { confidence == .low }

    var nutrition: NutritionFacts { perUnit.scaled(by: amount) }

    /// 10 g or ml at a time, never below 1.
    static let step: Double = 10

    init(id: UUID = UUID(), name: String, amount: Double, isMilliliters: Bool, perUnit: NutritionFacts, confidence: Confidence, isManual: Bool = false) {
        self.id = id
        self.name = name
        self.amount = amount
        self.isMilliliters = isMilliliters
        self.perUnit = perUnit
        self.confidence = confidence
        self.isManual = isManual
    }

    init(_ item: PhotoEstimateResponse.Item) {
        let amount = max(item.amount, 1)
        self.init(
            name: item.name,
            amount: item.amount > 0 ? item.amount : 100,
            isMilliliters: item.unit == "ml",
            perUnit: NutritionFacts(
                calories: item.kcal / amount, proteinGrams: item.proteinG / amount,
                carbohydrateGrams: item.carbsG / amount, fatGrams: item.fatG / amount
            ),
            confidence: Confidence(rawValue: item.confidence) ?? .low
        )
        // A drink's grams are taken as millilitres.
        drink = PhotoDrink(kind: item.drinkKind, caffeineMg: item.caffeineMg, abvPercent: item.abvPercent,
                           milliliters: item.amount > 0 ? item.amount : 100)
        if drink != nil { isMilliliters = true }
    }
}

nonisolated enum PhotoEstimateRules {
    static func items(from response: PhotoEstimateResponse) -> [EstimatedItem] {
        response.items.filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }.map(EstimatedItem.init)
    }

    static func stepped(_ amount: Double, by direction: Int) -> Double {
        max(1, ((amount / EstimatedItem.step).rounded() + Double(direction)) * EstimatedItem.step)
    }

    static func total(_ items: [EstimatedItem]) -> NutritionFacts {
        items.map(\.nutrition).total
    }

    /// The entries Save adds, one per food item, marked as estimated from a
    /// photo. Drinks go to `drinkLogs`; items without a name or amount are left out.
    static func entries(_ items: [EstimatedItem], userID: UUID, meal: MealType, at date: Date) -> [FoodLogEntry] {
        items.filter { $0.drink == nil }.compactMap { item in
            let name = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty, item.amount > 0 else { return nil }
            return FoodLogEntry(
                id: UUID(), userID: userID, foodID: nil, foodName: name, mealType: meal,
                quantity: item.amount, servingUnit: item.isMilliliters ? .milliliter : .gram,
                nutrition: item.nutrition, loggedAt: date, source: .photoEstimate
            )
        }
    }

    /// The drink logs Save adds, one per drink item: its volume, the
    /// estimate's kcal and macros, caffeine for the amount, alcohol grams
    /// from its strength (ml × ABV × 0.789), and the share toward water from
    /// `contribution` (the user's setting for that drink, else its default).
    static func drinkLogs(_ items: [EstimatedItem], userID: UUID, at date: Date,
                          contribution: (PhotoDrink) -> Double = { $0.defaultContributionPercent }) -> [HydrationLog] {
        items.compactMap { item in
            guard let drink = item.drink else { return nil }
            let name = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty, item.amount > 0 else { return nil }
            let nutrition = item.nutrition
            let alcohol = drink.abvPercent > 0 ? AlcoholRules.grams(milliliters: item.amount, percentByVolume: drink.abvPercent) : nil
            return HydrationLog(
                id: UUID(), userID: userID, drinkID: nil, drinkName: name, drinkType: drink.type,
                volumeMilliliters: item.amount, hydrationContributionPercent: contribution(drink),
                calories: nutrition.calories, sugarGrams: 0,
                caffeineMilligrams: drink.caffeinePerMilliliter * item.amount, loggedAt: date,
                alcoholGrams: alcohol, drinkPreset: drink.preset,
                proteinGrams: nutrition.proteinGrams, carbohydrateGrams: nutrition.carbohydrateGrams, fatGrams: nutrition.fatGrams
            )
        }
    }
}

import Foundation

nonisolated extension DrinkPreset {
    /// The USDA SR Legacy food a drink's vitamins and minerals come from, and
    /// its density to turn ml into USDA's grams. `nil` for water, tea, coffee
    /// and alcohol (their handling is unchanged) and for kombucha, which
    /// SR Legacy doesn't have.
    var usdaLink: (ndb: String, gramsPerMilliliter: Double)? {
        switch self {
        // Reduced-fat milk without added vitamins A and D, as sold in the EU.
        case .milk: ("01174", 1.03)
        // Orange juice, chilled.
        case .juice: ("09209", 1.04)
        // A strawberry-banana fruit smoothie.
        case .smoothie: ("09516", 1.05)
        case .softDrink, .cola: ("14148", 1.04)
        case .energyDrink: ("14154", 1.04)
        // A ready-to-drink isotonic sports drink.
        case .sportsDrink: ("14460", 1.02)
        default: nil
        }
    }

    /// Protein, carbs and fat (g) per 100 ml: the linked USDA food's per
    /// 100 g × its density, rounded to 0.01 g (checked against the bundled
    /// USDA table in the tests). Saved on each log, like kcal and sugars.
    var macrosPer100Milliliters: (protein: Double, carbs: Double, fat: Double)? {
        switch self {
        case .milk: (3.40, 4.94, 2.04)
        case .juice: (0.71, 12.00, 0.12)
        case .smoothie: (0.46, 12.99, 0.32)
        case .softDrink, .cola: (0, 10.77, 0.26)
        case .energyDrink: (0.48, 10.64, 0)
        case .sportsDrink: (0, 6.56, 0)
        default: nil
        }
    }
}

nonisolated extension HydrationLog {
    /// What this drink adds to Nutrients. kcal, sugars and macros are as
    /// logged (the same as in the day's totals). A drink linked to USDA also
    /// adds its fibre, sodium, fat types, vitamins and minerals for the volume
    /// drunk. Older logs without a drink type add kcal and sugars only, so
    /// those nutrients show as partial. `nil` when the drink adds nothing.
    func nutrients(usda: (String) -> GenericFood?) -> NutritionFacts? {
        var facts = NutritionFacts(
            calories: calories, proteinGrams: proteinGrams ?? 0,
            carbohydrateGrams: carbohydrateGrams ?? 0, fatGrams: fatGrams ?? 0,
            fiberGrams: nil, sugarGrams: sugarGrams, sodiumMilligrams: nil
        )
        if let link = drinkPreset?.usdaLink, let food = usda(link.ndb) {
            let linked = food.nutrition(grams: volumeMilliliters * link.gramsPerMilliliter)
            facts.fiberGrams = linked.fiberGrams
            facts.sodiumMilligrams = linked.sodiumMilligrams
            facts.additional = linked.additional
            return facts
        }
        return calories > 0 || sugarGrams > 0 ? facts : nil
    }
}

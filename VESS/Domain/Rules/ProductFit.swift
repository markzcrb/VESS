import Foundation

/// "For you" on the product check: what in a packaged product meets the
/// user's allergies, "Ingredients you don't eat" and diet. Read only from
/// Open Food Facts' tags and ingredients text; never part of the score.
///
/// - Allergens: the product's allergen tags against the user's allergies
///   and any allergen named in the don't-eat list
///   (`NutritionPreferences.hardAllergens`).
/// - Traces: "may contain" tags, the same way, unless already contained.
/// - Don't eat: each other item, as whole words, in the name or ingredients.
/// - Diet (vegan, vegetarian, pescatarian only): from the ingredient
///   analysis tags, and for pescatarian from the meat and seafood
///   categories. Anything the data doesn't settle is `unknown`, not a fit.
nonisolated struct ProductFit: Equatable, Sendable {
    nonisolated enum DietFit: Equatable, Sendable {
        case fits
        case doesNotFit
        /// The product data doesn't say.
        case unknown
    }

    /// The user's allergens the product contains, in the regulation's order.
    let allergens: [Allergen]
    /// The user's allergens the product may contain as traces.
    let traces: [Allergen]
    /// Don't-eat items found, as the user typed them.
    let avoid: [String]
    /// The user's diet, when it is one the product data can answer.
    let diet: Diet?
    let dietFit: DietFit?

    /// An allergen, contained or as traces: the warning haptic and the
    /// first thing VoiceOver reads.
    var hasAllergyMatch: Bool { !allergens.isEmpty || !traces.isEmpty }

    /// Something to flag in the C01 pill and the "For you" block.
    var hasConflict: Bool { hasAllergyMatch || !avoid.isEmpty || dietFit == .doesNotFit }

    /// A swap must not break the user's allergies (traces included) or the
    /// don't-eat list, and must fit the diet: with a diet set, one the data
    /// doesn't settle is left out too. Without a diet there's nothing to check.
    var allowsSwap: Bool { !hasConflict && dietFit != .unknown }

    static func check(_ product: ProductFacts, preferences: NutritionPreferences, allergies: Set<Allergen>) -> ProductFit {
        let hard = preferences.hardAllergens(adding: allergies)
        let contained = Set(product.allergenTags.compactMap(Allergen.init(openFoodFactsTag:)))
        let traced = Set(product.traceTags.compactMap(Allergen.init(openFoodFactsTag:))).subtracting(contained)
        let text = [product.food.name] + product.food.ingredients
        let avoid = preferences.avoidIngredients.filter { item in
            Allergen.named(item) == nil && text.contains { IngredientMatcher.contains(item, in: $0) }
        }
        let diet: Diet? = switch preferences.diet {
        case .vegan, .vegetarian, .pescatarian: preferences.diet
        case .noRestrictions, .flexitarian: nil
        }
        return ProductFit(
            allergens: Allergen.allCases.filter { hard.contains($0) && contained.contains($0) },
            traces: Allergen.allCases.filter { hard.contains($0) && traced.contains($0) },
            avoid: avoid,
            diet: diet,
            dietFit: diet.map { dietFit($0, product) }
        )
    }

    /// Categories that mean meat or poultry, and fish or seafood.
    static let meatCategories: Set<String> = [
        "en:meats", "en:meat-based-products", "en:poultries", "en:prepared-meats", "en:sausages", "en:hams",
    ]
    static let seafoodCategories: Set<String> = ["en:seafood", "en:fishes"]

    static func dietFit(_ diet: Diet, _ product: ProductFacts) -> DietFit {
        let vegan = product.vegan
        let vegetarian = product.vegetarian
        switch diet {
        case .vegan:
            return vegan == .yes ? .fits : vegan == .no ? .doesNotFit : .unknown
        case .vegetarian:
            if vegan == .yes || vegetarian == .yes { return .fits }
            return vegetarian == .no ? .doesNotFit : .unknown
        case .pescatarian:
            if vegan == .yes || vegetarian == .yes { return .fits }
            let categories = Set(product.categoryTags)
            if !categories.isDisjoint(with: meatCategories) { return .doesNotFit }
            if !categories.isDisjoint(with: seafoodCategories) { return .fits }
            return .unknown
        case .noRestrictions, .flexitarian:
            return .fits
        }
    }
}

/// "In your day" on the product check (C02): one serving — Open Food
/// Facts' serving size, else 100 g or ml — as kcal against what's left of
/// today's energy target, its protein, and its sugars against the 50 g line.
/// A value the product data doesn't have stays `nil`.
nonisolated struct ProductDayImpact: Equatable, Sendable {
    /// The 50 g reference the serving's sugars are compared with: the
    /// app's one sugar line (WHO 2015, see Sources and methods).
    static var sugarLineGrams: Double { TodayRingRules.sugarLimitGrams }
    static let defaultServing: Double = 100

    /// Grams or ml in one serving, and its label ("40 g", "1 bowl (40 g)").
    let servingAmount: Double
    let servingLabel: String?
    let calories: Double?
    let proteinGrams: Double?
    let sugarGrams: Double?
    /// The serving's share of today's remaining kcal; `nil` when nothing is
    /// left today (the target is reached) or the kcal aren't known.
    let shareOfRemaining: Double?
    /// Its share of the 50 g sugar line.
    let shareOfSugarLine: Double?
    /// Today's target is already reached: the serving goes above it.
    let isAboveTarget: Bool

    init(_ product: ProductFacts, caloriesRemaining: Double) {
        let amount = product.servingQuantity ?? Self.defaultServing
        let facts = product.food.nutrition(forQuantity: amount)
        servingAmount = amount
        servingLabel = product.servingQuantity == nil ? nil : product.servingSize
        calories = facts.isReported(.calories) ? facts.calories : nil
        proteinGrams = facts.isReported(.protein) ? facts.proteinGrams : nil
        sugarGrams = facts.sugarGrams
        isAboveTarget = calories != nil && caloriesRemaining <= 0
        shareOfRemaining = calories.flatMap { caloriesRemaining > 0 ? $0 / caloriesRemaining : nil }
        shareOfSugarLine = sugarGrams.map { $0 / Self.sugarLineGrams }
    }
}

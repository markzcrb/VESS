import Foundation

/// Low / moderate / high per 100 g, from the UK FSA front-of-pack thresholds
/// (Department of Health and FSA, "Guide to creating a front of pack (FoP)
/// nutrition label for pre-packed products sold through retail outlets",
/// 2016). Low is "≤ low", high is "> high"; drinks (per 100 ml) use half.
nonisolated enum NutrientLevels {
    enum Nutrient: String, CaseIterable, Sendable {
        case fat, saturatedFat, sugars, salt
    }

    enum Level: String, Comparable, Sendable {
        case low, moderate, high

        private var rank: Int {
            switch self {
            case .low: 0
            case .moderate: 1
            case .high: 2
            }
        }

        static func < (lhs: Self, rhs: Self) -> Bool { lhs.rank < rhs.rank }
    }

    /// Grams per 100 g of food: (low at or below, high above).
    static let thresholds: [Nutrient: (low: Double, high: Double)] = [
        .fat: (3.0, 17.5),
        .saturatedFat: (1.5, 5.0),
        .sugars: (5.0, 22.5),
        .salt: (0.3, 1.5),
    ]

    /// Drinks use half of every threshold.
    static let drinkFactor = 0.5

    static func level(_ nutrient: Nutrient, grams: Double, isDrink: Bool) -> Level {
        guard let threshold = thresholds[nutrient] else { return .moderate }
        let factor = isDrink ? drinkFactor : 1
        if grams <= threshold.low * factor { return .low }
        if grams > threshold.high * factor { return .high }
        return .moderate
    }

    /// The levels a product's data allows; a nutrient it doesn't report is left out.
    static func levels(of product: ProductFacts) -> [Nutrient: Level] {
        let grams: [Nutrient: Double?] = [
            .fat: product.fatGrams,
            .saturatedFat: product.saturatedFatGrams,
            .sugars: product.sugarsGrams,
            .salt: product.saltGrams,
        ]
        return grams.reduce(into: [:]) { result, pair in
            if let value = pair.value {
                result[pair.key] = level(pair.key, grams: value, isDrink: product.isDrink)
            }
        }
    }
}

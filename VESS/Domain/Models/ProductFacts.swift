import Foundation

/// What the product check reads about a packaged product, beyond the
/// loggable `Food`: Open Food Facts' fields exactly as reported. A field the
/// product data doesn't have stays `nil` or empty, never a guessed value.
nonisolated struct ProductFacts: Codable, Hashable, Sendable {
    /// The product as it would be logged (nutrition per 100 g or 100 ml).
    var food: Food
    /// Package size as printed, for example "400 g".
    var quantity: String?
    /// Open Food Facts' small front photo (CC BY-SA, contributors).
    var imageURL: URL?
    var nutriScore: NutriScoreGrade?
    /// NOVA group 1–4.
    var novaGroup: Int?
    /// "en:e330", in Open Food Facts' order.
    var additiveTags: [String]
    var allergenTags: [String]
    /// "May contain": traces the label declares.
    var traceTags: [String]
    /// "en:palm-oil-free", "en:vegan", "en:maybe-vegetarian" …
    var analysisTags: [String]
    /// Broadest first, most specific last.
    var categoryTags: [String]
    var countryTags: [String]
    /// One serving in g or ml (`serving_quantity`) and its label (`serving_size`).
    var servingQuantity: Double?
    var servingSize: String?
    /// Per 100 g or 100 ml, for the nutrient levels.
    var fatGrams: Double?
    var saturatedFatGrams: Double?
    var sugarsGrams: Double?
    var saltGrams: Double?

    var barcode: String? { food.barcode }

    /// The category used for swaps: the last English tag.
    var mostSpecificCategory: String? {
        categoryTags.last { $0.hasPrefix("en:") }
    }

    /// Drinks use the halved front-of-pack thresholds.
    var isDrink: Bool {
        food.drink != nil || categoryTags.contains("en:beverages")
    }

    var palmOil: AnalysisStatus? {
        AnalysisStatus(analysisTags, yes: "en:palm-oil", no: "en:palm-oil-free", maybe: "en:may-contain-palm-oil")
    }

    var vegan: AnalysisStatus? {
        AnalysisStatus(analysisTags, yes: "en:vegan", no: "en:non-vegan", maybe: "en:maybe-vegan")
    }

    var vegetarian: AnalysisStatus? {
        AnalysisStatus(analysisTags, yes: "en:vegetarian", no: "en:non-vegetarian", maybe: "en:maybe-vegetarian")
    }
}

/// The Nutri-Score letter as Open Food Facts computes it. Only A–E; "unknown"
/// and "not-applicable" are no grade.
nonisolated enum NutriScoreGrade: String, Codable, CaseIterable, Comparable, Sendable {
    case a, b, c, d, e

    var letter: String { rawValue.uppercased() }

    static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

nonisolated extension Allergen {
    /// The allergen an Open Food Facts allergen or traces tag names
    /// ("en:soybeans"); `nil` for tags outside the 14.
    init?(openFoodFactsTag tag: String) {
        switch tag.lowercased() {
        case "en:gluten": self = .gluten
        case "en:crustaceans": self = .crustaceans
        case "en:eggs": self = .eggs
        case "en:fish": self = .fish
        case "en:peanuts": self = .peanuts
        case "en:soybeans": self = .soy
        case "en:milk": self = .milk
        case "en:nuts": self = .nuts
        case "en:celery": self = .celery
        case "en:mustard": self = .mustard
        case "en:sesame-seeds": self = .sesame
        case "en:sulphur-dioxide-and-sulphites": self = .sulphites
        case "en:lupin": self = .lupin
        case "en:molluscs": self = .molluscs
        default: return nil
        }
    }
}

/// One of Open Food Facts' ingredient analyses (palm oil, vegan, vegetarian).
/// `nil` when the analysis is unknown or absent.
nonisolated enum AnalysisStatus: String, Codable, Sendable {
    case yes, no, maybe

    init?(_ tags: [String], yes: String, no: String, maybe: String) {
        if tags.contains(yes) {
            self = .yes
        } else if tags.contains(no) {
            self = .no
        } else if tags.contains(maybe) {
            self = .maybe
        } else {
            return nil
        }
    }
}

import Foundation

/// The units a nutrient is stored and shown in (as USDA reports it).
nonisolated enum NutrientUnit: String, Sendable {
    case grams = "g"
    case milligrams = "mg"
    case micrograms = "µg"
}

/// The sections of the full nutrition label (food detail, Nutrients,
/// recipe nutrition facts).
nonisolated enum NutrientSection: CaseIterable, Sendable {
    case carbohydrates, fat, other, vitamins, minerals

    var title: LocalizedStringResource {
        switch self {
        case .carbohydrates: "Carbs"
        case .fat: "Fat"
        case .other: "Other"
        case .vitamins: "Vitamins"
        case .minerals: "Minerals"
        }
    }
}

/// Nutrients beyond energy, protein, carbs, fat, fibre, sugars and sodium.
/// Stored in `NutritionFacts.additional` under `id`, per the amount the
/// facts describe, in `unit`. Order is the label's order.
nonisolated enum Micronutrient: String, CaseIterable, Sendable {
    case saturatedFat = "saturated_fat"
    case monounsaturatedFat = "monounsaturated_fat"
    case polyunsaturatedFat = "polyunsaturated_fat"
    case transFat = "trans_fat"
    case cholesterol
    case vitaminA = "vitamin_a"
    case vitaminC = "vitamin_c"
    case vitaminD = "vitamin_d"
    case vitaminE = "vitamin_e"
    case vitaminK = "vitamin_k"
    case thiamin
    case riboflavin
    case niacin
    case pantothenicAcid = "pantothenic_acid"
    case vitaminB6 = "vitamin_b6"
    case folate
    case vitaminB12 = "vitamin_b12"
    case potassium
    case calcium
    case iron
    case magnesium
    case zinc
    case phosphorus
    case selenium
    case copper
    case manganese

    var id: NutrientID { NutrientID(rawValue: rawValue) }

    var section: NutrientSection {
        switch self {
        case .saturatedFat, .monounsaturatedFat, .polyunsaturatedFat, .transFat: .fat
        case .cholesterol: .other
        case .vitaminA, .vitaminC, .vitaminD, .vitaminE, .vitaminK, .thiamin, .riboflavin, .niacin,
             .pantothenicAcid, .vitaminB6, .folate, .vitaminB12: .vitamins
        case .potassium, .calcium, .iron, .magnesium, .zinc, .phosphorus, .selenium, .copper, .manganese: .minerals
        }
    }

    var unit: NutrientUnit {
        switch self {
        case .saturatedFat, .monounsaturatedFat, .polyunsaturatedFat, .transFat: .grams
        case .vitaminA, .vitaminD, .vitaminK, .folate, .vitaminB12, .selenium: .micrograms
        default: .milligrams
        }
    }

    var title: LocalizedStringResource {
        switch self {
        case .saturatedFat: "Saturated"
        case .monounsaturatedFat: "Monounsaturated"
        case .polyunsaturatedFat: "Polyunsaturated"
        case .transFat: "Trans"
        case .cholesterol: "Cholesterol"
        case .vitaminA: "Vitamin A"
        case .vitaminC: "Vitamin C"
        case .vitaminD: "Vitamin D"
        case .vitaminE: "Vitamin E"
        case .vitaminK: "Vitamin K"
        case .thiamin: "Thiamin (B1)"
        case .riboflavin: "Riboflavin (B2)"
        case .niacin: "Niacin (B3)"
        case .pantothenicAcid: "Pantothenic acid (B5)"
        case .vitaminB6: "Vitamin B6"
        case .folate: "Folate (B9)"
        case .vitaminB12: "Vitamin B12"
        case .potassium: "Potassium"
        case .calcium: "Calcium"
        case .iron: "Iron"
        case .magnesium: "Magnesium"
        case .zinc: "Zinc"
        case .phosphorus: "Phosphorus"
        case .selenium: "Selenium"
        case .copper: "Copper"
        case .manganese: "Manganese"
        }
    }

    /// EU Nutrient Reference Values for adults, Regulation (EU) No 1169/2011,
    /// Annex XIII, Part A, in `unit`. `nil`: no NRV (fats, cholesterol).
    var nrv: Double? {
        switch self {
        case .vitaminA: 800
        case .vitaminD: 5
        case .vitaminE: 12
        case .vitaminK: 75
        case .vitaminC: 80
        case .thiamin: 1.1
        case .riboflavin: 1.4
        case .niacin: 16
        case .vitaminB6: 1.4
        case .folate: 200
        case .vitaminB12: 2.5
        case .pantothenicAcid: 6
        case .potassium: 2000
        case .calcium: 800
        case .phosphorus: 700
        case .magnesium: 375
        case .iron: 14
        case .zinc: 10
        case .copper: 1
        case .manganese: 2
        case .selenium: 55
        case .saturatedFat, .monounsaturatedFat, .polyunsaturatedFat, .transFat, .cholesterol: nil
        }
    }

    /// Open Food Facts' `nutriments` keys (per 100 g, always in grams there).
    var openFoodFactsKeys: [String] {
        switch self {
        case .saturatedFat: ["saturated-fat_100g"]
        case .monounsaturatedFat: ["monounsaturated-fat_100g"]
        case .polyunsaturatedFat: ["polyunsaturated-fat_100g"]
        case .transFat: ["trans-fat_100g"]
        case .cholesterol: ["cholesterol_100g"]
        case .vitaminA: ["vitamin-a_100g"]
        case .vitaminC: ["vitamin-c_100g"]
        case .vitaminD: ["vitamin-d_100g"]
        case .vitaminE: ["vitamin-e_100g"]
        case .vitaminK: ["vitamin-k_100g"]
        case .thiamin: ["vitamin-b1_100g"]
        case .riboflavin: ["vitamin-b2_100g"]
        case .niacin: ["vitamin-pp_100g", "vitamin-b3_100g"]
        case .pantothenicAcid: ["pantothenic-acid_100g", "vitamin-b5_100g"]
        case .vitaminB6: ["vitamin-b6_100g"]
        case .folate: ["vitamin-b9_100g", "folates_100g"]
        case .vitaminB12: ["vitamin-b12_100g"]
        case .potassium: ["potassium_100g"]
        case .calcium: ["calcium_100g"]
        case .iron: ["iron_100g"]
        case .magnesium: ["magnesium_100g"]
        case .zinc: ["zinc_100g"]
        case .phosphorus: ["phosphorus_100g"]
        case .selenium: ["selenium_100g"]
        case .copper: ["copper_100g"]
        case .manganese: ["manganese_100g"]
        }
    }

    /// From grams (Open Food Facts) to `unit`.
    var fromGrams: Double {
        switch unit {
        case .grams: 1
        case .milligrams: 1_000
        case .micrograms: 1_000_000
        }
    }
}

/// The full label for one amount of food: every row, its value (`nil` is
/// shown as "—", never 0), its % of the NRV and whether some foods in the
/// total have no data for it.
nonisolated enum NutritionLabel {
    struct Row: Identifiable, Sendable {
        /// The nutrient's key (a `NutrientID` raw value, or fibre, sugars, salt, sodium).
        let id: String
        let title: LocalizedStringResource
        let value: Double?
        let unit: NutrientUnit
        let percentOfNRV: Double?
        let isPartial: Bool
    }

    struct Section: Identifiable, Sendable {
        let section: NutrientSection
        let rows: [Row]
        var id: NutrientSection { section }
    }

    static let fibre = "fibre", sugars = "sugars", salt = "salt", sodium = "sodium"

    /// Salt from sodium (EU labelling): salt g = sodium mg × 2.5 / 1000.
    static func salt(fromSodiumMilligrams sodium: Double) -> Double { sodium * 2.5 / 1_000 }

    /// % of the EU NRV, or `nil` without a value or an NRV.
    static func percentOfNRV(_ value: Double?, _ nutrient: Micronutrient) -> Double? {
        guard let value, let nrv = nutrient.nrv, nrv > 0 else { return nil }
        return value / nrv * 100
    }

    static func sections(_ facts: NutritionFacts) -> [Section] {
        let partial = facts.partialNutrients ?? []
        func row(_ nutrient: Micronutrient) -> Row {
            let value = facts.additional[nutrient.id]
            return Row(id: nutrient.rawValue, title: nutrient.title, value: value, unit: nutrient.unit,
                       percentOfNRV: percentOfNRV(value, nutrient), isPartial: partial.contains(nutrient.id))
        }
        func core(_ id: String, _ title: LocalizedStringResource, _ value: Double?, _ unit: NutrientUnit) -> Row {
            Row(id: id, title: title, value: value, unit: unit, percentOfNRV: nil,
                isPartial: partial.contains(NutrientID(rawValue: id)))
        }
        return NutrientSection.allCases.map { section in
            let micros = Micronutrient.allCases.filter { $0.section == section }.map(row)
            let rows: [Row] = switch section {
            case .carbohydrates:
                [core(fibre, "Fibre", facts.fiberGrams, .grams), core(sugars, "Sugars", facts.sugarGrams, .grams)]
            case .other:
                micros + [core(salt, "Salt", facts.sodiumMilligrams.map(salt(fromSodiumMilligrams:)), .grams),
                          core(sodium, "Sodium", facts.sodiumMilligrams, .milligrams)]
            default:
                micros
            }
            return Section(section: section, rows: rows)
        }
    }
}

/// Totals over several foods (a day, a week) where some foods have no data
/// for a nutrient: the known values add up and the nutrient is marked
/// partial; with no food knowing it, it stays unknown, never 0.
nonisolated enum NutrientTotals {
    static func total(_ items: [NutritionFacts]) -> NutritionFacts {
        var total = items.total
        guard !items.isEmpty else { return total }
        var partial = Set<NutrientID>()
        for item in items { partial.formUnion(item.partialNutrients ?? []) }
        for nutrient in Micronutrient.allCases {
            let known = items.filter { $0.additional[nutrient.id] != nil }.count
            if known > 0, known < items.count { partial.insert(nutrient.id) }
        }
        let core: [(String, (NutritionFacts) -> Double?)] = [
            (NutritionLabel.fibre, \.fiberGrams), (NutritionLabel.sugars, \.sugarGrams), (NutritionLabel.sodium, \.sodiumMilligrams),
        ]
        for (id, value) in core {
            let known = items.filter { value($0) != nil }.count
            if known > 0, known < items.count {
                partial.insert(NutrientID(rawValue: id))
                if id == NutritionLabel.sodium { partial.insert(NutrientID(rawValue: NutritionLabel.salt)) }
            }
        }
        total.partialNutrients = partial.isEmpty ? nil : partial
        return total
    }

    /// The average per day over `days` days (days without food count as days).
    static func average(_ total: NutritionFacts, days: Int) -> NutritionFacts {
        var average = total.scaled(by: 1 / Double(max(days, 1)))
        average.partialNutrients = total.partialNutrients
        return average
    }
}

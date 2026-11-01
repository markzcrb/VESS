import Foundation

/// UMEVA's own product score, 0–100, from three published parts:
/// Nutri-Score (60 points), NOVA processing (20) and additives with an EFSA
/// overexposure risk (20). Allergens and diet never change it; they are
/// shown separately under "For you".
nonisolated struct ProductScore: Equatable, Sendable {
    enum Band: String, Sendable {
        case good, fair, poor, bad

        var title: String {
            switch self {
            case .good: "Good"
            case .fair: "Fair"
            case .poor: "Poor"
            case .bad: "Bad"
            }
        }
    }

    /// `nil`: no Nutri-Score, so not enough data for a score.
    let total: Int?
    /// 0–60, `nil` without a Nutri-Score.
    let nutrition: Int?
    /// 0–20, `nil` when the NOVA group isn't known.
    let processing: Int?
    /// 0–20.
    let additives: Int
    /// "Fair. High in sugar and ultra-processed."
    let verdict: String

    /// The NOVA group is missing: the total is rescaled to 100 without it.
    var processingUnknown: Bool { processing == nil }
    var band: Band? { total.map(Self.band(for:)) }

    static let nutritionPoints: [NutriScoreGrade: Int] = [.a: 60, .b: 45, .c: 30, .d: 15, .e: 0]
    static let processingPoints: [Int: Int] = [1: 20, 2: 15, 3: 10, 4: 0]
    static let additivesMaximum = 20
    static let highRiskPenalty = 10
    static let moderateRiskPenalty = 5
    static let notEnoughData = "Not enough data for a score."
    static let processingNotKnown = "Processing not known"

    /// 80–100 Good, 50–79 Fair, 25–49 Poor, 0–24 Bad.
    static func band(for total: Int) -> Band {
        switch total {
        case 80...: .good
        case 50..<80: .fair
        case 25..<50: .poor
        default: .bad
        }
    }

    init(_ product: ProductFacts) {
        self.init(
            nutriScore: product.nutriScore,
            novaGroup: product.novaGroup,
            additiveRisks: AdditivesTable.additives(for: product.additiveTags).map(\.risk),
            levels: NutrientLevels.levels(of: product)
        )
    }

    init(nutriScore: NutriScoreGrade?, novaGroup: Int?, additiveRisks: [AdditivesTable.OverexposureRisk?],
         levels: [NutrientLevels.Nutrient: NutrientLevels.Level]) {
        let nutrition = nutriScore.flatMap { Self.nutritionPoints[$0] }
        let processing = novaGroup.flatMap { Self.processingPoints[$0] }
        let penalty = additiveRisks.reduce(0) { sum, risk in
            switch risk {
            case .high: sum + Self.highRiskPenalty
            case .moderate: sum + Self.moderateRiskPenalty
            case .no, nil: sum
            }
        }
        let additives = max(Self.additivesMaximum - penalty, 0)

        var total: Int?
        if let nutrition {
            if let processing {
                total = nutrition + processing + additives
            } else {
                // Without NOVA: the other 80 points, rescaled to 100.
                total = Int((Double(nutrition + additives) * 100 / 80).rounded())
            }
        }

        self.nutrition = nutrition
        self.processing = processing
        self.additives = additives
        self.total = total
        self.verdict = Self.verdict(total: total, novaGroup: processing == nil ? nil : novaGroup, levels: levels)
    }

    // MARK: Verdict

    /// Nutrients in the order the verdict names them.
    private static let verdictOrder: [(nutrient: NutrientLevels.Nutrient, word: String)] = [
        (.sugars, "sugar"), (.salt, "salt"), (.saturatedFat, "saturated fat"), (.fat, "fat"),
    ]

    private static let processingPhrase: [Int: String] = [
        1: "minimally processed",
        2: "a processed culinary ingredient",
        3: "processed",
        4: "ultra-processed",
    ]

    /// The band, then the nutrients at the FSA's high level and the NOVA
    /// group, from fixed phrases: "Fair. High in sugar and ultra-processed."
    static func verdict(total: Int?, novaGroup: Int?, levels: [NutrientLevels.Nutrient: NutrientLevels.Level]) -> String {
        guard let total else { return notEnoughData }
        let head = band(for: total).title + "."
        let high = verdictOrder
            .filter { levels[$0.nutrient] == .high }
            // "Saturated fat" already says fat.
            .filter { $0.nutrient != .fat || levels[.saturatedFat] != .high }
            .map(\.word)

        var nutrients: String?
        if !high.isEmpty {
            nutrients = "high in " + list(high)
        } else if levels.count == NutrientLevels.Nutrient.allCases.count, levels.values.allSatisfy({ $0 == .low }) {
            nutrients = "low in fat, sugar and salt"
        }
        let processing = novaGroup.flatMap { processingPhrase[$0] }

        let sentence: String
        switch (nutrients, processing) {
        case let (nutrients?, processing?):
            // "High in sugar and salt, and ultra-processed."
            sentence = nutrients + (high.count > 1 ? ", and " : " and ") + processing
        case let (nutrients?, nil):
            sentence = nutrients
        case let (nil, processing?):
            sentence = processing
        case (nil, nil):
            return head
        }
        return head + " " + sentence.prefix(1).uppercased() + sentence.dropFirst() + "."
    }

    private static func list(_ words: [String]) -> String {
        guard words.count > 1, let last = words.last else { return words.first ?? "" }
        return words.dropLast().joined(separator: ", ") + " and " + last
    }
}

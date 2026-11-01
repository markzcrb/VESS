import Foundation
import Testing
@testable import VESS

@Suite("Product score")
struct ProductScoreTests {
    private func score(_ grade: NutriScoreGrade?, nova: Int?, risks: [AdditivesTable.OverexposureRisk?] = [],
                       levels: [NutrientLevels.Nutrient: NutrientLevels.Level] = [:]) -> ProductScore {
        ProductScore(nutriScore: grade, novaGroup: nova, additiveRisks: risks, levels: levels)
    }

    @Test("C02: Nutri-Score C, NOVA 4, two additives with no risk is 50, Fair")
    func c02Example() {
        let result = score(.c, nova: 4, risks: [nil, .no], levels: [.sugars: .high, .fat: .low, .saturatedFat: .low, .salt: .low])
        #expect(result.nutrition == 30)
        #expect(result.processing == 0)
        #expect(result.additives == 20)
        #expect(result.total == 50)
        #expect(result.band == .fair)
        #expect(result.verdict == "Fair. High in sugar and ultra-processed.")
    }

    @Test("Nutrition 60/45/30/15/0 and processing 20/15/10/0")
    func points() {
        #expect(NutriScoreGrade.allCases.map { score($0, nova: 1).nutrition } == [60, 45, 30, 15, 0])
        #expect((1...4).map { score(.a, nova: $0).processing } == [20, 15, 10, 0])
        #expect(score(.a, nova: 1).total == 100)
        #expect(score(.e, nova: 4, risks: [.high, .high]).total == 0)
    }

    @Test("Additives: 10 off per high risk, 5 per moderate, never below 0")
    func additives() {
        #expect(score(.a, nova: 1).additives == 20)
        #expect(score(.a, nova: 1, risks: [nil, .no, nil]).additives == 20)
        #expect(score(.a, nova: 1, risks: [.moderate]).additives == 15)
        #expect(score(.a, nova: 1, risks: [.high]).additives == 10)
        #expect(score(.a, nova: 1, risks: [.high, .moderate]).additives == 5)
        #expect(score(.a, nova: 1, risks: [.high, .high, .high]).additives == 0)
    }

    @Test("Bands at every boundary", arguments: [
        (100, ProductScore.Band.good), (80, .good), (79, .fair), (50, .fair),
        (49, .poor), (25, .poor), (24, .bad), (0, .bad),
    ])
    func bands(total: Int, band: ProductScore.Band) {
        #expect(ProductScore.band(for: total) == band)
    }

    @Test("No Nutri-Score: no score, but the parts that exist are kept")
    func noNutriScore() {
        let result = score(nil, nova: 4, risks: [.moderate])
        #expect(result.total == nil)
        #expect(result.band == nil)
        #expect(result.nutrition == nil)
        #expect(result.processing == 0)
        #expect(result.additives == 15)
        #expect(result.verdict == "Not enough data for a score.")
    }

    @Test("No NOVA: the other parts rescaled to 100, processing not known")
    func noNova() {
        let result = score(.b, nova: nil)
        #expect(result.processingUnknown)
        #expect(result.processing == nil)
        #expect(result.total == 81) // (45 + 20) / 80 × 100 = 81.25
        #expect(result.band == .good)
        #expect(result.verdict == "Good.")
        #expect(score(.e, nova: nil, risks: [.high, .high]).total == 0)
        #expect(score(.a, nova: nil).total == 100)
        #expect(!score(.a, nova: 2).processingUnknown)
    }

    @Test("Verdict phrases come from the high nutrients and the NOVA group")
    func verdicts() {
        let allLow: [NutrientLevels.Nutrient: NutrientLevels.Level] = [.fat: .low, .saturatedFat: .low, .sugars: .low, .salt: .low]
        #expect(score(.a, nova: 1, levels: allLow).verdict == "Good. Low in fat, sugar and salt and minimally processed.")
        #expect(score(.d, nova: 4, levels: [.sugars: .high, .salt: .high]).verdict == "Poor. High in sugar and salt, and ultra-processed.")
        #expect(score(.e, nova: 3, risks: [.high, .high], levels: [.fat: .high, .saturatedFat: .high]).verdict == "Bad. High in saturated fat and processed.")
        #expect(score(.c, nova: nil, levels: [.fat: .high, .saturatedFat: .moderate]).verdict == "Fair. High in fat.")
        #expect(score(.b, nova: 2).verdict == "Good. A processed culinary ingredient.")
        // Some levels unknown: no "low in" claim.
        #expect(score(.a, nova: nil, levels: [.fat: .low]).verdict == "Good.")
    }

    @Test("From a product: its additives are looked up in the table")
    func fromProduct() throws {
        // E338 (phosphoric acid) has a high EFSA overexposure risk; E150d has none.
        let product = try #require(OpenFoodFactsMapper.productFacts(from: [
            "code": "5449000000996", "product_name": "Cola", "nutriscore_grade": "e", "nova_group": 4,
            "additives_tags": ["en:e150d", "en:e338"], "categories_tags": ["en:beverages", "en:colas"],
            "nutriments": ["energy-kcal_100g": 42, "sugars_100g": 10.6, "fat_100g": 0, "saturated-fat_100g": 0, "salt_100g": 0],
        ], code: nil, retrievedAt: .now))
        let result = ProductScore(product)
        #expect(result.additives == 10)
        #expect(result.total == 10)
        #expect(result.band == .bad)
        #expect(result.verdict == "Bad. Ultra-processed.") // 10.6 g sugar in a drink is moderate.
    }
}

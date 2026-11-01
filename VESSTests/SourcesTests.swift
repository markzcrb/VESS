import Foundation
import Testing
@testable import VESS

@MainActor
@Suite("Sources and methods")
struct SourcesTests {
    private func text(_ resource: LocalizedStringResource) -> String { String(localized: resource) }

    @Test("Every source opens an https page; UMEVA's own rules have no link")
    func links() {
        let items = SourcesCatalog.allItems
        #expect(!items.isEmpty)
        for item in items {
            if let url = item.url {
                #expect(url.scheme == "https", "\(item.id)")
                #expect(url.host() != nil, "\(item.id)")
            }
            if text(item.detail).hasPrefix("UMEVA's own") { #expect(item.url == nil, "\(item.id) is UMEVA's own rule") }
        }
        #expect(Set(items.map(\.id)).count == items.count, "Unique rows")
    }

    @Test("Seven sections, each with a one-line explanation; every link target exists")
    func sections() {
        let sections = SourcesCatalog.sections
        #expect(sections.map(\.anchor) == [.energy, .food, .productCheck, .nutrients, .hydration, .prices, .ai])
        #expect(sections.allSatisfy { !text($0.explanation).isEmpty && !$0.items.isEmpty })
        let targets = Set(sections.map(\.anchor)).union(SourcesCatalog.allItems.compactMap(\.anchor))
        #expect(targets == Set(SourcesAnchor.allCases))
    }

    @Test("The page says what the code does: the formula, factors, limits and reference values match their constants")
    func matchesCode() throws {
        func detail(_ title: String) throws -> String {
            try #require(SourcesCatalog.allItems.first { $0.id == title }).detail.key
        }
        // Mifflin-St Jeor as coded: 10 × kg + 6.25 × cm − 5 × age, +5 / −161 / −78.
        let input = NutritionTargetCalculator.Input(sex: .female, ageYears: 40, heightCentimeters: 170, weightKilograms: 70,
                                                    activityLevel: .sedentary, goal: .maintainWeight, dietaryPreference: .everything)
        let expected: Double = 700 + 1062.5 - 200 - 161 // 10 × 70 + 6.25 × 170 − 5 × 40 − 161
        #expect(NutritionTargetCalculator.restingEnergy(for: input) == expected)
        #expect(try detail("Mifflin-St Jeor equation").contains("− 161 for women"))
        let factors = try detail("Activity factors")
        for level in [ActivityLevel.sedentary, .light, .moderate, .active, .veryActive] {
            let factor = NutritionTargetCalculator.activityFactor(level)
            #expect(factors.contains(factor.formatted(.number.locale(Locale(identifier: "en_US")))), "\(level)")
        }
        #expect(NutritionTargetCalculator.goalAdjustment(.loseWeight) == 0.85 && NutritionTargetCalculator.goalAdjustment(.buildMuscle) == 1.10)
        #expect(NutritionTargetCalculator.minimumCalories == 1200)
        #expect(try detail("Goals").contains("1,200 kcal"))
        #expect(NutritionTargetCalculator.waterTargetMilliliters(weightKilograms: 70) == 2300)
        #expect(try detail("Water target").contains("33 ml per kg"))
        #expect(CaffeineModel.dailyLimitMilligrams == 400 && CaffeineModel.halfLifeHours == 5)
        #expect(StandardDrink.grams == 10 && StandardDrink.ethanolDensity == 0.789)
        #expect(try detail("Standard drink: 10 g of alcohol").contains("0.789"))
        #expect(UserProfile.defaultFiberTargetGrams == 25 && TodayRingRules.sugarLimitGrams == 50)
        #expect(try detail("Fibre target: 25 g").contains("Fibre ring") && (try detail("Fibre target: 25 g")).contains("Coach's fibre chart"),
                "The ring and Coach's chart read the user's target")
        #expect(!SourcesCatalog.allItems.contains { $0.url?.host()?.contains("dge.de") == true }, "No fixed 30 g line left, so no DGE source")
        #expect(UserProfile.defaultSleepTargetMinutes == 8 * 60)
        #expect(FuelScore.energyWeight == 0.40 && FuelScore.proteinWeight == 0.30)
        #expect(DrinkType.water.defaultHydrationContributionPercent == 100 && DrinkType.alcohol.defaultHydrationContributionPercent == 0
                && DrinkType.energyDrink.defaultHydrationContributionPercent == 60)
    }

    @Test("Product check: the score's points and bands, the FSA levels and the 50 g reference match the code; the score is UMEVA's own")
    func productCheck() throws {
        func detail(_ title: String) throws -> String {
            try #require(SourcesCatalog.allItems.first { $0.id == title }).detail.key
        }
        let score = try detail("UMEVA's product score")
        #expect(score.hasPrefix("UMEVA's own"))
        #expect(ProductScore.nutritionPoints == [.a: 60, .b: 45, .c: 30, .d: 15, .e: 0])
        #expect(score.contains("A 60, B 45, C 30, D 15, E 0"))
        #expect(ProductScore.processingPoints == [1: 20, 2: 15, 3: 10, 4: 0])
        #expect(score.contains("NOVA 1: 20, 2: 15, 3: 10, 4: 0"))
        #expect(ProductScore.highRiskPenalty == 10 && ProductScore.moderateRiskPenalty == 5)
        #expect(score.contains("less 10 for each with a high and 5 for each with a moderate"))
        #expect(ProductScore.band(for: 80) == .good && ProductScore.band(for: 50) == .fair && ProductScore.band(for: 25) == .poor)
        #expect(score.contains("80–100 Good, 50–79 Fair, 25–49 Poor, 0–24 Bad"))
        #expect(ProductDayImpact.sugarLineGrams == 50)
        #expect(try detail("Sugars vs the 50 g reference").contains("total sugars with a free-sugars guideline"))
        // One citation for both uses of the 50 g line.
        let sugarRows = SourcesCatalog.allItems.filter { $0.detail.key == SourcesCatalog.sugarReference.key }
        #expect(sugarRows.map(\.id).sorted() == ["Coach's sugar chart: sugars vs the 50 g reference", "Sugars vs the 50 g reference"])
        #expect(sugarRows.allSatisfy { $0.url == SourcesCatalog.sugarReferenceURL })
        #expect(try detail("Better swaps").hasPrefix("UMEVA's own"))
        #expect(try detail("What the product check sends").contains("Only the barcode"))
    }
}

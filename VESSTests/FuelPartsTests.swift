import Foundation
import Testing
@testable import VESS

@Suite("F01 Fuel parts")
struct FuelPartsTests {
    private let targets = NutritionTargets(calories: 2000, proteinGrams: 100, carbohydrateGrams: 250, fatGrams: 70)
    private let userID = UUID()

    private func score(kcal: Double, protein: Double, waterMl: Double, regularity: Double?) throws -> FuelScore {
        let now = try TestClock.date(2026, 10, 6, 18)
        let entry = FoodLogEntry(
            id: UUID(), userID: userID, foodID: nil, foodName: "Food", mealType: .lunch,
            quantity: 1, servingUnit: .serving,
            nutrition: NutritionFacts(calories: kcal, proteinGrams: protein, carbohydrateGrams: 0, fatGrams: 0),
            loggedAt: now
        )
        let drinks = waterMl > 0 ? [DrinkPreset.water.drink(name: "Water").log(userID: userID, volumeMilliliters: waterMl, at: now)] : []
        let summary = DaySummary(entries: [entry], hydrationLogs: drinks, targets: targets, waterTargetMilliliters: 2000,
                                 day: now, now: now, calendar: TestClock.utc)
        return try #require(FuelScore(summary: summary, hasLoggedFood: true, regularity: regularity))
    }

    @Test("The parts shown add up to the score, maxima to 100, none over its maximum")
    func partsSumToScore() throws {
        for kcal in stride(from: 100.0, through: 4200, by: 370) {
            for protein in stride(from: 0.0, through: 140, by: 23) {
                for water in stride(from: 0.0, through: 2600, by: 410) {
                    for regularity in [nil, 0, 0.37, 0.8, 1] as [Double?] {
                        let fuel = try score(kcal: kcal, protein: protein, waterMl: water, regularity: regularity)
                        let parts = fuel.parts
                        #expect(parts.reduce(0) { $0 + $1.points } == fuel.value, "\(kcal) kcal, \(protein) g, \(water) ml, \(String(describing: regularity))")
                        #expect(parts.reduce(0) { $0 + $1.maxPoints } == 100)
                        #expect(parts.allSatisfy { $0.points >= 0 && $0.points <= $0.maxPoints })
                    }
                }
            }
        }
    }

    @Test("The parts are the code's own: 40 / 30 / 20 / 10, rescaled without regularity")
    func realWeights() throws {
        let full = try score(kcal: 2000, protein: 100, waterMl: 2000, regularity: 1).parts
        #expect(full.map(\.kind) == [.energy, .protein, .hydration, .regularity])
        #expect(full.map(\.maxPoints) == [40, 30, 20, 10])
        #expect(full.map(\.points) == [40, 30, 20, 10])

        let noHistory = try score(kcal: 2000, protein: 100, waterMl: 2000, regularity: nil).parts
        #expect(noHistory.map(\.kind) == [.energy, .protein, .hydration])
        #expect(noHistory.map(\.maxPoints) == [45, 33, 22])
    }

    @Test("The fibre target never changes Fuel: the same score with none, the default and another")
    @MainActor
    func fibreTargetLeavesFuelAlone() throws {
        let now = try TestClock.date(2026, 3, 10, 18)
        let data = MockData(now: now, calendar: TestClock.utc)
        var profile = data.profile
        func score() -> FuelScore? {
            FuelView.score(on: now, entries: data.foodLog, drinks: data.hydrationLog, profile: profile, now: now, calendar: TestClock.utc)
        }
        profile.fiberTargetGrams = nil
        let none = try #require(score())
        profile.fiberTargetGrams = 40
        let other = try #require(score())
        #expect(none == other)
        #expect(UserProfile.defaultFiberTargetGrams == 25)
    }

    @Test("A day's score is built like Today's, and nil without food")
    func dayBuilder() throws {
        let day = try TestClock.date(2026, 10, 6, 18)
        let entry = FoodLogEntry(
            id: UUID(), userID: userID, foodID: nil, foodName: "Food", mealType: .lunch, quantity: 1, servingUnit: .serving,
            nutrition: NutritionFacts(calories: 1000, proteinGrams: 50, carbohydrateGrams: 0, fatGrams: 0), loggedAt: day
        )
        let fuel = try #require(FuelScore.day(day, entries: [entry], drinks: [], targets: targets, waterTargetMilliliters: 2000, now: day, calendar: TestClock.utc))
        #expect(fuel.components.energy.isApproximately(0.5))
        let yesterday = try TestClock.date(2026, 10, 5, 18)
        #expect(FuelScore.day(yesterday, entries: [entry], drinks: [], targets: targets, waterTargetMilliliters: 2000, now: day, calendar: TestClock.utc) == nil)
    }
}

import Foundation
import Testing
@testable import VESS

@Suite("Strength energy: active and resting")
struct StrengthEnergySplitTests {
    private let calendar = Calendar(identifier: .gregorian)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func profile(age: Int?, weight: Double = 80) -> UserProfile {
        UserProfile(id: UUID(), name: "", dateOfBirth: age.flatMap { calendar.date(byAdding: .year, value: -$0, to: now) },
                    sex: .male, heightCentimeters: 180, weightKilograms: weight,
                    goalWeightKilograms: nil, goal: .buildMuscle, activityLevel: .moderate, dietaryPreference: .everything,
                    customDietDescription: nil, allergies: [], otherRestrictions: [], focusAreas: [],
                    nutritionTargets: NutritionTargets(calories: 2400, proteinGrams: 150, carbohydrateGrams: 250, fatGrams: 70),
                    waterTargetMilliliters: 2500, createdAt: now, updatedAt: now)
    }

    @Test("Total is Activity's estimate; resting is resting energy for the minutes; active the rest")
    func split() throws {
        // MET 5.0 × 80 kg × 1 h = 400; resting 1 780 kcal/day × 60/1 440 ≈ 74.2.
        let split = try #require(StrengthActivity.energySplit(duration: 3_600, profile: profile(age: 30), now: now, calendar: calendar))
        #expect(split.total == StrengthActivity.estimatedKilocalories(duration: 3_600, weightKilograms: 80))
        #expect(split.total == 400)
        let resting = try #require(split.resting)
        #expect(abs(resting - 1_780.0 / 24) < 0.01)
        #expect(abs(split.active - (400 - 1_780.0 / 24)) < 0.01)
    }

    @Test("Without an age there's no resting part; active is the whole estimate")
    func noAge() throws {
        let split = try #require(StrengthActivity.energySplit(duration: 3_600, profile: profile(age: nil), now: now, calendar: calendar))
        #expect(split.resting == nil)
        #expect(split.active == split.total)
    }

    @Test("No profile, no split")
    func noProfile() {
        #expect(StrengthActivity.energySplit(duration: 3_600, profile: nil, now: now) == nil)
    }

    @Test("Active never goes below zero")
    func clamp() {
        #expect(StrengthActivity.EnergySplit(total: 50, resting: 80).active == 0)
        #expect(StrengthActivity.EnergySplit(total: 50, resting: nil).active == 50)
    }
}

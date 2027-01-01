import Foundation
import Testing
@testable import VESS

@Suite("Strength energy: active and resting")
struct StrengthEnergySplitTests {
    private let calendar = Calendar(identifier: .gregorian)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func profile(age: Int?, weight: Double = 80, sex: Sex = .male, height: Double = 180) -> UserProfile {
        UserProfile(id: UUID(), name: "", dateOfBirth: age.flatMap { calendar.date(byAdding: .year, value: -$0, to: now) },
                    sex: sex, heightCentimeters: height, weightKilograms: weight,
                    goalWeightKilograms: nil, goal: .buildMuscle, activityLevel: .moderate, dietaryPreference: .everything,
                    customDietDescription: nil, allergies: [], otherRestrictions: [], focusAreas: [],
                    nutritionTargets: NutritionTargets(calories: 2400, proteinGrams: 150, carbohydrateGrams: 250, fatGrams: 70),
                    waterTargetMilliliters: 2500, createdAt: now, updatedAt: now)
    }

    @Test("Total is Activity's estimate; resting is resting energy for the minutes; active the rest")
    func split() throws {
        // MET 3.5 × 80 kg × 1 h = 280; resting 1 780 kcal/day × 60/1 440 ≈ 74.2.
        let split = try #require(StrengthActivity.energySplit(duration: 3_600, profile: profile(age: 30), now: now, calendar: calendar))
        #expect(split.total == StrengthActivity.estimatedKilocalories(duration: 3_600, weightKilograms: 80))
        #expect(split.total == 280)
        let resting = try #require(split.resting)
        #expect(abs(resting - 1_780.0 / 24) < 0.01)
        #expect(abs(split.active - (280 - 1_780.0 / 24)) < 0.01)
    }

    @Test("Without an age or a height there's no resting part, and the summary says why")
    func missingProfile() throws {
        let noAge = try #require(StrengthActivity.energySplit(duration: 3_600, profile: profile(age: nil), now: now, calendar: calendar))
        #expect(noAge.resting == nil && noAge.missesProfile)
        #expect(noAge.total == 280)
        let noHeight = try #require(StrengthActivity.energySplit(duration: 3_600, profile: profile(age: 30, height: 0), now: now,
                                                                 calendar: calendar))
        #expect(noHeight.resting == nil && noHeight.missesProfile)
    }

    @Test("Under 18 there's no resting part, and no note about the profile")
    func underEighteen() throws {
        let split = try #require(StrengthActivity.energySplit(duration: 3_600, profile: profile(age: 16), now: now, calendar: calendar))
        #expect(split.resting == nil && !split.missesProfile)
        #expect(split.shown == split.total)
    }

    @Test("Female and unset sex use their own constants")
    func sexes() throws {
        // 1 780 − 5 − 161 = 1 614 a day; unset is the midpoint, 1 780 − 5 − 78 = 1 697.
        let female = try #require(StrengthActivity.energySplit(duration: 3_600, profile: profile(age: 30, sex: .female), now: now,
                                                               calendar: calendar)?.resting)
        #expect(abs(female - 1_614.0 / 24) < 0.01)
        let unset = try #require(StrengthActivity.energySplit(duration: 3_600, profile: profile(age: 30, sex: .notSpecified), now: now,
                                                              calendar: calendar)?.resting)
        #expect(abs(unset - 1_697.0 / 24) < 0.01)
    }

    @Test("A session counts at most 240 minutes, in both parts")
    func cap() throws {
        let split = try #require(StrengthActivity.energySplit(duration: 6 * 3_600, profile: profile(age: 30), now: now, calendar: calendar))
        #expect(split.total == 3.5 * 80 * 4)
        #expect(abs((split.resting ?? 0) - 1_780.0 / 6) < 0.01)
    }

    @Test("Resting never exceeds the total, so active stays at zero or more")
    func restingClamp() throws {
        // An extreme profile (10 kg, 250 cm): resting 1 577.5 kcal a day,
        // 1.10 a minute, above the MET total's 0.58.
        let split = try #require(StrengthActivity.energySplit(duration: 3_600, profile: profile(age: 18, weight: 10, height: 250),
                                                              now: now, calendar: calendar))
        #expect(split.resting == split.total)
        #expect(split.active == 0)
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

    @Test("The one shown number: Active with a split, the total without")
    func shown() {
        #expect(StrengthActivity.EnergySplit(total: 280, resting: 74).shown == 206)
        #expect(StrengthActivity.EnergySplit(total: 280, resting: nil).shown == 280)
    }

    @MainActor
    @Test("Activity's list shows the summary's number for a session, capped sessions too")
    func listMatchesSummary() throws {
        for minutes: Double in [52, 14 * 60] {
            let start = now.addingTimeInterval(-minutes * 60 - 3_600)
            let end = start.addingTimeInterval(minutes * 60)
            let session = WorkoutSession(title: "Upper body", start: start, end: end, exercises: [])
            let data = ActivityData(snapshot: nil, entered: [], now: now, calendar: calendar, sessions: [session],
                                    profile: profile(age: 30))
            let entry = try #require(data.entries(since: .distantPast).first)
            let summary = StrengthRules.summary(of: session, history: [], end: end, bodyWeightKg: 80)
            let split = try #require(StrengthActivity.energySplit(duration: summary.duration, profile: profile(age: 30), now: now,
                                                                  calendar: calendar))
            #expect(data.energy(for: entry) == split)
        }
        // By hand, 52 min, 80 kg, 30 years, 180 cm, male: total 3.5 × 80 × 52 / 60
        // = 242.7, rounded 243; resting (10 × 80 + 6.25 × 180 − 5 × 30 + 5 = 1 780
        // a day) × 52 / 1 440 = 64.28; Active 243 − 64.28 = 178.72.
        let start = now.addingTimeInterval(-2 * 3_600)
        let session = WorkoutSession(title: "Upper body", start: start, end: start.addingTimeInterval(52 * 60), exercises: [])
        let data = ActivityData(snapshot: nil, entered: [], now: now, calendar: calendar, sessions: [session],
                                profile: profile(age: 30))
        let entry = try #require(data.entries(since: .distantPast).first)
        let energy = try #require(data.energy(for: entry))
        #expect(energy.total == 243)
        #expect(abs(energy.shown - 178.72) < 0.01)
    }
}

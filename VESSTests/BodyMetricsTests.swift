import Foundation
import Testing
@testable import VESS

@Suite("Body metrics")
struct BodyMetricsTests {
    @Test("BMI is weight divided by height in meters squared")
    func bmiValue() throws {
        let bmi = try #require(BodyMassIndex(weightKilograms: 68, heightCentimeters: 178))

        // 68 / 1.78²
        #expect(bmi.value.isApproximately(21.4619, tolerance: 0.0001))
    }

    @Test("BMI is unavailable for non-positive inputs", arguments: [(0.0, 178.0), (68.0, 0.0), (-1.0, 178.0)])
    func bmiInvalid(weight: Double, height: Double) {
        #expect(BodyMassIndex(weightKilograms: weight, heightCentimeters: height) == nil)
    }

    @Test("Age comes from date of birth, so it never goes stale")
    func ageFromDateOfBirth() throws {
        let now = try TestClock.date(2026, 3, 10)
        var profile = MockData(now: now, calendar: TestClock.utc).profile

        #expect(profile.age(on: now, calendar: TestClock.utc) == 29)

        // The day before the 30th birthday is still 29.
        profile.dateOfBirth = try TestClock.date(1996, 3, 11)
        #expect(profile.age(on: now, calendar: TestClock.utc) == 29)

        profile.dateOfBirth = nil
        #expect(profile.age(on: now, calendar: TestClock.utc) == nil)
    }

    @Test("A profile edit that keeps the weight leaves a newer Apple Health weighing in front")
    func healthWeighingSurvivesProfileEdit() throws {
        let enteredAt = try TestClock.date(2026, 12, 10, 9)
        let yesterday = try TestClock.date(2026, 12, 15, 7)
        let today = try TestClock.date(2026, 12, 16, 12)
        var profile = MockData(now: enteredAt, calendar: TestClock.utc).profile
        profile.weightKilograms = 72
        profile = profile.stampedForSave(previous: nil, now: enteredAt)
        let health = BodyMassSample(kilograms: 70.4, measuredAt: yesterday)
        #expect(BodyRules.weight(profile: profile, health: health) == 70.4)

        // Today: only the name changes.
        var edited = profile
        edited.name = "Alex"
        edited = edited.stampedForSave(previous: profile, now: today)

        #expect(edited.updatedAt == today)
        #expect(edited.weightSavedAt == enteredAt)
        #expect(BodyRules.isFromHealth(profile: edited, health: health))
        #expect(BodyRules.weight(profile: edited, health: health) == 70.4)
    }

    @Test("A weight entered by hand after the latest Apple Health weighing wins")
    func enteredWeightNewerThanHealth() throws {
        let enteredAt = try TestClock.date(2026, 12, 10, 9)
        let today = try TestClock.date(2026, 12, 16, 12)
        var profile = MockData(now: enteredAt, calendar: TestClock.utc).profile
        profile.weightKilograms = 72
        profile = profile.stampedForSave(previous: nil, now: enteredAt)
        let health = BodyMassSample(kilograms: 70.4, measuredAt: try TestClock.date(2026, 12, 15, 7))

        var edited = profile
        edited.weightKilograms = 71
        edited = edited.stampedForSave(previous: profile, now: today)

        #expect(edited.weightSavedAt == today)
        #expect(BodyRules.weight(profile: edited, health: health) == 71)
    }

    @Test("Profiles from earlier builds keep their last save as the weight's date, then keep it")
    func earlierProfileWeightDate() throws {
        let savedAt = try TestClock.date(2026, 12, 1, 9)
        let today = try TestClock.date(2026, 12, 16, 12)
        var earlier = MockData(now: savedAt, calendar: TestClock.utc).profile
        earlier.updatedAt = savedAt
        earlier.weightUpdatedAt = nil
        #expect(earlier.weightSavedAt == savedAt)

        var edited = earlier
        edited.name = "Alex"
        #expect(edited.stampedForSave(previous: earlier, now: today).weightSavedAt == savedAt)
    }
    @Test("A target weight starts at BMI 18.5 for the height, rounded up to 0.1 kg",
          arguments: [(170.0, 53.5), (180.0, 60.0), (200.0, 74.0), (155.0, 44.5)])
    func minimumTargetWeight(height: Double, floor: Double) throws {
        let value = try #require(BodyRules.minimumTargetWeight(heightCentimeters: height))
        #expect(value.isApproximately(floor, tolerance: 0.0001))
        #expect(BodyMassIndex(weightKilograms: value, heightCentimeters: height).map { $0.value >= 18.5 } == true)
    }

    @Test("No target floor without a height")
    func minimumTargetWeightUnknownHeight() {
        #expect(BodyRules.minimumTargetWeight(heightCentimeters: 0) == nil)
    }
}

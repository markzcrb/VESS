import Foundation
import Testing
@testable import VESS

@MainActor
@Suite("Local store")
struct LocalStoreTests {
    @Test("A profile saved to the store can be read back")
    func profileRoundTrip() throws {
        let store = try LocalStore.inMemory()
        #expect(store.profile == nil)

        var profile = MockData(now: .now, calendar: TestClock.utc).profile
        profile.hydrationContributionOverrides = [.flatWhite: 85]
        try store.saveProfile(profile)

        #expect(store.profile?.id == profile.id)
        #expect(store.profile?.hydrationContributionOverrides?[.flatWhite] == 85)
    }

    @Test("Food entries are returned for their day only, oldest first")
    func foodEntriesByDay() throws {
        let store = try LocalStore.inMemory()
        let now = try TestClock.date(2026, 3, 10, 18)
        let data = MockData(now: now, calendar: TestClock.utc)
        for entry in data.foodLog.reversed() { try store.add(entry) }

        let today = store.foodEntries(on: now, calendar: TestClock.utc)
        #expect(today.count == data.foodLog.count)
        #expect(today.map(\.loggedAt) == today.map(\.loggedAt).sorted())

        let yesterday = try TestClock.date(2026, 3, 9, 12)
        #expect(store.foodEntries(on: yesterday, calendar: TestClock.utc).isEmpty)
    }

    @Test("Items logged at the same time keep one order: by name, then ID, whatever the insert order")
    func sameTimeEntriesOrder() throws {
        let now = try TestClock.date(2026, 3, 10, 12, 30)
        let user = UUID()
        func entry(_ name: String, id: UUID = UUID(), at date: Date) -> FoodLogEntry {
            FoodLogEntry(id: id, userID: user, foodID: nil, foodName: name, mealType: .lunch, quantity: 1,
                         servingUnit: .serving, nutrition: .zero, loggedAt: date)
        }
        let earlier = entry("Salmon poke", at: now.addingTimeInterval(-60))
        let rice = entry("brown rice", at: now)
        let edamame = entry("Edamame", at: now)
        let twinA = entry("Apple", id: try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000001")), at: now)
        let twinB = entry("Apple", id: try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000002")), at: now)
        let expected = [earlier.id, twinA.id, twinB.id, rice.id, edamame.id]

        // Time first, then a case-insensitive name, then the ID.
        #expect([edamame, twinB, rice, earlier, twinA].sorted(by: FoodLogEntry.isOrderedBefore).map(\.id) == expected)

        for order in [[edamame, twinB, rice, earlier, twinA], [twinA, earlier, rice, twinB, edamame]] {
            let store = try LocalStore.inMemory()
            for item in order { try store.add(item) }
            #expect(store.foodEntries(on: now, calendar: TestClock.utc).map(\.id) == expected)
        }
    }

    @Test("Drinks logged at the same time read A to Z, oldest first and newest first")
    func sameTimeDrinksOrder() throws {
        let now = try TestClock.date(2026, 3, 10, 12, 30)
        let user = UUID()
        func drink(_ name: String, at date: Date) -> HydrationLog {
            HydrationLog(id: UUID(), userID: user, drinkID: nil, drinkName: name, drinkType: .water,
                         volumeMilliliters: 250, hydrationContributionPercent: 100, calories: 0,
                         sugarGrams: 0, caffeineMilligrams: 0, loggedAt: date)
        }
        let earlier = drink("Tea", at: now.addingTimeInterval(-60))
        let water = drink("water", at: now)
        let coffee = drink("Coffee", at: now)
        let store = try LocalStore.inMemory()
        for item in [water, earlier, coffee] { try store.add(item) }

        let day = store.hydrationLogs(on: now, calendar: TestClock.utc)
        #expect(day.map(\.drinkName) == ["Tea", "Coffee", "water"])
        #expect(day.sorted(by: HydrationLog.isNewerFirst).map(\.drinkName) == ["Coffee", "water", "Tea"])
    }

    @Test("A day's entry count matches its entries, without fetching them, and follows a delete")
    func foodEntryCount() throws {
        let store = try LocalStore.inMemory()
        let now = try TestClock.date(2026, 3, 10, 18)
        let data = MockData(now: now, calendar: TestClock.utc)
        for entry in data.foodLog { try store.add(entry) }

        #expect(store.foodEntryCount(on: now, calendar: TestClock.utc) == store.foodEntries(on: now, calendar: TestClock.utc).count)
        let first = try #require(data.foodLog.first)
        try store.deleteFoodEntry(id: first.id)
        #expect(store.foodEntryCount(on: now, calendar: TestClock.utc) == data.foodLog.count - 1)
        #expect(store.foodEntryCount(on: try TestClock.date(2026, 3, 9, 12), calendar: TestClock.utc) == 0)
    }

    @Test("Deleting a hydration log removes it, which is how Undo works")
    func deleteHydration() throws {
        let store = try LocalStore.inMemory()
        let now = try TestClock.date(2026, 3, 10, 18)
        let log = DrinkPreset.water.drink(name: "Water").log(userID: UUID(), volumeMilliliters: 250, at: now)

        try store.add(log)
        #expect(store.hydrationLogs(on: now, calendar: TestClock.utc).map(\.id) == [log.id])

        try store.deleteHydrationLog(id: log.id)
        #expect(store.hydrationLogs(on: now, calendar: TestClock.utc).isEmpty)
    }

    @Test("Deleting all data clears every record and the profile")
    func deleteAll() throws {
        let store = try LocalStore.inMemory()
        let now = try TestClock.date(2026, 3, 10, 18)
        try store.seed(MockData(now: now, calendar: TestClock.utc))
        #expect(store.profile != nil)

        try store.deleteAllData()

        #expect(store.profile == nil)
        #expect(store.foodEntries(on: now, calendar: TestClock.utc).isEmpty)
        #expect(store.hydrationLogs(on: now, calendar: TestClock.utc).isEmpty)
        #expect(store.inventory.isEmpty)
    }
}

@MainActor
@Suite("Onboarding")
struct OnboardingDraftTests {
    private func completeDraft() -> OnboardingDraft {
        let draft = OnboardingDraft()
        draft.name = " Mark "
        draft.goal = .buildMuscle
        draft.ageText = "29"
        draft.sex = .male
        draft.heightText = "178"
        draft.weightText = "68,5"
        draft.activityLevel = .moderate
        draft.diet = .noRestrictions
        draft.alsoPrefer = [.highProtein]
        return draft
    }

    @Test("About you: one answer per step, each plausible; the name is optional")
    func basicsValidation() {
        let draft = completeDraft()
        for step in [OnboardingStep.name, .age, .sex, .height, .weight] {
            #expect(draft.isComplete(step))
        }

        draft.name = ""
        #expect(draft.isComplete(.name))

        draft.ageText = "8"
        #expect(!draft.isComplete(.age))
        draft.ageText = ""
        #expect(!draft.isComplete(.age))
        draft.ageText = "29"

        draft.sex = nil
        #expect(!draft.isComplete(.sex))
        draft.sex = .female

        draft.heightText = "17.8"
        #expect(!draft.isComplete(.height))
        draft.heightText = "178"

        draft.weightText = "12"
        #expect(!draft.isComplete(.weight))
        draft.weightText = "68,5"
        #expect(draft.isComplete(.weight))
    }

    @Test("About you comes right after Goal, in order, before Activity")
    func aboutYouOrder() {
        #expect(OnboardingStep.goal.next == .name)
        #expect(OnboardingStep.name.next == .age)
        #expect(OnboardingStep.age.next == .sex)
        #expect(OnboardingStep.sex.next == .height)
        #expect(OnboardingStep.height.next == .weight)
        #expect(OnboardingStep.weight.next == .activity)
        #expect(OnboardingStep.questions.count == 12)
    }

    @Test("The diet step needs one of P01's diets; also-prefer chips are optional")
    func dietStep() {
        let draft = completeDraft()
        draft.diet = nil
        #expect(!draft.isComplete(.diet))
        draft.diet = .vegetarian
        draft.alsoPrefer = []
        #expect(draft.isComplete(.diet))
    }

    @Test("The finished profile has calculated targets and trimmed answers")
    func makeProfile() throws {
        let now = try TestClock.date(2026, 3, 10)
        let profile = try #require(completeDraft().makeProfile(prefersAppleHealth: false, now: now, calendar: TestClock.utc))

        #expect(profile.name == "Mark")
        #expect(profile.weightKilograms == 68.5)
        #expect(profile.age(on: now, calendar: TestClock.utc) == 29)
        #expect(profile.prefersAppleHealth == false)
        #expect(profile.nutritionTargets.calories > 0)
        #expect(profile.waterTargetMilliliters == NutritionTargetCalculator.waterTargetMilliliters(weightKilograms: 68.5))
    }

    @Test("An incomplete draft makes no profile")
    func incomplete() {
        let draft = completeDraft()
        draft.goal = nil
        #expect(draft.makeProfile(prefersAppleHealth: true, now: .now, calendar: TestClock.utc) == nil)
    }
}

import Foundation

nonisolated struct UserProfile: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    var name: String
    /// Stored instead of age so the value never goes stale. See `age(on:calendar:)`.
    var dateOfBirth: Date?
    var sex: Sex
    var heightCentimeters: Double
    var weightKilograms: Double
    var goalWeightKilograms: Double?
    var goal: WellnessGoal
    var activityLevel: ActivityLevel
    var dietaryPreference: DietaryPreference
    /// Free-text description when `dietaryPreference` is `.custom`.
    var customDietDescription: String?
    var allergies: Set<Allergen>
    /// Restrictions not covered by `Allergen` ("Other" in onboarding).
    var otherRestrictions: [String]
    var focusAreas: Set<FocusArea>
    var nutritionTargets: NutritionTargets
    var waterTargetMilliliters: Double
    let createdAt: Date
    var updatedAt: Date
    /// The user's own hydration contribution defaults, per drink.
    var hydrationContributionOverrides: [DrinkPreset: Double]? = nil
    /// Whether the user wants Apple Health. Recorded in onboarding; permission
    /// is requested later, in context, never during onboarding.
    var prefersAppleHealth: Bool? = nil
    /// Daily steps goal; `nil` uses `defaultStepsTarget`.
    var stepsTarget: Int? = nil
    /// Cycle tracking, opt-in from You. `nil` (every profile from earlier
    /// builds) is off.
    var cycleTrackingEnabled: Bool? = nil
    /// Diet, preferences, avoid list and meal times (P01). `nil` in profiles
    /// from earlier builds until `UserProfile.migrated(_:)` fills it from
    /// `dietaryPreference`, `customDietDescription` and `otherRestrictions`.
    var nutritionPreferences: NutritionPreferences? = nil
    /// Set in You › Body; kept on this iPhone. Hides BMI and anything about
    /// losing weight.
    var isPregnant: Bool? = nil
    /// The sleep target on H01; `nil` is 8 h.
    var sleepTargetMinutes: Int? = nil
    /// Grams a day; `nil` uses the default. Shown on F01 and Macros, never in Fuel.
    var fiberTargetGrams: Double? = nil
    /// No reminders in these hours; `nil` is 22:00–07:00.
    var quietHours: QuietHours? = nil
    /// Today's rings, in order, as raw values so a ring a later build drops
    /// never breaks decoding. `nil` (profiles from earlier builds) is the
    /// default strip. See `todayRingList`.
    var todayRings: [String]? = nil
    /// "Save as my drink" in Custom…: the user's own drinks, after the
    /// standard chips in the drink sheet. `nil` in earlier profiles.
    var savedDrinks: [SavedDrink]? = nil
    /// Strength weights are shown in this unit and always stored in kg.
    /// `nil` in earlier profiles: kilograms.
    var strengthWeightUnit: WeightUnit? = nil
    /// When `weightKilograms` was last entered. Other profile edits leave it
    /// alone, so they never make an Apple Health weighing look older. `nil`
    /// in earlier profiles until the next save fills it.
    var weightUpdatedAt: Date? = nil

    static let defaultSleepTargetMinutes = 8 * 60
    /// EFSA adequate intake for adults.
    static let defaultFiberTargetGrams = 25.0

    /// Offered unless Sex is Male; a stored value is ignored for Male.
    var canBePregnant: Bool { sex != .male }
    var pregnant: Bool { canBePregnant && (isPregnant ?? false) }
    /// The goal screens and suggestions use: during pregnancy "lose weight"
    /// counts as maintaining. The stored goal comes back when Pregnant is off.
    var effectiveGoal: WellnessGoal { pregnant && goal == .loseWeight ? .maintainWeight : goal }
    var dailySleepTargetMinutes: Int { sleepTargetMinutes ?? Self.defaultSleepTargetMinutes }
    var dailyFiberTargetGrams: Double { fiberTargetGrams ?? Self.defaultFiberTargetGrams }
    /// The rings to show, in the user's order (BMI only where H04 shows it).
    func todayRingList(on now: Date, calendar: Calendar) -> [TodayRing] {
        TodayRingRules.rings(stored: todayRings, cycleTrackingOn: isCycleTrackingOn, showsBMI: BodyRules.showsBMI(profile: self, now: now, calendar: calendar))
    }

    static let defaultStepsTarget = 8_000

    var dailyStepsTarget: Int { stepsTarget ?? Self.defaultStepsTarget }

    /// When the profile weight was entered (earlier profiles: their last save).
    var weightSavedAt: Date { weightUpdatedAt ?? updatedAt }

    /// This profile as saved at `now`: `updatedAt` moves; `weightUpdatedAt`
    /// moves only when the weight changed (or for a first save).
    func stampedForSave(previous: UserProfile?, now: Date) -> UserProfile {
        var saved = self
        saved.updatedAt = now
        if let previous, previous.weightKilograms == weightKilograms {
            saved.weightUpdatedAt = previous.weightSavedAt
        } else if previous != nil || weightUpdatedAt == nil {
            saved.weightUpdatedAt = now
        }
        return saved
    }
    var isCycleTrackingOn: Bool { cycleTrackingEnabled ?? false }

    func age(on date: Date, calendar: Calendar) -> Int? {
        guard let dateOfBirth else { return nil }
        return calendar.dateComponents([.year], from: dateOfBirth, to: date).year
    }

    /// The hydration contribution to use for `preset`: the user's own value if set.
    func hydrationContributionPercent(for preset: DrinkPreset) -> Double {
        hydrationContributionOverrides?[preset] ?? preset.defaultHydrationContributionPercent
    }
}

/// Used only to estimate energy needs. `.notSpecified` is always allowed.
nonisolated enum Sex: String, Codable, CaseIterable, Sendable {
    case female
    case male
    case notSpecified
}

nonisolated enum WellnessGoal: String, Codable, CaseIterable, Sendable {
    case loseWeight
    case maintainWeight
    case gainWeight
    case buildMuscle
    case eatHealthier
    case improveEnergy
    case improveConsistency
}

nonisolated enum ActivityLevel: String, Codable, CaseIterable, Sendable {
    case sedentary
    case light
    case moderate
    case active
    case veryActive
}

nonisolated enum DietaryPreference: String, Codable, CaseIterable, Sendable {
    case everything
    case vegetarian
    case vegan
    case highProtein
    case lowCarb
    case custom
}

/// What the user wants VESS to focus on ("What matters to you?").
nonisolated enum FocusArea: String, Codable, CaseIterable, Sendable {
    case nutrition
    case fitness
    case energy
    case hydration
    case budget
    case foodWaste
    case mealPlanning
}

/// Daily targets. Calculated deterministically (never by AI) and editable by the user.
nonisolated struct NutritionTargets: Codable, Hashable, Sendable {
    var calories: Double
    var proteinGrams: Double
    var carbohydrateGrams: Double
    var fatGrams: Double
}

import Foundation

/// Finished strength sessions in Activity (strength prompt §6), next to
/// entered and recorded workouts: duration, volume and an energy estimate.
///
/// Local to the Activity screens: sessions never become `Workout` values in
/// the store, so they don't reach `store.workouts`, Today's rings or Coach.
/// The 1.0 `Workout` entries of type `.strength` stay as they are; a session
/// and such an entry are separate records, so neither is counted twice.
nonisolated enum StrengthActivity {
    /// A finished session as Activity shows it.
    struct Session: Identifiable, Hashable, Sendable {
        let id: UUID
        let title: String
        let start: Date
        let end: Date
        let minutes: Int
        /// Done working sets only, as in the summary.
        let volumeKg: Double
        /// Always an estimate (shown with "≈"); `nil` without a body weight.
        let estimatedKilocalories: Double?
    }

    /// One row in an Activity workout list.
    enum Entry: Identifiable, Hashable, Sendable {
        case workout(Workout)
        case strength(Session)

        var id: UUID {
            switch self {
            case .workout(let workout): workout.id
            case .strength(let session): session.id
            }
        }

        var completedAt: Date? {
            switch self {
            case .workout(let workout): workout.completedAt
            case .strength(let session): session.end
            }
        }

        var type: WorkoutType {
            switch self {
            case .workout(let workout): workout.type
            case .strength: .strength
            }
        }
    }

    /// A logged session's MET: 3.5, Compendium of Physical Activities 02054
    /// ("resistance training, multiple exercises, 8–15 reps at varied
    /// resistance"; Wave 11, Mark). Sessions record no effort and include
    /// rests between sets. Entered strength workouts keep their own
    /// easy / moderate / hard values (`WorkoutEnergy.met`).
    static let met = 3.5

    /// The most one session counts for in Activity: 4 hours.
    static let maxMinutes = 240

    /// A finished session's minutes, at most `maxMinutes`: for Activity and the Plan tab.
    static func cappedMinutes(start: Date, end: Date) -> Double {
        min(max(0, end.timeIntervalSince(start)) / 60, Double(maxMinutes))
    }

    /// A session's whole minutes, at most `maxMinutes`.
    static func minutes(duration: TimeInterval) -> Int {
        min(Int((duration / 60).rounded()), maxMinutes)
    }

    /// The energy estimate Activity shows for a session: strength at
    /// `met` for its (capped) minutes. `nil` without a body weight.
    static func estimatedKilocalories(duration: TimeInterval, weightKilograms: Double?) -> Double? {
        weightKilograms.flatMap {
            WorkoutEnergy.estimate(met: met, minutes: minutes(duration: duration), weightKilograms: $0)
        }
    }

    /// A session's energy in two parts, display only. `total` is the same
    /// MET estimate as Activity (`estimatedKilocalories`); it is gross, so it
    /// already holds what the body burns at rest. `resting` is that share:
    /// resting energy (Mifflin-St Jeor, from the profile) for the session's
    /// capped minutes; `nil` without an age or height (`missesProfile`),
    /// under 18 (adults only, as BMI: `BodyRules.minimumAge`) or when the formula gives nothing.
    /// `active` is the rest of the total.
    struct EnergySplit: Hashable, Sendable {
        let total: Double
        let resting: Double?
        /// No split because the profile has no age or height: the one case
        /// the summary says so.
        var missesProfile = false
        var active: Double { max(total - (resting ?? 0), 0) }
        /// The one number a session shows where there's room for one (the
        /// summary's first row, Activity's list): Active with a split, the
        /// workout total without one.
        var shown: Double { resting == nil ? total : active }
    }

    /// `nil` without a body weight, as `estimatedKilocalories`.
    static func energySplit(duration: TimeInterval, profile: UserProfile?, now: Date,
                            calendar: Calendar = .current) -> EnergySplit? {
        guard let profile,
              let total = estimatedKilocalories(duration: duration, weightKilograms: profile.weightKilograms) else { return nil }
        guard let age = profile.age(on: now, calendar: calendar), age > 0, profile.heightCentimeters > 0 else {
            return EnergySplit(total: total, resting: nil, missesProfile: true)
        }
        guard age >= BodyRules.minimumAge else { return EnergySplit(total: total, resting: nil) }
        return EnergySplit(total: total, resting: restingPerDay(profile, age: age).map {
            min($0 * Double(minutes(duration: duration)) / (24 * 60), total)
        })
    }

    /// The profile's resting energy per day, or `nil` when the formula gives
    /// nothing above zero.
    private static func restingPerDay(_ profile: UserProfile, age: Int) -> Double? {
        let input = NutritionTargetCalculator.Input(sex: profile.sex, ageYears: age, heightCentimeters: profile.heightCentimeters,
                                                    weightKilograms: profile.weightKilograms, activityLevel: profile.activityLevel,
                                                    goal: profile.goal, dietaryPreference: profile.dietaryPreference)
        let resting = NutritionTargetCalculator.restingEnergy(for: input)
        return resting > 0 ? resting : nil
    }

    /// `nil` for the open (unfinished) session.
    static func session(_ session: WorkoutSession, weightKilograms: Double?) -> Session? {
        guard let end = session.end else { return nil }
        let summary = StrengthRules.summary(of: session, history: [], end: end, bodyWeightKg: weightKilograms)
        // A session left open (overnight, say) counts at most 4 hours in
        // Activity and its energy; the session screen keeps the real time.
        let minutes = Self.minutes(duration: summary.duration)
        let energy = estimatedKilocalories(duration: summary.duration, weightKilograms: weightKilograms)
        return Session(id: session.id, title: session.title, start: session.start, end: end, minutes: minutes,
                       volumeKg: summary.totalVolumeKg, estimatedKilocalories: energy)
    }

    /// Workouts and finished sessions completed on or after `start`, newest first.
    static func entries(workouts: [Workout], sessions: [WorkoutSession], since start: Date,
                        weightKilograms: Double?) -> [Entry] {
        let fromWorkouts = workouts.map(Entry.workout)
        // Filtered before summarising: Activity asks several times per render.
        let fromSessions = sessions.filter { ($0.end ?? .distantPast) >= start }
            .compactMap { session($0, weightKilograms: weightKilograms) }.map(Entry.strength)
        return (fromWorkouts + fromSessions)
            .filter { ($0.completedAt ?? .distantPast) >= start }
            .sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
    }
}

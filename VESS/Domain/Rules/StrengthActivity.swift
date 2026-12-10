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

    /// Sessions record no effort, so the energy estimate uses moderate:
    /// the middle MET for strength (5.0), neither flattering nor harsh.
    static let assumedEffort: WorkoutEffort = .moderate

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
    /// `assumedEffort` for its (capped) minutes. `nil` without a body weight.
    static func estimatedKilocalories(duration: TimeInterval, weightKilograms: Double?) -> Double? {
        weightKilograms.flatMap {
            WorkoutEnergy.estimate(type: .strength, effort: assumedEffort, minutes: minutes(duration: duration), weightKilograms: $0)
        }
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

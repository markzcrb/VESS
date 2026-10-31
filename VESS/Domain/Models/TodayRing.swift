import Foundation

/// One ring the user can show in Today's strip, in their order.
nonisolated enum TodayRing: String, CaseIterable, Codable, Sendable {
    case fuel, energy, protein, carbs, fat, fiber, water, caffeine
    case steps, activeEnergy
    case sleep, restingHeartRate, hrv, cycleDay, bmi, weight
    case stress, habits

    /// The groups of the Edit rings sheet's Add list.
    nonisolated enum Group: CaseIterable, Sendable {
        case nutrition, activity, body, mind
    }

    var group: Group {
        switch self {
        case .fuel, .energy, .protein, .carbs, .fat, .fiber, .water, .caffeine: .nutrition
        case .steps, .activeEnergy: .activity
        case .sleep, .restingHeartRate, .hrv, .cycleDay, .bmi, .weight: .body
        case .stress, .habits: .mind
        }
    }

    /// Read from Apple Health: "—" until Health has data.
    var isHealth: Bool {
        switch self {
        case .steps, .activeEnergy, .sleep, .restingHeartRate, .hrv, .stress: true
        default: false
        }
    }
}

/// The strip's rules: which rings, in what order, within 1…12.
nonisolated enum TodayRingRules {
    static let defaultRings: [TodayRing] = [.fuel, .energy, .protein, .water, .steps]
    static let minimum = 1
    static let maximum = 12
    /// 30 g a day, the usual adult guideline (DGE): Coach's fibre chart only.
    /// The Fibre ring reads the user's own target (`dailyFiberTargetGrams`).
    static let fiberTargetGrams = 30.0
    /// Coach's today card and bars for workouts: minutes against a 30-minute day.
    static let workoutMinutesGoal = 30.0
    /// Sugar against a 50 g daily limit, shown like caffeine (never red).
    static let sugarLimitGrams = 50.0

    /// Rings that can be chosen: Cycle day only while cycle tracking is on,
    /// BMI only where H04 shows it (adults, not during pregnancy).
    static func available(cycleTrackingOn: Bool, showsBMI: Bool = true) -> [TodayRing] {
        TodayRing.allCases.filter { isAvailable($0, cycleTrackingOn: cycleTrackingOn, showsBMI: showsBMI) }
    }

    private static func isAvailable(_ ring: TodayRing, cycleTrackingOn: Bool, showsBMI: Bool) -> Bool {
        switch ring {
        case .cycleDay: cycleTrackingOn
        case .bmi: showsBMI
        default: true
        }
    }

    /// The stored choice made safe to show: unknown or repeated rings and
    /// Cycle day (while tracking is off) dropped, at most 12, and the
    /// default when nothing is left. `nil` (every profile from before) is
    /// the default.
    static func rings(stored: [String]?, cycleTrackingOn: Bool, showsBMI: Bool = true) -> [TodayRing] {
        guard let stored else { return defaultRings }
        var seen: Set<TodayRing> = []
        let rings = stored.compactMap(TodayRing.init(rawValue:)).filter { ring in
            guard isAvailable(ring, cycleTrackingOn: cycleTrackingOn, showsBMI: showsBMI) else { return false }
            return seen.insert(ring).inserted
        }
        return rings.isEmpty ? defaultRings : Array(rings.prefix(maximum))
    }

    static func canAdd(_ rings: [TodayRing]) -> Bool { rings.count < maximum }
    static func canRemove(_ rings: [TodayRing]) -> Bool { rings.count > minimum }

    static func adding(_ ring: TodayRing, to rings: [TodayRing]) -> [TodayRing] {
        guard canAdd(rings), !rings.contains(ring) else { return rings }
        return rings + [ring]
    }

    static func removing(_ ring: TodayRing, from rings: [TodayRing]) -> [TodayRing] {
        guard canRemove(rings) else { return rings }
        return rings.filter { $0 != ring }
    }
}

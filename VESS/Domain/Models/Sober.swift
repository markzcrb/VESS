import Foundation

/// Something the user wants to stop, for S01 Sober. Stays on this iPhone.
nonisolated enum SoberKind: String, Codable, CaseIterable, Sendable {
    case alcohol, smoking, vaping, cannabis, caffeine, sugar, gambling, other

    /// Sleep and recovery is compared only for these (S01).
    var comparesRecovery: Bool {
        switch self {
        case .alcohol, .smoking, .vaping, .cannabis, .caffeine: true
        case .sugar, .gambling, .other: false
        }
    }
}

/// One tracker (S02). Several are allowed.
nonisolated struct SoberTracker: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    var kind: SoberKind
    /// For `.other`.
    var customName: String?
    var startDate: Date
    /// 7, 14, 30, 60, 90, 180 or 365; `nil` for no goal.
    var goalDays: Int?
    /// Money kept: what one unit cost, and what a unit is ("a pack").
    var costPerUnit: Double?
    var unitName: String?
    /// Units per week before the start.
    var baselinePerWeek: Double?
    /// Private: only the user sees it, and it never goes to Coach.
    var reason: String?
    /// The daily check-in reminder (hour and minute), if on.
    var checkInTime: DateComponents?
    var isPaused = false
    let createdAt: Date
}

/// Something that happened on a tracker's day.
nonisolated struct SoberEvent: Identifiable, Codable, Hashable, Sendable {
    enum Mood: String, Codable, CaseIterable, Sendable {
        case easy, okay, hard
    }

    enum Kind: Codable, Hashable, Sendable {
        /// How's today? One per day; editable.
        case checkIn(Mood)
        /// The note is private and never goes to Coach.
        case craving(note: String?)
        /// Restarts the streak; the history stays.
        case slip(note: String?)
    }

    let id: UUID
    let trackerID: UUID
    var date: Date
    var kind: Kind

    var mood: Mood? {
        if case .checkIn(let mood) = kind { return mood }
        return nil
    }
    var isCraving: Bool {
        if case .craving = kind { return true }
        return false
    }
    var isSlip: Bool {
        if case .slip = kind { return true }
        return false
    }
}

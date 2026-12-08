import Foundation

/// The rest after a checked set (W02). It runs on wall-clock time: only its
/// start and end are kept, so it needs no ticking, carries on while the app
/// is in the background, and survives a kill inside the saved session.
///
/// States: no rest (`nil` on the session) → running → over at `endsAt`. A
/// new checked set replaces it; Skip, un-checking its set, Finish and
/// Discard remove it.
nonisolated struct RestTimer: Codable, Hashable, Sendable {
    /// What −15 s and +15 s change.
    static let step: TimeInterval = 15

    /// The exercise and set whose check started it.
    let exerciseID: UUID
    let setID: UUID
    let startedAt: Date
    private(set) var endsAt: Date

    init(exerciseID: UUID, setID: UUID, startedAt: Date, seconds: Int) {
        self.exerciseID = exerciseID
        self.setID = setID
        self.startedAt = startedAt
        self.endsAt = startedAt.addingTimeInterval(TimeInterval(max(0, seconds)))
    }

    /// The whole rest, with every −15 s and +15 s: "of 2:00".
    var duration: TimeInterval { endsAt.timeIntervalSince(startedAt) }

    func remaining(at now: Date) -> TimeInterval {
        max(0, endsAt.timeIntervalSince(now))
    }

    func isOver(at now: Date) -> Bool {
        now >= endsAt
    }

    /// The share still to go, 1 at the start and 0 at the end: the W02 ring.
    func fractionLeft(at now: Date) -> Double {
        duration > 0 ? remaining(at: now) / duration : 0
    }

    /// −15 s or +15 s. Never ends before `now`: −15 s with less left ends
    /// the rest now. A rest that is over doesn't change.
    mutating func adjust(by seconds: TimeInterval, now: Date) {
        guard !isOver(at: now) else { return }
        endsAt = max(now, endsAt.addingTimeInterval(seconds))
    }
}

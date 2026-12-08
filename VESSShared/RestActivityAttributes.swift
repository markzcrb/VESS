import ActivityKit
import Foundation

/// The strength session's Live Activity (W02), shared by the app and the
/// VESSRestActivity extension. One per open session; the app starts it at the
/// first rest and ends it when the session is finished or discarded.
///
/// The strings are made in the app, already localised and in the user's
/// unit, so the extension only lays them out.
nonisolated struct RestActivityAttributes: ActivityAttributes {
    nonisolated struct ContentState: Codable, Hashable, Sendable {
        /// The rest running now; `nil` between rests. A rest that ran out
        /// while the app was in the background shows as over by its end
        /// date: the app can't update the activity then.
        var restStartedAt: Date?
        var restEndsAt: Date?
        /// "Bench press": the exercise whose set started the rest.
        var exerciseName: String
        /// "Set 3 · 72.5 kg × 8", or `nil` when every set is done.
        var nextSet: String?
        /// "Next: Bench press · set 3 · 72.5 kg × 8", or `nil` when every set is done.
        var nextSetFull: String?

        /// The rest's interval, when one is set and has a length.
        var restInterval: ClosedRange<Date>? {
            guard let restStartedAt, let restEndsAt, restEndsAt > restStartedAt else { return nil }
            return restStartedAt...restEndsAt
        }
    }

    /// "Upper body".
    var sessionTitle: String
}

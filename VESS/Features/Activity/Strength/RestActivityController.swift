import ActivityKit
import Foundation
import OSLog

/// The strength session's Live Activity (W02 on the Lock Screen and in the
/// Dynamic Island). One per open session: it starts at the first rest, stays
/// between rests (showing the next set) and ends with the session.
///
/// Holds no state of its own: the running activity is always looked up in
/// `Activity.activities`, so one left from an earlier launch is adopted
/// rather than doubled.
@MainActor
final class RestActivityController {
    private static let logger = Logger(subsystem: AppLog.subsystem, category: "RestActivity")

    /// Every ActivityKit call runs in order, one after another: an end
    /// still in flight is never adopted or updated by a later sync.
    private var queue: Task<Void, Never>?

    func sync(engine: StrengthSessionEngine, display: StrengthDisplay) {
        // Before launch has looked for a session left open, no session
        // doesn't mean none: its activity must not be ended.
        guard engine.session != nil || engine.hasLookedForOpenSession else { return }
        let session = engine.session
        let state = session.map { Self.state(engine: engine, session: $0, display: display) }
        let startsActivity = engine.rest != nil
        let previous = queue
        queue = Task {
            await previous?.value
            await Self.apply(state, title: session?.title, startsActivity: startsActivity)
        }
    }

    /// Ends every rest activity: Delete all data.
    static func endAll() {
        Task { await endAll() }
    }

    private static func endAll() async {
        for activity in Activity<RestActivityAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }

    /// No state (no session): ends them all. Otherwise updates the running
    /// one, or starts one at a rest.
    private static func apply(_ state: RestActivityAttributes.ContentState?, title: String?, startsActivity: Bool) async {
        guard let state, let title else {
            await endAll()
            return
        }
        let activities = Activity<RestActivityAttributes>.activities.filter {
            $0.activityState == .active || $0.activityState == .stale
        }
        if let activity = activities.first {
            // Any extra one (it shouldn't happen) goes.
            for extra in activities.dropFirst() {
                await extra.end(nil, dismissalPolicy: .immediate)
            }
            guard activity.content.state != state else { return }
            await activity.update(ActivityContent(state: state, staleDate: state.restEndsAt))
        } else if startsActivity, ActivityAuthorizationInfo().areActivitiesEnabled {
            do {
                _ = try Activity.request(attributes: RestActivityAttributes(sessionTitle: title),
                                         content: ActivityContent(state: state, staleDate: state.restEndsAt), pushType: nil)
            } catch {
                logger.error("Starting the rest activity failed: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    private static func state(engine: StrengthSessionEngine, session: WorkoutSession,
                              display: StrengthDisplay) -> RestActivityAttributes.ContentState {
        let rest = engine.rest
        let next = engine.nextSet
        let name = rest.flatMap { engine.exercise(id: $0.exerciseID)?.exerciseName }
            ?? next?.exercise.exerciseName
            ?? session.title
        return RestActivityAttributes.ContentState(
            restStartedAt: rest?.startedAt,
            restEndsAt: rest?.endsAt,
            exerciseName: name,
            nextSet: next.map { display.nextSet($0.set, in: $0.exercise) },
            nextSetFull: next.map { display.nextSetFull($0.set, in: $0.exercise) }
        )
    }
}

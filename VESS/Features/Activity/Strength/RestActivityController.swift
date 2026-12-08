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

    func sync(engine: StrengthSessionEngine, display: StrengthDisplay) {
        guard let session = engine.session else {
            Self.endAll()
            return
        }
        let state = Self.state(engine: engine, session: session, display: display)
        let content = ActivityContent(state: state, staleDate: state.restEndsAt)
        let activities = Activity<RestActivityAttributes>.activities.filter {
            $0.activityState == .active || $0.activityState == .stale
        }
        if let activity = activities.first {
            // Any extra one (it shouldn't happen) goes.
            for extra in activities.dropFirst() {
                Task { await extra.end(nil, dismissalPolicy: .immediate) }
            }
            guard activity.content.state != state else { return }
            Task { await activity.update(content) }
        } else if engine.rest != nil, ActivityAuthorizationInfo().areActivitiesEnabled {
            do {
                _ = try Activity.request(attributes: RestActivityAttributes(sessionTitle: session.title),
                                         content: content, pushType: nil)
            } catch {
                Self.logger.error("Starting the rest activity failed: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    /// Ends every rest activity at once: no session, or Delete all data.
    static func endAll() {
        for activity in Activity<RestActivityAttributes>.activities {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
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

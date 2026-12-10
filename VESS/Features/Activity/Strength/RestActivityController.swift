import ActivityKit
import Foundation
import OSLog

/// The strength session's Live Activity (W02 on the Lock Screen and in the
/// Dynamic Island). One per rest: it starts (or updates) when a rest starts,
/// and ends when the rest is over, skipped or the session ends.
///
/// A rest that is over ends the activity with its final "Rest is over"
/// content, kept on the Lock Screen until `overLinger` after the rest's end.
/// The app can only end it while it runs: a rest that runs out with the app
/// suspended shows the over state (compact "Go") until the app is next active.
///
/// Holds no state of its own: the running activity is always looked up in
/// `Activity.activities`, so one left from an earlier launch is adopted
/// rather than doubled.
@MainActor
final class RestActivityController {
    private static let logger = Logger(subsystem: AppLog.subsystem, category: "RestActivity")

    /// How long a finished rest stays on the Lock Screen after its end.
    static let overLinger: TimeInterval = 120

    /// Every ActivityKit call runs in order, one after another: an end
    /// still in flight is never adopted or updated by a later sync.
    private var queue: Task<Void, Never>?

    func sync(engine: StrengthSessionEngine, display: StrengthDisplay) {
        // Before launch has looked for a session left open, no session
        // doesn't mean none: its activity must not be ended.
        guard engine.session != nil || engine.hasLookedForOpenSession else { return }
        let session = engine.session
        let state = session.map { Self.state(engine: engine, session: $0, display: display) }
        let isResting = engine.rest != nil
        let previous = queue
        queue = Task {
            await previous?.value
            await Self.apply(state, title: session?.title, isResting: isResting)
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

    /// No state (no session): ends them all at once. A rest running: updates
    /// the running activity or starts one. No rest (over or skipped): ends it,
    /// showing "Rest is over" until `overLinger` after the rest's end.
    private static func apply(_ state: RestActivityAttributes.ContentState?, title: String?, isResting: Bool) async {
        guard let state, let title else {
            await endAll()
            return
        }
        let all = Activity<RestActivityAttributes>.activities
        let activities = all.filter { $0.activityState == .active || $0.activityState == .stale }
        guard isResting else {
            for activity in activities {
                await endOver(activity, next: state)
            }
            return
        }
        // A new rest: the last one's "Rest is over", still lingering, goes now.
        for ended in all where ended.activityState == .ended {
            await ended.end(nil, dismissalPolicy: .immediate)
        }
        if let activity = activities.first {
            // Any extra one (it shouldn't happen) goes.
            for extra in activities.dropFirst() {
                await extra.end(nil, dismissalPolicy: .immediate)
            }
            guard activity.content.state != state else { return }
            await activity.update(ActivityContent(state: state, staleDate: state.restEndsAt))
        } else if ActivityAuthorizationInfo().areActivitiesEnabled {
            do {
                _ = try Activity.request(attributes: RestActivityAttributes(sessionTitle: title),
                                         content: ActivityContent(state: state, staleDate: state.restEndsAt), pushType: nil)
            } catch {
                logger.error("Starting the rest activity failed: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    /// Ends a rest's activity: its last rest shown as over (a skipped rest
    /// ends now), the next set from `next`, gone `overLinger` after the end.
    private static func endOver(_ activity: Activity<RestActivityAttributes>, next: RestActivityAttributes.ContentState) async {
        let now = Date.now
        let last = activity.content.state
        let end = min(last.restEndsAt ?? now, now)
        var final = next
        final.restStartedAt = last.restStartedAt.map { min($0, end) }
        final.restEndsAt = end
        final.exerciseName = last.exerciseName
        let dismissal = end.addingTimeInterval(overLinger)
        await activity.end(ActivityContent(state: final, staleDate: nil),
                           dismissalPolicy: dismissal > now ? .after(dismissal) : .immediate)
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
            nextSetFull: next.map { display.nextSetFull($0.set, in: $0.exercise) }
        )
    }
}

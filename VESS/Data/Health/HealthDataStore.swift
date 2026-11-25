import Foundation
import Observation
import OSLog

/// Holds the Apple Health state for screens and runs the read-only reader
/// (steps, workouts, active energy, weight). Until the user connects, the
/// state is `.notConnected` and screens show "—"; steps are never estimated.
@Observable
final class HealthDataStore {
    var state: HealthSyncState
    /// The last authorization or read error, as text (shown on the Debug
    /// Apple Health screen). Kinds that failed alone are in the snapshot's
    /// `readIssues`.
    private(set) var lastError: String?
    /// When a read last succeeded; `nil` before the first one this launch.
    private(set) var lastSuccessAt: Date?

    private let service: (any HealthService)?
    /// Whether the user has been through the permission sheet. Health never
    /// tells apps whether read access was granted, only whether it asked.
    private var didRequestAccess: Bool
    /// Off for demo stores, so a demo never marks the real app as connected.
    private let remembersAccess: Bool
    private let logger = Logger(subsystem: AppLog.subsystem, category: "Health")
    /// Asked for newly added types this launch already.
    private var didAskForNewTypes = false

    /// DEBUG `-healthNoReask`: read as an older build would, without asking
    /// for new types first, to see the errors that causes.
    private static var skipsReask: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-healthNoReask")
        #else
        false
        #endif
    }

    private static let accessKey = "health.didRequestAccess"

    init(state: HealthSyncState = .notConnected, service: (any HealthService)? = nil, didRequestAccess: Bool? = nil, lastSuccessAt: Date? = nil) {
        self.state = state
        self.lastSuccessAt = lastSuccessAt
        self.service = service
        self.remembersAccess = didRequestAccess == nil
        self.didRequestAccess = didRequestAccess ?? UserDefaults.standard.bool(forKey: Self.accessKey)
    }

    /// Apple Health exists on this device and there is a reader.
    var canConnect: Bool { service?.isAvailable == true }
    /// The user has been through the permission sheet (B03 hides Connect).
    var hasConnected: Bool { didRequestAccess }

    /// "Restore from Apple Health" (returning user, nothing else to restore):
    /// asks for and reads sex, date of birth, height and weight. `nil` when
    /// there's no Health here or the request failed.
    func readBasics() async -> HealthProfileBasics? {
        guard let service else { return nil }
        do {
            return try await service.profileBasics()
        } catch {
            logger.error("Reading the profile basics failed: \(HealthReadLog.describe(error), privacy: .public)")
            return nil
        }
    }

    /// "Connect Apple Health": the system sheet, then a first read.
    func connect(stepsTarget: Int) async {
        guard await requestAccess() else { return }
        await refresh(stepsTarget: stepsTarget)
    }

    /// The system sheet only. `true` when the request completed: the user
    /// went through the sheet (or had already), whatever they chose there,
    /// since Health never tells apps whether read access was granted.
    /// `false` with no Health here or when the request failed.
    @discardableResult
    func requestAccess() async -> Bool {
        // No Health on this device (iPad, restricted): no sheet, and no
        // failed state for someone who never connected.
        guard let service, service.isAvailable else { return false }
        do {
            try await service.requestAuthorization()
        } catch {
            lastError = HealthReadLog.describe(error)
            logger.error("Health authorization failed: \(self.lastError ?? "", privacy: .public)")
            state = .failed(lastKnown: state.snapshot)
            return false
        }
        didRequestAccess = true
        if remembersAccess { UserDefaults.standard.set(true, forKey: Self.accessKey) }
        return true
    }

    /// Stale values on screen (`HealthFreshness`).
    var isStale: Bool { HealthFreshness.isStale(state, lastSuccess: lastSuccessAt, now: AppClock.now) }

    /// When Health was last updated, for "updated 3 h ago".
    var updatedAt: Date? { lastSuccessAt ?? state.snapshot?.updatedAt }

    /// Reads again if the user has connected. The last values stay on
    /// screen while it reads, and after a failure (D07).
    func refresh(stepsTarget: Int) async {
        guard let service, didRequestAccess else { return }
        let lastKnown = state.snapshot
        if lastKnown == nil { state = .syncing }
        // Connected with a build that read fewer types: ask once for the new
        // ones (the sheet lists only those), so they don't stay undetermined.
        if !didAskForNewTypes, !Self.skipsReask, await service.needsAuthorization() {
            didAskForNewTypes = true
            do {
                try await service.requestAuthorization()
            } catch {
                lastError = HealthReadLog.describe(error)
                logger.error("Health authorization for new types failed: \(self.lastError ?? "", privacy: .public)")
            }
        }
        do {
            if let snapshot = try await service.snapshot(now: AppClock.now, calendar: .current, stepsTarget: stepsTarget) {
                // Kinds that failed alone are listed in the snapshot; the rest show.
                state = .available(snapshot)
                lastSuccessAt = AppClock.now
                lastError = snapshot.readIssues.isEmpty ? nil : HealthReadFailure(issues: snapshot.readIssues).description
            } else {
                state = .nothingShared
                lastSuccessAt = AppClock.now
                lastError = nil
            }
        } catch {
            lastError = (error as? HealthReadFailure)?.description ?? HealthReadLog.describe(error)
            logger.error("Health read failed: \(self.lastError ?? "", privacy: .public)")
            state = .failed(lastKnown: lastKnown)
        }
    }
}

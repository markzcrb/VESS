import Foundation
import Observation
import OSLog
import UserNotifications

/// Answers UMEVA's notifications. On a supplement reminder, Taken logs that
/// dose for today without opening the app (as the Supplements checklist
/// does), and tapping the reminder opens You › Supplements.
@Observable
final class NotificationResponder: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationResponder()

    /// A supplement reminder was tapped: RootTabView selects You, and You
    /// pushes Supplements and clears it (`openedSupplements()`). A flag, not
    /// an event, so a tap that launched the app waits until both exist.
    private(set) var opensSupplements = false

    func openedSupplements() {
        opensSupplements = false
    }

    /// The app's store once it's open. A Taken in the background, before the
    /// app has opened it, opens the on-disk store here and the app reuses it.
    @ObservationIgnored private(set) var store: LocalStore?
    @ObservationIgnored private let logger = Logger(subsystem: AppLog.subsystem, category: "Reminders")

    /// At launch, so taps that launched the app are answered too.
    func install() {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.setNotificationCategories(ReminderContent.categories)
    }

    func attach(_ store: LocalStore) {
        self.store = store
    }

    /// On the main thread, finishing before it returns: the async variant
    /// called UIKit's completion off the main thread, which UIKit asserts on.
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let content = response.notification.request.content
        let supplementID = (content.userInfo[ReminderContent.supplementIDKey] as? String).flatMap(UUID.init(uuidString:))
        handle(category: content.categoryIdentifier, action: response.actionIdentifier, supplementID: supplementID)
        completionHandler()
    }

    func handle(category: String, action: String, supplementID: UUID?) {
        guard category == ReminderContent.Kind.supplement.category else { return }
        switch action {
        case ReminderContent.takenAction:
            if let supplementID { logTaken(supplementID) }
        case UNNotificationDefaultActionIdentifier:
            opensSupplements = true
        default:
            break
        }
    }

    /// Logs the supplement's dose now, once a day: a second Taken on a day
    /// it's already logged adds nothing.
    private func logTaken(_ id: UUID, now: Date = AppClock.now, calendar: Calendar = .current) {
        do {
            let store = try store ?? openStore()
            guard let profile = store.profile, let supplement = store.supplements.first(where: { $0.id == id }) else { return }
            guard !store.supplementLogs(on: now, calendar: calendar).contains(where: { $0.supplementID == id }) else { return }
            try store.add(SupplementLog(id: UUID(), userID: profile.id, supplementID: id, takenAt: now,
                                        dosage: supplement.dosage, unit: supplement.unit))
        } catch {
            logger.error("Logging a supplement from its reminder failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func openStore() throws -> LocalStore {
        let opened = LocalStore(container: try LocalStore.liveContainer())
        store = opened
        return opened
    }
}

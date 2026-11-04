#if DEBUG
import Foundation
import UIKit
import UserNotifications

/// DEBUG `-notificationDemo <kind>`: asks for permission, then one reminder
/// of that kind arrives 2 s after the app goes to the background, built as
/// the app builds it from the demo data. For the notification captures (NotificationCapturesUITests).
/// Kinds: supplement, supplementNoDose, meal, water, habit, checkIn, plus.
enum NotificationDemo {
    static var kind: String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-notificationDemo"), index + 1 < arguments.count else { return nil }
        return arguments[index + 1]
    }

    static func run(store: LocalStore) async {
        guard let kind else { return }
        let center = UNUserNotificationCenter.current()
        guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
        let omega = store.supplements.first { $0.name == "Omega-3" } ?? store.supplements.first
        let content: UNMutableNotificationContent
        switch kind {
        case "supplement":
            guard let omega else { return }
            content = ReminderContent.content(
                .supplement,
                body: ReminderContent.supplementBody(name: omega.name, dosage: omega.dosage, unit: omega.unit, timeOfDay: omega.timeOfDay),
                userInfo: [ReminderContent.supplementIDKey: omega.id.uuidString]
            )
        case "supplementNoDose":
            content = ReminderContent.content(.supplement, body: ReminderContent.supplementBody(name: "Magnesium", dosage: 0, unit: .tablet, timeOfDay: nil))
        case "meal":
            content = ReminderContent.content(.meal, body: ReminderContent.mealBody(.lunch))
        case "water":
            content = ReminderContent.content(.habit, body: ReminderContent.habitBody(name: "Water", isWater: true))
        case "habit":
            content = ReminderContent.content(.habit, body: ReminderContent.habitBody(name: "Stretch", isWater: false))
        case "checkIn":
            content = ReminderContent.content(.checkIn, body: ReminderContent.checkInBody)
        case "plus":
            content = ReminderContent.content(.plus, body: ReminderContent.trialBody(daysLeft: 2))
        default:
            return
        }
        // In the foreground iOS wouldn't show it: wait for the Home Screen.
        for await _ in NotificationCenter.default.notifications(named: UIApplication.didEnterBackgroundNotification) { break }
        try? await center.add(UNNotificationRequest(identifier: "demo.\(kind)", content: content,
                                                    trigger: UNTimeIntervalNotificationTrigger(timeInterval: 2, repeats: false)))
    }
}
#endif

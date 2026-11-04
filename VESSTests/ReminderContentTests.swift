import Foundation
import Testing
import UserNotifications
@testable import VESS

/// Every reminder's title is "UMEVA"; the body carries the specifics,
/// except the private ones. Taken logs a supplement once a day.
@MainActor
@Suite("Reminders: notification content")
struct ReminderContentTests {
    @Test("Supplement with a dose and a time of day")
    func supplementWithDose() {
        let body = ReminderContent.supplementBody(name: "Omega-3", dosage: 1, unit: .capsule, timeOfDay: .withMeal)
        #expect(body == "Omega-3 · 1 capsule with a meal.")
        #expect(ReminderContent.supplementBody(name: "Omega-3", dosage: 2, unit: .capsule, timeOfDay: .morning) == "Omega-3 · 2 capsules in the morning.")
    }

    @Test("Supplement with a dose and a custom time: no hint")
    func supplementCustomTime() {
        let body = ReminderContent.supplementBody(name: "Creatine", dosage: 5, unit: .gram, timeOfDay: .custom)
        #expect(body == "Creatine · \(SupplementUnit.gram.amountText(5)).")
        #expect(ReminderContent.supplementBody(name: "Creatine", dosage: 5, unit: .gram, timeOfDay: nil) == body)
    }

    @Test("Supplement without a dose")
    func supplementWithoutDose() {
        #expect(ReminderContent.supplementBody(name: "Omega-3", dosage: 0, unit: .capsule, timeOfDay: .evening) == "Time for your Omega-3.")
    }

    @Test("Meal reminder names the meal")
    func meal() {
        #expect(ReminderContent.mealBody(.lunch) == "Nothing logged for lunch yet. Add it when you're ready.")
    }

    @Test("Water stays neutral and never names the habit; other habits say which")
    func habits() {
        let water = ReminderContent.habitBody(name: "Drink 2 L", isWater: true)
        #expect(water == "A glass of water now keeps today on track.")
        #expect(!water.contains("Drink 2 L"))
        #expect(ReminderContent.habitBody(name: "Stretch", isWater: false) == "Time for Stretch. A reminder you set, no pressure.")
    }

    @Test("Sober check-ins and the trial say nothing personal")
    func sensitive() {
        #expect(ReminderContent.checkInBody == "How did today go?")
        for word in ["sober", "alcohol", "drink", "smok", "streak", "cycle", "period"] {
            #expect(!ReminderContent.checkInBody.lowercased().contains(word))
        }
        #expect(ReminderContent.trialBody(daysLeft: 2) == "Your UMEVA+ trial ends in 2 days. Manage it in Settings.")
        #expect(ReminderContent.trialBody(daysLeft: 1) == "Your UMEVA+ trial ends in 1 day. Manage it in Settings.")
        // Two banner lines on iPhone SE at xxxLarge, before it's expanded
        // (56 characters measured there, notification-plus-se-xxxl.png).
        for days in [1, 2] {
            #expect(ReminderContent.trialBody(daysLeft: days).count <= 56)
        }
    }

    @Test("Every type: title UMEVA, its own thread and category, the hidden-preview text")
    func content() {
        let kinds = ReminderContent.Kind.allCases
        for kind in kinds {
            let content = ReminderContent.content(kind, body: "x")
            #expect(content.title == "UMEVA")
            #expect(content.threadIdentifier == kind.thread)
            #expect(content.categoryIdentifier == kind.category)
        }
        #expect(Set(kinds.map(\.thread)).count == kinds.count)
        let categories = ReminderContent.categories
        #expect(categories.count == kinds.count)
        #expect(categories.allSatisfy { $0.hiddenPreviewsBodyPlaceholder == "A reminder from UMEVA" })
        let supplement = categories.first { $0.identifier == ReminderContent.Kind.supplement.category }
        #expect(supplement?.actions.map(\.identifier) == [ReminderContent.takenAction])
        #expect(supplement?.actions.first?.title == "Taken")
        #expect(supplement?.actions.first?.options.contains(.foreground) == false)
    }

    @Test("Taken logs the dose for today, once; a tap asks to open Supplements")
    func taken() throws {
        let store = try LocalStore.inMemory()
        try store.seed(MockData(now: AppClock.now, calendar: .current))
        let supplement = try #require(store.supplements.first { supplement in
            !store.supplementLogs(on: AppClock.now, calendar: .current).contains { $0.supplementID == supplement.id }
        })
        let responder = NotificationResponder()
        responder.attach(store)
        let category = ReminderContent.Kind.supplement.category

        responder.handle(category: category, action: ReminderContent.takenAction, supplementID: supplement.id)
        responder.handle(category: category, action: ReminderContent.takenAction, supplementID: supplement.id)
        let logs = store.supplementLogs(on: AppClock.now, calendar: .current).filter { $0.supplementID == supplement.id }
        #expect(logs.count == 1)
        #expect(logs.first?.dosage == supplement.dosage)
        #expect(logs.first?.unit == supplement.unit)

        #expect(!responder.opensSupplements)
        responder.handle(category: category, action: UNNotificationDefaultActionIdentifier, supplementID: supplement.id)
        #expect(responder.opensSupplements)
        responder.openedSupplements()
        #expect(!responder.opensSupplements)
    }
}

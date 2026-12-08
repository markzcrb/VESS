import Foundation
import Observation
import OSLog
import UserNotifications

/// Local reminders: meal reminders (`MealReminders`) and the user's own
/// supplement reminders. Nothing leaves the device. Permission is asked the
/// first time the user turns a reminder on, or at the first strength rest
/// (after an explanation), never earlier.
@Observable
final class ReminderService {
    private(set) var authorization: UNAuthorizationStatus = .notDetermined

    /// "Meal reminders" on E06.
    var mealRemindersOn: Bool {
        didSet { defaults.set(mealRemindersOn, forKey: Self.mealsKey) }
    }

    private let center: UNUserNotificationCenter?
    private let defaults: UserDefaults
    private let logger = Logger(subsystem: AppLog.subsystem, category: "Reminders")

    private static let mealsKey = "reminders.meals"
    static let supplementPrefix = "supplement."
    /// Sober daily check-ins (neutral text).
    static let soberPrefix = "sober."

    /// - Parameter center: `nil` for previews and tests: nothing is scheduled.
    init(center: UNUserNotificationCenter? = .current(), defaults: UserDefaults = .standard) {
        self.center = center
        self.defaults = defaults
        self.mealRemindersOn = defaults.bool(forKey: Self.mealsKey)
    }

    var isDenied: Bool { authorization == .denied }

    func refreshAuthorization() async {
        guard let center else { return }
        authorization = await center.notificationSettings().authorizationStatus
    }

    /// Asks once, when the first reminder is turned on. `false` if the user
    /// declined now or earlier; the switch then stays off.
    func requestPermissionIfNeeded() async -> Bool {
        guard let center else { return false }
        await refreshAuthorization()
        switch authorization {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
            await refreshAuthorization()
            return granted
        default:
            return false
        }
    }

    /// Whether reminders are already allowed, so P02 can promise the day-5
    /// reminder. VESS doesn't ask for this at purchase.
    var canRemind: Bool {
        [.authorized, .provisional, .ephemeral].contains(authorization)
    }

    /// P02's promise: a reminder before the UMEVA+ trial ends, 1 day before
    /// Monthly's 3 days and 2 before Annual's week (`trialDays`, from the
    /// offer bought), at 10:00 (`PlusPricing.trialReminder`). Only when
    /// reminders are already allowed (the paywall promises it only then);
    /// never asks.
    /// Returns when the reminder is scheduled, or `nil` when it isn't (no
    /// permission, already past, or the system refused it).
    @discardableResult
    func scheduleTrialReminder(trialStartedAt start: Date, trialDays: Int, trialEndsAt: Date? = nil, quiet: QuietHours = .standard,
                               calendar: Calendar = .current) async -> Date? {
        guard let center else { return nil }
        await refreshAuthorization()
        guard canRemind,
              let reminder = PlusPricing.trialReminder(trialStartedAt: start, trialDays: trialDays, trialEndsAt: trialEndsAt,
                                                       quiet: quiet, calendar: calendar)
        else { return nil }
        let date = reminder.date
        guard date > AppClock.now else { return nil }
        let content = ReminderContent.content(.plus, body: ReminderContent.trialBody(daysLeft: reminder.daysLeft))
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        do {
            try await center.add(UNNotificationRequest(identifier: Self.trialReminderID, content: content,
                                                       trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
            return date
        } catch {
            logger.error("Scheduling the trial reminder failed: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    /// The trial converted or was cancelled: the reminder isn't needed.
    func cancelTrialReminder() {
        center?.removePendingNotificationRequests(withIdentifiers: [Self.trialReminderID])
    }

    static let trialReminderID = "plus.trialEnding"

    // MARK: Rest timer (W02)

    static let restOverID = "strength.restOver"
    @ObservationIgnored private var restOverTask: Task<Void, Never>?

    /// Whether the first rest timer should explain the notification before
    /// the system asks: only while iOS hasn't asked yet.
    func shouldExplainRestNotification() async -> Bool {
        guard center != nil else { return false }
        await refreshAuthorization()
        return authorization == .notDetermined
    }

    /// "Rest is over" at the rest's end, or none (`nil`, or no permission).
    /// iOS shows it only while UMEVA is in the background: in the
    /// foreground the haptic plays instead. The timer never depends on it.
    ///
    /// Each call replaces the one before, even mid-way: a Skip right after
    /// a check never leaves the check's notification scheduled.
    func syncRestOver(endsAt: Date?) {
        restOverTask?.cancel()
        guard let center else { return }
        center.removePendingNotificationRequests(withIdentifiers: [Self.restOverID])
        guard let endsAt else {
            center.removeDeliveredNotifications(withIdentifiers: [Self.restOverID])
            return
        }
        restOverTask = Task { await scheduleRestOver(at: endsAt, center: center) }
    }

    private func scheduleRestOver(at endsAt: Date, center: UNUserNotificationCenter) async {
        await refreshAuthorization()
        let interval = endsAt.timeIntervalSince(AppClock.now)
        guard !Task.isCancelled, canRemind, interval > 0 else { return }
        let content = UNMutableNotificationContent()
        content.body = String(localized: "Rest is over")
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        do {
            try await center.add(UNNotificationRequest(identifier: Self.restOverID, content: content, trigger: trigger))
        } catch {
            logger.error("Scheduling the rest notification failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Delete all data: nothing UMEVA scheduled stays, nor what it showed.
    func removeAll() {
        restOverTask?.cancel()
        center?.removeAllPendingNotificationRequests()
        center?.removeAllDeliveredNotifications()
    }

    /// Replaces VESS's pending reminders with the current plan.
    func sync(store: LocalStore, now: Date = AppClock.now, calendar: Calendar = .current) async {
        guard let center else { return }
        #if DEBUG
        SwipeTrace.event("reminders.sync.start")
        defer { SwipeTrace.event("reminders.sync.end") }
        #endif
        await refreshAuthorization()
        let pending = await center.pendingNotificationRequests().map(\.identifier)
        center.removePendingNotificationRequests(withIdentifiers: pending.filter {
            $0.hasPrefix(MealReminders.idPrefix) || $0.hasPrefix(Self.supplementPrefix) || $0.hasPrefix(HabitRules.idPrefix)
                || $0.hasPrefix(Self.soberPrefix)
        })
        guard [.authorized, .provisional, .ephemeral].contains(authorization) else { return }
        #if DEBUG
        let planSpan = SwipeTrace.begin("reminders.plan")
        #endif

        var requests: [UNNotificationRequest] = []
        let quiet = store.profile?.quietHours ?? .standard
        if mealRemindersOn {
            let today = calendar.startOfDay(for: now)
            let historyStart = calendar.date(byAdding: .day, value: -MealRegularity.historyDays, to: today) ?? today
            let planEnd = calendar.date(byAdding: .day, value: MealReminders.daysAhead + 1, to: today) ?? today
            let plan = MealReminders.plan(
                history: store.foodEntries(from: historyStart, to: today),
                logged: store.foodEntries(from: today, to: planEnd),
                now: now,
                calendar: calendar,
                quiet: quiet
            )
            requests += plan.map { reminder in
                let content = ReminderContent.content(.meal, body: ReminderContent.mealBody(reminder.meal))
                let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: reminder.date)
                return UNNotificationRequest(identifier: reminder.id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false))
            }
        }
        for supplement in store.supplements where supplement.reminderEnabled {
            guard let time = supplement.reminderTime else { continue }
            // A daily time in quiet hours isn't scheduled.
            let at = calendar.date(bySettingHour: time.hour ?? 0, minute: time.minute ?? 0, second: 0, of: now) ?? now
            guard !quiet.contains(at, calendar: calendar) else { continue }
            let content = ReminderContent.content(
                .supplement,
                body: ReminderContent.supplementBody(name: supplement.name, dosage: supplement.dosage, unit: supplement.unit, timeOfDay: supplement.timeOfDay),
                userInfo: [ReminderContent.supplementIDKey: supplement.id.uuidString]
            )
            let parts = DateComponents(hour: time.hour, minute: time.minute)
            requests.append(UNNotificationRequest(
                identifier: "\(Self.supplementPrefix)\(supplement.id.uuidString)",
                content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: true)
            ))
        }
        // Habits: on their days, only while not done, never in quiet hours.
        // Steps come from Apple Health, which isn't read here, so a steps
        // habit's reminder doesn't know today's count.
        let habits = store.habits
        if habits.contains(where: { $0.reminder != nil }) {
            let log = HabitLogLoader.log(
                store: store, health: nil,
                from: HabitRules.week(containing: now, calendar: calendar).first ?? now, through: now, calendar: calendar
            )
            let byID = Dictionary(habits.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            requests += HabitRules.reminders(habits, log: log, now: now, calendar: calendar, quiet: quiet).map { reminder in
                let habit = byID[reminder.habitID]
                let content = ReminderContent.content(.habit, body: ReminderContent.habitBody(name: habit?.name ?? "", isWater: habit?.auto == .waterTarget))
                let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: reminder.date)
                return UNNotificationRequest(identifier: reminder.id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false))
            }
        }
        // Sober check-ins: neutral words that never name the habit, so
        // nothing private shows on the lock screen.
        for tracker in store.soberTrackers where !tracker.isPaused {
            guard let time = tracker.checkInTime else { continue }
            let content = ReminderContent.content(.checkIn, body: ReminderContent.checkInBody)
            requests.append(UNNotificationRequest(
                identifier: "\(Self.soberPrefix)\(tracker.id.uuidString)",
                content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: time.hour, minute: time.minute), repeats: true)
            ))
        }
        #if DEBUG
        SwipeTrace.end(planSpan)
        #endif
        for request in requests {
            #if DEBUG
            SwipeTrace.event("reminders.add")
            #endif
            do {
                try await center.add(request)
            } catch {
                logger.error("Scheduling a reminder failed: \(error.localizedDescription, privacy: .public)")
            }
        }
    }
}

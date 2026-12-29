#if DEBUG
import Foundation

/// `-captureCoach [chat|typing|error]`: Coach opens over Today with a fixed
/// conversation, for captures. Only with `-uiTesting`, whose store is in
/// memory, so a real conversation is never written over. Nothing is sent:
/// the messages go straight into the store, and the typing and error
/// states are set directly. `-captureCoachScroll N` scrolls message N
/// (0-based) to the top instead of showing the end; `-captureCoachDraft`
/// fills the composer.
enum CoachCaptureFixture {
    enum State: String {
        case chat, typing, error
    }

    static var state: State? {
        let arguments = ProcessInfo.processInfo.arguments
        guard arguments.contains("-uiTesting"), let index = arguments.firstIndex(of: "-captureCoach") else { return nil }
        let name = arguments.indices.contains(index + 1) ? arguments[index + 1] : ""
        return State(rawValue: name) ?? .chat
    }

    /// `-captureCoachDraft <text>`: the composer opens with this draft, so
    /// the solid send button can be captured. Only with `-uiTesting`.
    static var draft: String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard arguments.contains("-uiTesting"), let index = arguments.firstIndex(of: "-captureCoachDraft"),
              arguments.indices.contains(index + 1) else { return nil }
        return arguments[index + 1]
    }

    static var scrollIndex: Int? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-captureCoachScroll"), arguments.indices.contains(index + 1) else { return nil }
        return Int(arguments[index + 1])
    }

    /// From 09:30 today, so the times sit before the 9:41 status bar. A
    /// question, a today card, then two questions 11 minutes apart (two
    /// groups), two answers in a row with a chart, two questions in a row,
    /// and a long answer with a list; the typing and error states end on
    /// one more question. Pescatarian and nut-free.
    static func messages(for state: State, now: Date, calendar: Calendar = .current) -> [CoachMessage] {
        let base = calendar.date(bySettingHour: 9, minute: 30, second: 0, of: now) ?? now
        var order = 0.0
        func message(_ role: CoachMessage.Role, _ text: String, minute: Double) -> CoachMessage {
            // A second apart within a minute, so the order holds.
            order += 1
            return CoachMessage(id: UUID(), role: role, text: text, createdAt: base.addingTimeInterval(minute * 60 + order))
        }
        var messages = [
            message(.user, "How did I sleep?", minute: 0),
            message(.assistant, "Last night was close to your usual.\n\n[[chart:sleep:today]]", minute: 0),
            message(.user, "I had skyr with berries for breakfast.", minute: 0),
            message(.user, "What could I add at lunch?", minute: 11),
            message(.assistant, "Skyr was a good start: about 20 g of protein so far.", minute: 11),
            message(.assistant, "A bowl with salmon or tofu, rice and greens would bring lunch close to your usual share. This week you've been a little under your target on most days.\n\n[[chart:protein:7d]]", minute: 11),
            message(.user, "Ideas for dinner?", minute: 11),
            message(.user, "No nuts, please.", minute: 11),
            message(.assistant, """
            Here are a few nut-free dinners that fit what's left of today. The amounts are **estimates**.

            - Miso cod with rice and bok choy
            - Lentil and spinach dal with yoghurt
            - Prawn and vegetable stir-fry with noodles
            - Baked salmon, potatoes and green beans

            Any of them would bring protein to about your target. If traces matter to you, *check the labels* on sauces and noodles.
            """, minute: 11),
        ]
        if state != .chat {
            messages.append(message(.user, "How's my water today?", minute: 11))
        }
        return messages
    }
}
#endif

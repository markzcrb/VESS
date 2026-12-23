#if DEBUG
import Foundation

/// `-captureCoach [chat|typing|error]`: Coach opens over Today with a fixed
/// conversation, for captures. Nothing is sent: the messages go straight
/// into the (in-memory, with `-uiTesting`) store, and the typing and error
/// states are set directly. `-captureCoachScroll N` scrolls message N
/// (0-based) to the top instead of showing the end.
enum CoachCaptureFixture {
    enum State: String {
        case chat, typing, error
    }

    static var state: State? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-captureCoach") else { return nil }
        let name = arguments.indices.contains(index + 1) ? arguments[index + 1] : ""
        return State(rawValue: name) ?? .chat
    }

    static var scrollIndex: Int? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-captureCoachScroll"), arguments.indices.contains(index + 1) else { return nil }
        return Int(arguments[index + 1])
    }

    /// Two questions in a row, two answers in a row, a chart, a today card,
    /// a long answer with a list; the typing and error states end on one
    /// more question. Pescatarian and nut-free.
    static func messages(for state: State, now: Date) -> [CoachMessage] {
        func message(_ role: CoachMessage.Role, _ text: String, minutesAgo: Double) -> CoachMessage {
            CoachMessage(id: UUID(), role: role, text: text, createdAt: now.addingTimeInterval(-minutesAgo * 60))
        }
        var messages = [
            message(.user, "I had skyr with berries for breakfast.", minutesAgo: 540),
            message(.user, "What could I add at lunch?", minutesAgo: 539),
            message(.assistant, "Skyr was a good start: about 20 g of protein so far.", minutesAgo: 538),
            message(.assistant, "A bowl with salmon or tofu, rice and greens would bring lunch close to your usual share. This week you've been a little under your target on most days.\n\n[[chart:protein:7d]]", minutesAgo: 538),
            message(.user, "How did I sleep?", minutesAgo: 240),
            message(.assistant, "Last night was close to your usual.\n\n[[chart:sleep:today]]", minutesAgo: 240),
            message(.user, "Ideas for dinner? No nuts, please.", minutesAgo: 25),
            message(.assistant, """
            Here are a few nut-free dinners that fit what's left of today. The amounts are **estimates**.

            - Miso cod with rice and bok choy
            - Lentil and spinach dal with yoghurt
            - Prawn and vegetable stir-fry with noodles
            - Baked salmon, potatoes and green beans

            Any of them would bring protein to about your target. If traces matter to you, *check the labels* on sauces and noodles.
            """, minutesAgo: 24),
        ]
        if state != .chat {
            messages.append(message(.user, "How's my water today?", minutesAgo: 1))
        }
        return messages
    }
}
#endif

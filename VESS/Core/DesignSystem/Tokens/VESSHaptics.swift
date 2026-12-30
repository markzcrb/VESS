import SwiftUI

/// The seven haptics VESS uses, and nothing else (Redesign/docs/MOTION.md):
/// - `add`: a soft impact when the + opens the Add sheet;
/// - `threshold`: a light impact when a full swipe reaches its commit point,
///   and on each of a rest's last 3 seconds (W02);
/// - `selection`: chips, tabs, segments, cards and calendar days;
/// - `success`: something saved or added;
/// - `warning`: something deleted;
/// - `error`: an error alert appears;
/// - `record`: a heavy impact when a strength set is a new best.
enum VESSHaptic {
    case add, threshold, selection, success, warning, error, record

    var feedback: SensoryFeedback {
        switch self {
        case .add: .impact(flexibility: .soft)
        case .threshold: .impact(weight: .light)
        case .selection: .selection
        case .success: .success
        case .warning: .warning
        case .error: .error
        case .record: .impact(weight: .heavy)
        }
    }
}

/// `threshold`, played straight from a gesture rather than a view's state:
/// prepared when the drag starts, so the impact lands on the frame the
/// swipe arms (`VESSSwipeActions`).
@MainActor
final class VESSThresholdHaptic {
    private let generator = UIImpactFeedbackGenerator(style: .light)

    // The simulator has no Taptic Engine, and there the generator can
    // stall the main thread for seconds: the swipe clips would measure that.
    #if targetEnvironment(simulator)
    func prepare() {}
    func play() {}
    #else
    func prepare() { generator.prepare() }
    func play() { generator.impactOccurred() }
    #endif
}

/// Plays haptics for actions whose view may go away at once (a sheet that
/// closes on Save or Delete). The app root plays them, so they're never lost.
@Observable
final class VESSHaptics {
    /// Nobody plays this one: the environment's default, for previews.
    static let unplayed = VESSHaptics()

    private(set) var addCount = 0
    private(set) var successCount = 0
    private(set) var warningCount = 0

    func play(_ haptic: VESSHaptic) {
        switch haptic {
        case .add: addCount += 1
        case .success: successCount += 1
        case .warning: warningCount += 1
        // Selection and the swipe threshold follow a view's own state, and
        // errors follow the alert being shown: use `vessHaptic(_:trigger:)`.
        case .threshold, .selection, .error, .record: break
        }
    }
}

extension EnvironmentValues {
    /// Previews get an instance nobody plays; the app root injects the real one.
    @Entry var vessHaptics: VESSHaptics = .unplayed
}

extension View {
    /// A haptic when `trigger` changes.
    func vessHaptic<T: Equatable>(_ haptic: VESSHaptic, trigger: T) -> some View {
        sensoryFeedback(haptic.feedback, trigger: trigger)
    }

    /// A haptic when `trigger` changes and `condition(old, new)` holds.
    func vessHaptic<T: Equatable>(_ haptic: VESSHaptic, trigger: T, condition: @escaping (T, T) -> Bool) -> some View {
        sensoryFeedback(haptic.feedback, trigger: trigger, condition: condition)
    }

    /// At the app root: plays what `VESSHaptics` is asked to play.
    func vessHapticsHost(_ haptics: VESSHaptics) -> some View {
        environment(\.vessHaptics, haptics)
            // A leaf of its own: a haptic re-renders only it, not the
            // view hosting it (the app root, after every swipe-delete).
            .background { VESSHapticsPlayer(haptics: haptics) }
    }
}

private struct VESSHapticsPlayer: View {
    let haptics: VESSHaptics

    var body: some View {
        Color.clear
            .vessHaptic(.add, trigger: haptics.addCount)
            .vessHaptic(.success, trigger: haptics.successCount)
            .vessHaptic(.warning, trigger: haptics.warningCount)
            .accessibilityHidden(true)
    }
}

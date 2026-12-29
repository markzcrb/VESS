import SwiftUI

/// The redesign's switch: on is a light track with a dark knob (dark track,
/// light knob in Light), off is a quiet track with a grey knob. The system
/// switch keeps a white knob, which disappears on the light "on" track.
///
/// While pressed, the knob stretches toward where it will go; on release it
/// slides there and settles with a slight overshoot. Reduce Motion: no
/// stretch and no slide, the row dims while pressed.
struct VESSToggleStyle: ToggleStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        Button {
            withAnimation(reduceMotion ? nil : VESSMotion.toggleSettle) { configuration.isOn.toggle() }
        } label: {
            HStack(spacing: 0) {
                configuration.label
                Spacer(minLength: VESSSpacing.md)
                Capsule()
                    .fill(configuration.isOn ? VESSColor.accentFill : VESSColor.borderStrong)
                    .frame(width: 52, height: 32)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        VESSToggleKnob(isOn: configuration.isOn)
                    }
                    .opacity(isEnabled ? 1 : 0.4)
            }
            // At least 44 pt to tap, even without a visible label.
            .frame(minHeight: VESSHitTarget.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(VESSTogglePressStyle())
        .vessHaptic(.selection, trigger: configuration.isOn)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
        }
    }
}

extension ToggleStyle where Self == VESSToggleStyle {
    static var vess: VESSToggleStyle { VESSToggleStyle() }
}

private extension EnvironmentValues {
    /// The switch's button is held down.
    @Entry var vessTogglePressed = false
}

/// Hands the switch's pressed state to its knob. Reduce Motion: the row
/// dims instead, as a plain button would.
private struct VESSTogglePressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .environment(\.vessTogglePressed, configuration.isPressed)
            .opacity(reduceMotion && configuration.isPressed ? VESSMotion.pressedOpacity : 1)
    }
}

/// The knob: a circle that stretches into a capsule while pressed. It sits
/// against the edge it rests on, so it grows toward the other edge.
private struct VESSToggleKnob: View {
    let isOn: Bool

    @Environment(\.vessTogglePressed) private var isPressed
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let diameter: CGFloat = 26
        Capsule()
            .fill(isOn ? VESSColor.background : VESSColor.tertiaryText)
            .frame(width: isPressed && !reduceMotion ? diameter * VESSMotion.toggleKnobStretch : diameter, height: diameter)
            .padding(3)
            .animation(reduceMotion ? nil : VESSMotion.press, value: isPressed)
    }
}

#if DEBUG
private struct VESSToggleSample: View {
    @State private var reminders = true
    @State private var sounds = false

    var body: some View {
        VStack(spacing: VESSSpacing.sm) {
            Toggle("Reminders", isOn: $reminders)
            Toggle("Sounds", isOn: $sounds)
            Toggle("Disabled", isOn: .constant(true)).disabled(true)
        }
        .toggleStyle(.vess)
        .vessTextStyle(.bodyM)
        .foregroundStyle(VESSColor.text)
        .padding(VESSSpacing.screenInset)
        .background(VESSColor.background)
    }
}

#Preview("Switch · Dark") {
    VESSToggleSample().preferredColorScheme(.dark)
}

#Preview("Switch · Light") {
    VESSToggleSample().preferredColorScheme(.light)
}
#endif

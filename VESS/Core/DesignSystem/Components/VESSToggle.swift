import SwiftUI

/// The system switch, so iOS 26 draws it in Liquid Glass and iOS 18 in its
/// own style, with the system's motion, Reduce Motion handling and
/// accessibility. On is the link accent (a selected state): the system knob
/// is always white, and on `accentFill` (near white in Dark) it vanished.
/// At least 44 pt tall to tap, even without a visible label.
struct VESSToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Toggle(configuration)
            .toggleStyle(.switch)
            .tint(VESSColor.accent)
            .frame(minHeight: VESSHitTarget.minimum)
            .vessHaptic(.selection, trigger: configuration.isOn)
    }
}

extension ToggleStyle where Self == VESSToggleStyle {
    static var vess: VESSToggleStyle { VESSToggleStyle() }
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

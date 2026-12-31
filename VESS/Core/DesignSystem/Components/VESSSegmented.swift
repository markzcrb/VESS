import SwiftUI

/// The system segmented control (a segmented `Picker`), so iOS 26 draws
/// it in Liquid Glass and iOS 18 in its own style. Used for Day / Week /
/// Month, Week / Recipes / Grocery, units and other short exclusive choices.
///
/// `animation` only animates what the new selection changes on the page
/// (default `VESSMotion.selection`); the thumb always moves natively.
/// `.large` control size: 48 pt tall on iOS 26 (31 pt at the regular size).
/// The system control's labels stop growing at accessibility sizes (seen
/// at AX5); the system control brings the Large Content Viewer. The selection
/// haptic is ours: the system segmented control plays none.
/// `identifier` gives each segment its own accessibility identifier (UI
/// tests); it reaches the segments' buttons.
struct VESSSegmented<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [(value: Value, title: LocalizedStringResource)]
    var animation: Animation = VESSMotion.selection
    var identifier: ((Value) -> String)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Picker(selection: animatedSelection) {
            ForEach(options, id: \.value) { option in
                Text(option.title)
                    .modifier(OptionalIdentifier(identifier: identifier?(option.value)))
                    .tag(option.value)
            }
        } label: {
            EmptyView()
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .controlSize(.large)
        .vessHaptic(.selection, trigger: selection)
    }

    /// Sets the selection inside the caller's animation (none with Reduce Motion).
    private var animatedSelection: Binding<Value> {
        Binding(
            get: { selection },
            set: { value in withAnimation(reduceMotion ? nil : animation) { selection = value } }
        )
    }
}

#if DEBUG
private struct VESSSegmentedSample: View {
    @State private var current = 0

    var body: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.md) {
            VESSSegmented(selection: $current, options: [(0, "Day"), (1, "Week"), (2, "Month")])
        }
        .padding(VESSSpacing.screenInset)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(VESSColor.background)
    }
}

#Preview("Segmented · Dark") {
    VESSSegmentedSample().preferredColorScheme(.dark)
}

#Preview("Segmented · Light") {
    VESSSegmentedSample().preferredColorScheme(.light)
}

#Preview("Segmented · AX5") {
    VESSSegmentedSample()
        .dynamicTypeSize(.accessibility5)
        .preferredColorScheme(.dark)
}
#endif

/// Sets an identifier only when there is one, so a caller's identifier on
/// the whole control isn't hidden by an empty one on each segment.
private struct OptionalIdentifier: ViewModifier {
    let identifier: String?

    func body(content: Content) -> some View {
        if let identifier {
            content.accessibilityIdentifier(identifier)
        } else {
            content
        }
    }
}

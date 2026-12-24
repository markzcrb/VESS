import SwiftUI

/// A capsule segmented control whose selected pill slides between options.
/// Used for Day / Week / Month and Week / Recipes / Grocery.
///
/// `animation` moves the pill; today's screens use `VESSMotion.selection`.
/// Overhaul proposal (opt-in, no screen uses it yet): `VESSMotion.fade`.
/// The pill still slides, on the fade's easeInOut curve; it does not cross-fade.
/// `identifier` gives each segment its own accessibility identifier (UI tests).
struct VESSSegmented<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [(value: Value, title: LocalizedStringResource)]
    var animation: Animation = VESSMotion.selection
    var identifier: ((Value) -> String)?

    @Namespace private var namespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.value) { option in
                let isSelected = selection == option.value
                Button {
                    withAnimation(reduceMotion ? nil : animation) { selection = option.value }
                } label: {
                    // Like the system segmented control, the labels stop
                    // growing at accessibility sizes; a long press shows
                    // the Large Content Viewer instead of a broken word.
                    Text(option.title)
                        .vessTextStyle(.bodyS)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .padding(.horizontal, VESSSpacing.xs)
                        .foregroundStyle(isSelected ? VESSColor.text : VESSColor.secondaryText)
                        .frame(maxWidth: .infinity, minHeight: VESSHitTarget.minimum)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(VESSColor.borderStrong)
                                    .matchedGeometryEffect(id: "selection", in: namespace)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityShowsLargeContentViewer { Text(option.title) }
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .modifier(OptionalIdentifier(identifier: identifier?(option.value)))
            }
        }
        .padding(3)
        .background(Capsule().fill(VESSColor.fill))
        .vessHaptic(.selection, trigger: selection)
    }
}

#if DEBUG
private struct VESSSegmentedSample: View {
    @State private var current = 0
    @State private var proposed = 0

    var body: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.md) {
            Text(verbatim: "Current · selection")
                .vessTextStyle(.labelCaps)
                .foregroundStyle(VESSColor.secondaryText)
            VESSSegmented(selection: $current, options: [(0, "Day"), (1, "Week"), (2, "Month")])
            Text(verbatim: "Proposed · fade")
                .vessTextStyle(.labelCaps)
                .foregroundStyle(VESSColor.secondaryText)
            VESSSegmented(selection: $proposed, options: [(0, "Day"), (1, "Week"), (2, "Month")],
                          animation: VESSMotion.fade)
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

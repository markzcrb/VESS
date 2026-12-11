import SwiftUI

/// A bar docked above the bottom edge, such as W01's workout clock and rest
/// timer. Liquid Glass on iOS 26, the thin material before it. The only glass
/// surface besides the tab bar: use it for one live control per screen.
///
///     .safeAreaInset(edge: .bottom, spacing: 0) {
///         VESSDockedBar { … }
///     }
///
/// `fillsWidth: false` hugs the content, centred; animate a change of it
/// and the bar's width follows. Below the accessibility sizes the height is
/// pinned to `VESSDock.minHeight`, so swapping the content never moves it.
struct VESSDockedBar<Content: View>: View {
    var fillsWidth = true
    @ViewBuilder let content: Content

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let pinsHeight = !dynamicTypeSize.isAccessibilitySize
        content
            .padding(.horizontal, VESSSpacing.md)
            .padding(.vertical, VESSSpacing.xs)
            .frame(maxWidth: fillsWidth ? .infinity : nil,
                   minHeight: VESSDock.minHeight,
                   maxHeight: pinsHeight ? VESSDock.minHeight : nil)
            .modifier(DockedGlass())
            .frame(maxWidth: .infinity)
            .padding(.horizontal, VESSSpacing.screenInset)
            .padding(.bottom, VESSSpacing.xs)
    }
}

private struct DockedGlass: ViewModifier {
    private let shape = RoundedRectangle(cornerRadius: VESSRadius.sheet, style: .continuous)

    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content.glassEffect(.regular, in: shape)
        } else {
            content
                .background(.ultraThinMaterial, in: shape)
                .overlay(shape.strokeBorder(VESSColor.divider, lineWidth: 1))
        }
    }
}

/// A small card with a caps label over a value, such as W01's
/// VOLUME 480 kg. Tiles sit in a row of three, or stack at accessibility sizes.
struct VESSStatTile: View {
    let title: LocalizedStringResource
    let value: Text
    /// What VoiceOver reads instead of the value, such as "4 of 12 sets".
    var spokenValue: Text?
    /// A short line under the value, such as "Bodyweight" under a "—" volume.
    var caption: Text?

    var body: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
            // Tightens, then shrinks a little, so "EXERCISES" fits a third of an SE.
            Text(title)
                .vessTextStyle(.labelCapsS)
                .foregroundStyle(VESSColor.secondaryText)
                .lineLimit(1)
                .allowsTightening(true)
                .minimumScaleFactor(0.75)
            value
                .vessTextStyle(.statValue)
                .foregroundStyle(VESSColor.text)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if let caption {
                caption
                    .vessTextStyle(.caption)
                    .foregroundStyle(VESSColor.secondaryText)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(VESSSpacing.sm)
        .background(VESSColor.card, in: RoundedRectangle(cornerRadius: VESSRadius.large, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
        .accessibilityValue(spokenValue ?? caption ?? value)
    }
}

#if DEBUG
#Preview("Docked bar and stat tiles") {
    VStack(spacing: VESSSpacing.lg) {
        HStack(spacing: VESSSpacing.xs) {
            VESSStatTile(title: "Volume", value: Text(verbatim: "480 kg"))
            VESSStatTile(title: "Sets", value: Text(verbatim: "4 of 12"))
            VESSStatTile(title: "Exercises", value: Text(verbatim: "2"))
        }
        .padding(.horizontal, VESSSpacing.screenInset)
        Spacer()
    }
    .background(VESSColor.background)
    .safeAreaInset(edge: .bottom, spacing: 0) {
        VESSDockedBar {
            HStack {
                Text(verbatim: "32:15")
                    .vessTextStyle(.timerBar)
                    .foregroundStyle(VESSColor.text)
                Spacer()
                Button("Add exercise") {}
                    .buttonStyle(.vessSecondary)
                    .fixedSize()
            }
        }
    }
    .preferredColorScheme(.dark)
}
#endif

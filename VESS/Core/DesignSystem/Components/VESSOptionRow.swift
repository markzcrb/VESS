import SwiftUI

/// A selectable option for single-choice questions. Hairline style: a row
/// (place it in a `VESSRowGroup`) with a checkmark when selected. Card style
/// (`.vessRowStyle(.cards)`, R05): its own card with a leading radio, and
/// an outline when selected. The mark, the outline and the selected trait
/// carry the meaning, not colour.
struct VESSOptionRow: View {
    let title: LocalizedStringResource
    var detail: LocalizedStringResource?
    let isSelected: Bool
    let action: () -> Void

    @Environment(\.vessRowStyle) private var rowStyle
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var scaledRadio = VESSRowCard.radio
    private var radioSize: CGFloat { min(scaledRadio, VESSRowCard.radio * VESSRowCard.radioMaxScale) }
    /// Grows with the title, not with the capped radio.
    @ScaledMetric(relativeTo: .body) private var baselineLift = VESSRowCard.radioBaselineLift

    var body: some View {
        Button(action: action) {
            if rowStyle == .cards {
                card
            } else {
                hairline
            }
        }
        .buttonStyle(.vessPress)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .vessHaptic(.selection, trigger: isSelected)
    }

    private var hairline: some View {
        HStack(spacing: VESSSpacing.sm) {
            label
            if isSelected {
                Image(systemName: "checkmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(VESSColor.text)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, VESSSpacing.sm)
        .frame(minHeight: VESSSize.rowHeight)
        .contentShape(Rectangle())
    }

    /// The radio leads, on the title's first line at accessibility sizes.
    private var card: some View {
        let shape = RoundedRectangle(cornerRadius: VESSRadius.rowCard, style: .continuous)
        let onTitleLine = dynamicTypeSize.isAccessibilitySize || detail != nil
        return HStack(alignment: onTitleLine ? .firstTextBaseline : .center, spacing: VESSRowCard.iconGap) {
            radio
            label
        }
        .padding(.vertical, VESSSpacing.md)
        .vessRowCardInsets(hasSubtitle: detail != nil)
        .overlay {
            if isSelected {
                shape.strokeBorder(VESSColor.text, lineWidth: VESSRowCard.selectedOutline)
                    .accessibilityHidden(true)
            }
        }
        .animation(reduceMotion ? nil : VESSMotion.fade, value: isSelected)
    }

    private var label: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
            // Semibold on a card, like the other card rows' titles.
            Text(title)
                .vessTextStyle(rowStyle == .cards ? .bodyMStrong : .bodyM)
                .foregroundStyle(VESSColor.text)
            if let detail {
                Text(detail)
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var radio: some View {
        ZStack {
            Circle()
                .strokeBorder(isSelected ? VESSColor.text : VESSColor.borderStrong, lineWidth: VESSRowCard.radioStroke)
            if isSelected {
                Circle()
                    .fill(VESSColor.text)
                    .padding(VESSRowCard.radioDotInset)
            }
        }
        .frame(width: radioSize, height: radioSize)
        // Centred on the title's first line when aligned to its baseline.
        .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + baselineLift }
        .accessibilityHidden(true)
    }
}

/// A short single choice as one row of option cards (outsiders-4's sex
/// chips): equal widths when every title fits that way, else each card its
/// title's width plus an equal share of the rest, so no title wraps
/// ("Prefer not to say"). The selected card is outlined and its title
/// semibold. When the row doesn't fit on one line (larger text, and always
/// at accessibility sizes) the options stack as full-width option cards.
struct VESSOptionSegments<Value: Hashable>: View {
    /// What is being chosen ("Sex"): VoiceOver's context for the group.
    let label: LocalizedStringResource
    @Binding var selection: Value?
    let options: [(value: Value, title: LocalizedStringResource)]

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var height = VESSRowCard.height

    var body: some View {
        // One group with its label; each option stays its own button.
        choices
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(label))
    }

    @ViewBuilder private var choices: some View {
        if dynamicTypeSize.isAccessibilitySize {
            stacked
        } else {
            ViewThatFits(in: .horizontal) {
                OptionFillRow(spacing: VESSRowCard.gap) {
                    ForEach(options, id: \.value) { option in
                        segment(option.title, isSelected: selection == option.value) {
                            selection = option.value
                        }
                    }
                }
                stacked
            }
        }
    }

    private var stacked: some View {
        VESSRowGroup {
            ForEach(options, id: \.value) { option in
                VESSOptionRow(title: option.title, isSelected: selection == option.value) {
                    selection = option.value
                }
            }
        }
        .vessRowStyle(.cards)
    }

    private func segment(_ title: LocalizedStringResource, isSelected: Bool, action: @escaping () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: VESSRadius.rowCard, style: .continuous)
        return Button(action: action) {
            // Sized for the semibold title, so selecting never moves the cards.
            Text(title)
                .vessTextStyle(.bodyMStrong)
                .lineLimit(1)
                .hidden()
                .overlay {
                    Text(title)
                        .vessTextStyle(isSelected ? .bodyMStrong : .bodyM)
                        .foregroundStyle(VESSColor.text)
                        .lineLimit(1)
                }
                .padding(.horizontal, VESSSpacing.sm)
                .padding(.vertical, VESSSpacing.sm)
                .frame(maxWidth: .infinity, minHeight: height, maxHeight: .infinity)
                .vessRowCardBackground()
                .overlay {
                    if isSelected {
                        shape.strokeBorder(VESSColor.text, lineWidth: VESSRowCard.selectedOutline)
                    }
                }
                .contentShape(shape)
                .animation(reduceMotion ? nil : VESSMotion.fade, value: isSelected)
        }
        .buttonStyle(.vessPress)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .vessHaptic(.selection, trigger: isSelected)
    }
}

/// `VESSOptionSegments`' one row: its ideal width is the titles' widths
/// (so `ViewThatFits` falls back to the stack when they don't fit); given
/// more, the cards share it equally when the widest title allows, else each
/// gets its own width plus an equal share of the rest. All as tall as the
/// tallest.
private struct OptionFillRow: Layout {
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let ideals = subviews.map { $0.sizeThatFits(.unspecified) }
        let idealWidth = ideals.reduce(0) { $0 + $1.width } + spacing * CGFloat(max(subviews.count - 1, 0))
        let height = ideals.map(\.height).max() ?? 0
        return CGSize(width: max(proposal.width ?? idealWidth, idealWidth), height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard !subviews.isEmpty else { return }
        let ideals = subviews.map { $0.sizeThatFits(.unspecified).width }
        let count = CGFloat(subviews.count)
        let available = bounds.width - spacing * (count - 1)
        let equal = available / count
        let widths: [CGFloat]
        if (ideals.max() ?? 0) <= equal {
            widths = ideals.map { _ in equal }
        } else {
            let share = max(available - ideals.reduce(0, +), 0) / count
            widths = ideals.map { $0 + share }
        }
        var x = bounds.minX
        for (subview, width) in zip(subviews, widths) {
            subview.place(at: CGPoint(x: x, y: bounds.minY), proposal: ProposedViewSize(width: width, height: bounds.height))
            x += width + spacing
        }
    }
}

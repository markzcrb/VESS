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
    @ScaledMetric(relativeTo: .body) private var radioSize = VESSRowCard.radio

    var body: some View {
        Button(action: action) {
            if rowStyle == .cards {
                card
            } else {
                hairline
            }
        }
        .buttonStyle(.plain)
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
        .animation(VESSMotion.fade, value: isSelected)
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
        .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + radioSize * 0.25 }
        .accessibilityHidden(true)
    }
}

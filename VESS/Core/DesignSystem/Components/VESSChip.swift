import SwiftUI

/// A selectable capsule for filters, presets and suggestions. Selected is
/// the filled accent capsule; unselected is raised with a hairline. State is
/// carried by luminance and the selected trait, never by hue alone.
///
/// `isBordered: false` is an overhaul proposal (opt-in, no screen uses it
/// yet): the unselected chip without its hairline, set apart by tone only.
///
/// With a `hue` (the drink sizes, in the water colour) the chip is Liquid
/// Glass (a raised fill below iOS 26) and the selected one is tinted and
/// outlined in the hue, its text in primary ink; the change animates
/// (`VESSMotion.selection`, instant with Reduce Motion).
struct VESSChip: View {
    let title: LocalizedStringResource
    let isSelected: Bool
    var isBordered = true
    /// The metric hue of the selected state; `nil`: the accent capsule.
    var hue: Color?
    let action: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Grows with the text, so "g" stays a capsule at accessibility sizes.
    @ScaledMetric(relativeTo: .subheadline) private var minWidth = VESSSize.chipMinWidth

    var body: some View {
        Button(action: action) {
            Text(title)
                .vessTextStyle(.bodyS)
                .foregroundStyle(isSelected && hue == nil ? VESSColor.onAccent : VESSColor.text)
                .padding(.horizontal, VESSSpacing.sm + 2)
                .padding(.vertical, VESSSpacing.xs)
                .frame(minWidth: minWidth, minHeight: VESSHitTarget.minimum)
                .background {
                    if hue == nil {
                        Capsule()
                            .fill(isSelected ? VESSColor.accentFill : VESSColor.fill)
                            .overlay(Capsule().strokeBorder(isSelected || !isBordered ? Color.clear : VESSColor.divider))
                            .padding(.vertical, VESSSpacing.xxs)
                    }
                }
                .modifier(HueSurface(hue: hue, isSelected: isSelected,
                                     tint: hue?.opacity(VESSAddTypeTile.fillOpacity(for: colorScheme))))
                .contentShape(Capsule())
                // Hued chips only: without a hue the value never changes, so the
                // caller's own animation (such as a chip row's fade) passes through.
                .animation(reduceMotion ? nil : VESSMotion.selection, value: hue == nil ? false : isSelected)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .vessHaptic(.selection, trigger: isSelected)
    }
}

/// A hued chip's capsule: glass, tinted and outlined in the hue when
/// selected; 4 pt inside the 44 pt hit area, as the plain chip.
private struct HueSurface: ViewModifier {
    let hue: Color?
    let isSelected: Bool
    let tint: Color?

    func body(content: Content) -> some View {
        if let hue {
            let shape = Capsule()
            let border = shape.strokeBorder(isSelected ? hue : Color.clear, lineWidth: 1)
            if #available(iOS 26, *) {
                content
                    .padding(.vertical, -VESSSpacing.xxs)
                    .glassEffect(.regular.tint(isSelected ? tint : nil).interactive(), in: shape)
                    .overlay(border)
                    .padding(.vertical, VESSSpacing.xxs)
            } else {
                content
                    .padding(.vertical, -VESSSpacing.xxs)
                    .background((isSelected ? tint : nil) ?? VESSColor.fill, in: shape)
                    .overlay(isSelected ? nil : shape.strokeBorder(VESSColor.divider))
                    .overlay(border)
                    .padding(.vertical, VESSSpacing.xxs)
            }
        } else {
            content
        }
    }
}

/// One choice among a few, as a row of `VESSChip`s: one line that scrolls
/// sideways if it runs out of room, wrapping onto more lines
/// (`VESSChipFlow`) at accessibility sizes so no chip is cut off. The
/// selected chip changes with `VESSMotion.fade`; each chip plays its own
/// selection haptic, as everywhere else.
struct VESSChipRow<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [(value: Value, title: LocalizedStringResource)]

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VESSChipFlow { chips }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: VESSSpacing.xs) { chips }
                }
                .scrollClipDisabled()
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var chips: some View {
        ForEach(options, id: \.value) { option in
            VESSChip(title: option.title, isSelected: selection == option.value) {
                withAnimation(VESSMotion.fade) { selection = option.value }
            }
        }
    }
}

/// Lays chips out in rows that wrap to the available width.
struct VESSChipFlow: Layout {
    var spacing: CGFloat = VESSSpacing.xs
    /// Each row centred instead of starting at the leading edge.
    var centersRows = false

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(for: subviews, width: proposal.width ?? .infinity)
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(for: subviews, width: bounds.width) {
            var x = centersRows ? bounds.minX + max(0, (bounds.width - row.width) / 2) : bounds.minX
            for index in row.indices {
                let size = Self.size(of: subviews[index], width: bounds.width)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    /// Its own size, but never wider than the row: a long item (a tag at
    /// large text sizes) wraps instead of running off the screen.
    private static func size(of subview: LayoutSubview, width: CGFloat) -> CGSize {
        let ideal = subview.sizeThatFits(.unspecified)
        guard ideal.width > width, width.isFinite else { return ideal }
        return subview.sizeThatFits(ProposedViewSize(width: width, height: nil))
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func rows(for subviews: Subviews, width: CGFloat) -> [Row] {
        var rows: [Row] = [Row()]
        for index in subviews.indices {
            let size = Self.size(of: subviews[index], width: width)
            let needed = rows[rows.count - 1].indices.isEmpty ? size.width : rows[rows.count - 1].width + spacing + size.width
            if needed > width, !rows[rows.count - 1].indices.isEmpty {
                rows.append(Row())
            }
            let isFirst = rows[rows.count - 1].indices.isEmpty
            rows[rows.count - 1].indices.append(index)
            rows[rows.count - 1].width += (isFirst ? 0 : spacing) + size.width
            rows[rows.count - 1].height = max(rows[rows.count - 1].height, size.height)
        }
        return rows
    }
}

#if DEBUG
private struct VESSChipRowSample: View {
    @State private var meal = "all"
    @State private var range = 7

    var body: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xl) {
            VESSChipRow(selection: $meal, options: [
                ("all", "All"), ("breakfast", "Breakfast"), ("lunch", "Lunch"),
                ("dinner", "Dinner"), ("snacks", "Snacks"),
            ])
            VESSChipRow(selection: $range, options: [
                (7, "7 days"), (30, "30 days"), (90, "90 days"),
            ])
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(VESSSpacing.screenInset)
        .background(VESSColor.background)
    }
}

/// Every chip state: unselected, selected and disabled, today's bordered
/// chip next to the borderless proposal.
private struct VESSChipStates: View {
    var body: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.md) {
            ForEach([true, false], id: \.self) { bordered in
                Text(verbatim: bordered ? "Current · hairline" : "Proposed · borderless")
                    .vessTextStyle(.labelCaps)
                    .foregroundStyle(VESSColor.secondaryText)
                VESSChipFlow {
                    VESSChip(title: "Recent", isSelected: false, isBordered: bordered) {}
                    VESSChip(title: "Saved meals", isSelected: true, isBordered: bordered) {}
                    VESSChip(title: "Favourites", isSelected: false, isBordered: bordered) {}
                        .disabled(true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(VESSSpacing.screenInset)
        .background(VESSColor.background)
    }
}

#Preview("Chip · Dark") {
    VESSChipStates().preferredColorScheme(.dark)
}

#Preview("Chip · Light") {
    VESSChipStates().preferredColorScheme(.light)
}

#Preview("Chip · AX5") {
    VESSChipStates()
        .dynamicTypeSize(.accessibility5)
        .preferredColorScheme(.dark)
}

#Preview("Chip row · Dark") {
    VESSChipRowSample().preferredColorScheme(.dark)
}

#Preview("Chip row · Light") {
    VESSChipRowSample().preferredColorScheme(.light)
}

#Preview("Chip row · AX5") {
    VESSChipRowSample()
        .dynamicTypeSize(.accessibility5)
        .preferredColorScheme(.dark)
}
#endif

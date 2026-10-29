import SwiftUI

/// A selectable capsule for filters, presets and suggestions. Selected is
/// the filled accent capsule; unselected is raised with a hairline. State is
/// carried by luminance and the selected trait, never by hue alone.
struct VESSChip: View {
    let title: LocalizedStringResource
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .vessTextStyle(.bodyS)
                .foregroundStyle(isSelected ? VESSColor.onAccent : VESSColor.text)
                .padding(.horizontal, VESSSpacing.sm + 2)
                .padding(.vertical, VESSSpacing.xs)
                .frame(minHeight: VESSHitTarget.minimum)
                .background {
                    Capsule()
                        .fill(isSelected ? VESSColor.accentFill : VESSColor.fill)
                        .overlay(Capsule().strokeBorder(isSelected ? Color.clear : VESSColor.divider))
                        .padding(.vertical, VESSSpacing.xxs)
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .vessHaptic(.selection, trigger: isSelected)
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

import SwiftUI

/// PickTile (D01, D03): an outline symbol over its name, 84 pt tall, in a
/// grid of four. The selected tile is raised and outlined in greyscale (a
/// choice, not data). Grows with Dynamic Type; callers drop to fewer
/// columns at larger sizes.
///
/// With a `hue` (the drink sheet's types, in the water colour) the tile is
/// Liquid Glass like the Add sheet's type tiles (`VESSAddTypeTile`; a
/// solid fill below iOS 26), and the selected tile is tinted in the hue
/// with its icon in the hue. The change animates (`VESSMotion.selection`;
/// instant with Reduce Motion).
struct VESSPickTile: View {
    let title: Text
    let systemImage: String
    let isSelected: Bool
    let action: () -> Void
    /// A custom template icon instead of the symbol (Sober's own art),
    /// sized and tinted like the symbols beside it.
    var image: Image?
    /// The metric hue of the selected state; `nil`: the greyscale tile.
    var hue: Color?

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// One height for every symbol, so names line up across tiles.
    @ScaledMetric(relativeTo: .title3) private var iconHeight: CGFloat = 26

    static let height: CGFloat = 84

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: VESSRadius.thumbnail, style: .continuous)
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: VESSSpacing.xs) {
                Group {
                    if let image {
                        image
                            .renderingMode(.template)
                            .resizable()
                            .scaledToFit()
                            .frame(width: iconHeight, height: iconHeight)
                    } else {
                        Image(systemName: systemImage)
                            .font(.title3)
                            .frame(height: iconHeight)
                    }
                }
                .foregroundStyle(iconColor)
                .accessibilityHidden(true)
                title
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(isSelected ? VESSColor.text : VESSColor.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .padding(.vertical, VESSSpacing.sm)
            .padding(.horizontal, VESSSpacing.xs)
            .frame(maxWidth: .infinity, minHeight: Self.height)
            .modifier(Surface(hue: hue, isSelected: isSelected, tint: tint, shape: shape))
            .contentShape(shape)
            // Hued tiles only: without a hue the value never changes, so the
            // caller's own animation passes through.
            .animation(reduceMotion ? nil : VESSMotion.selection, value: hue == nil ? false : isSelected)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .vessHaptic(.selection, trigger: isSelected)
    }

    private var iconColor: Color {
        guard isSelected else { return VESSColor.secondaryText }
        return hue ?? VESSColor.text
    }

    private var tint: Color? {
        guard isSelected, let hue else { return nil }
        return hue.opacity(VESSAddTypeTile.fillOpacity(for: colorScheme))
    }

    /// Greyscale raised tile, or (with a hue) glass tinted when selected.
    private struct Surface: ViewModifier {
        let hue: Color?
        let isSelected: Bool
        let tint: Color?
        let shape: RoundedRectangle

        func body(content: Content) -> some View {
            if let hue {
                let border = shape.strokeBorder(isSelected ? hue : Color.clear, lineWidth: 1)
                if #available(iOS 26, *) {
                    content
                        .glassEffect(.regular.tint(tint).interactive(), in: shape)
                        .overlay(border)
                } else {
                    content
                        .background(tint ?? VESSColor.fill, in: shape)
                        .overlay(isSelected ? nil : shape.strokeBorder(VESSColor.divider, lineWidth: 1))
                        .overlay(border)
                }
            } else {
                content
                    .background(isSelected ? VESSColor.borderStrong : VESSColor.fill, in: shape)
                    .overlay(shape.strokeBorder(isSelected ? VESSColor.secondaryText : VESSColor.divider, lineWidth: 1))
            }
        }
    }

    /// Four across; three from the xxLarge text size; two at accessibility sizes.
    static func columns(for size: DynamicTypeSize) -> [GridItem] {
        let count = size.isAccessibilitySize ? 2 : (size > .xLarge ? 3 : 4)
        return Array(repeating: GridItem(.flexible(), spacing: VESSSpacing.xs), count: count)
    }
}

#Preview("Pick tiles") {
    LazyVGrid(columns: VESSPickTile.columns(for: .large), spacing: VESSSpacing.xs) {
        VESSPickTile(title: Text(verbatim: "Water"), systemImage: "drop", isSelected: true) {}
        VESSPickTile(title: Text(verbatim: "Sparkling"), systemImage: "humidity", isSelected: false) {}
        VESSPickTile(title: Text(verbatim: "Coffee"), systemImage: "mug", isSelected: false) {}
        VESSPickTile(title: Text(verbatim: "More"), systemImage: "ellipsis", isSelected: false) {}
    }
    .padding()
    .background(VESSColor.background)
    .preferredColorScheme(.dark)
}

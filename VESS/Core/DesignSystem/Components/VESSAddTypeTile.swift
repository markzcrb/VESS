import SwiftUI

/// A tile in the Add sheet's type carousel (21, 22; Figma AddTypeTile).
///
/// A 72 pt circle. The carousel scales tiles away from the centre (down to
/// 0.78, so 56 pt), which keeps the size change continuous while dragging.
/// The fill is the type colour at 20 % (Dark) or 14 % (Light), as tinted
/// Liquid Glass on iOS 26 and a solid fill before; the icon is the type
/// colour. Neutral types (`hue == nil`) use the plain fill and text colour.
/// The size doesn't scale with Dynamic Type: the name under the carousel
/// does.
///
/// Wave 6: every glyph is a filled symbol at one size in one frame, with
/// hierarchical rendering in the type colour. The glass gets a thin edge
/// with a light along its top; on iOS 18 and with Reduce Transparency the
/// fill is solid with a plain hairline edge. The glyph bounces once when
/// its tile becomes the selection (not with Reduce Motion).
struct VESSAddTypeTile: View {
    let systemImage: String
    /// The metric hue, or `nil` for Photo, Habits and Weight.
    let hue: Color?
    /// The centred tile: becoming it bounces the glyph once.
    var isSelected = false

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var bounce = 0

    static let size: CGFloat = 72
    /// Every glyph's point size and the square it's centred in, so wide
    /// (dumbbell, pills) and tall (fork and knife) symbols weigh the same.
    static let symbolSize: CGFloat = 28
    static let symbolFrame: CGFloat = 36
    /// Tile fill opacity of the type colour (also the selected drink
    /// tile's and size chip's tint, `VESSPickTile` and `VESSChip` `hue`).
    private static let fillOpacityDark = 0.20
    private static let fillOpacityLight = 0.14

    static func fillOpacity(for colorScheme: ColorScheme) -> Double {
        colorScheme == .dark ? fillOpacityDark : fillOpacityLight
    }

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: Self.symbolSize, weight: .medium))
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(hue ?? VESSColor.text)
            .frame(width: Self.symbolFrame, height: Self.symbolFrame)
            .symbolEffect(.bounce, options: .nonRepeating, value: bounce)
            .frame(width: Self.size, height: Self.size)
            .modifier(Surface(fill: fill))
            .accessibilityHidden(true)
            .onChange(of: isSelected) { _, selected in
                if selected, !reduceMotion { bounce += 1 }
            }
    }

    /// Tinted glass with a thin edge lit at the top where the system has
    /// it; the same tint as a solid fill with a `borderStrong` edge on iOS
    /// 18 and with Reduce Transparency. Both edges are the inputs'
    /// `VESSInput.edge`. Not interactive: the carousel owns the
    /// gestures.
    private struct Surface: ViewModifier {
        let fill: Color

        @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

        func body(content: Content) -> some View {
            if !reduceTransparency, #available(iOS 26, *) {
                content
                    .glassEffect(.regular.tint(fill), in: Circle())
                    .overlay(
                        Circle().strokeBorder(
                            LinearGradient(colors: [VESSColor.glassHighlight, VESSColor.borderStrong.opacity(0)],
                                           startPoint: .top, endPoint: .bottom),
                            lineWidth: VESSInput.edge
                        )
                    )
            } else {
                content
                    .background(fill, in: Circle())
                    .overlay(Circle().strokeBorder(VESSColor.borderStrong, lineWidth: VESSInput.edge))
            }
        }
    }

    private var fill: Color {
        guard let hue else { return VESSColor.fill }
        return hue.opacity(Self.fillOpacity(for: colorScheme))
    }
}

#Preview("Tiles") {
    HStack(spacing: VESSSpacing.sm) {
        VESSAddTypeTile(systemImage: "camera.fill", hue: nil).scaleEffect(0.78)
        VESSAddTypeTile(systemImage: "bolt.fill", hue: VESSColor.carbs).scaleEffect(0.78)
        VESSAddTypeTile(systemImage: "fork.knife", hue: VESSColor.calories, isSelected: true)
        VESSAddTypeTile(systemImage: "waterbottle.fill", hue: VESSColor.water).scaleEffect(0.78)
        VESSAddTypeTile(systemImage: "pills.fill", hue: VESSColor.fat).scaleEffect(0.78)
    }
    .padding()
    .background(VESSColor.background)
    .preferredColorScheme(.dark)
}

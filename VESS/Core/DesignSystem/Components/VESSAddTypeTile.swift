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
struct VESSAddTypeTile: View {
    let systemImage: String
    /// The metric hue, or `nil` for Photo, Habits and Weight.
    let hue: Color?

    @Environment(\.colorScheme) private var colorScheme

    static let size: CGFloat = 72
    /// Tile fill opacity of the type colour.
    private static let fillOpacityDark = 0.20
    private static let fillOpacityLight = 0.14

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 28, weight: .regular))
            .foregroundStyle(hue ?? VESSColor.text)
            .frame(width: Self.size, height: Self.size)
            .modifier(Surface(fill: fill))
            .accessibilityHidden(true)
    }

    /// Tinted glass where the system has it, the same tint as a solid fill
    /// on iOS 18. Not interactive: the carousel owns the gestures.
    private struct Surface: ViewModifier {
        let fill: Color

        func body(content: Content) -> some View {
            if #available(iOS 26, *) {
                content.glassEffect(.regular.tint(fill), in: Circle())
            } else {
                content.background(fill, in: Circle())
            }
        }
    }

    private var fill: Color {
        guard let hue else { return VESSColor.fill }
        return hue.opacity(colorScheme == .dark ? Self.fillOpacityDark : Self.fillOpacityLight)
    }
}

extension View {
    /// Groups the tiles' glass on iOS 26, so it is rendered together (one
    /// sampling pass); spacing 0, so neighbouring tiles never blend. Before
    /// iOS 26, unchanged.
    func vessAddTypeTileGroup() -> some View {
        modifier(AddTypeTileGroup())
    }
}

private struct AddTypeTileGroup: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            GlassEffectContainer(spacing: 0) { content }
        } else {
            content
        }
    }
}

#Preview("Tiles") {
    HStack(spacing: VESSSpacing.sm) {
        VESSAddTypeTile(systemImage: "camera", hue: nil).scaleEffect(0.78)
        VESSAddTypeTile(systemImage: "bolt", hue: VESSColor.carbs).scaleEffect(0.78)
        VESSAddTypeTile(systemImage: "fork.knife", hue: VESSColor.calories)
        VESSAddTypeTile(systemImage: "waterbottle", hue: VESSColor.water).scaleEffect(0.78)
    }
    .padding()
    .background(VESSColor.background)
    .preferredColorScheme(.dark)
}

import SwiftUI

extension View {
    /// An input's surface (wave 6, `References/polish-round/wave6/chat-composer.jpg`):
    /// the composer's material (`VESSComposerSurface`: Liquid Glass tinted
    /// with `fill` on iOS 26, solid `fill` before and with Reduce
    /// Transparency) with a thin light edge. The tint keeps the token inks
    /// readable on whatever the glass sits over (a card, a sheet, the
    /// brand gradient: untinted, its mist lifted Dark's glass until the
    /// placeholder fell under 4.5:1). Only inputs use it; rows and cards
    /// stay solid.
    func vessInputSurface<S: InsettableShape>(
        in shape: S,
        edge: Color = VESSColor.borderStrong,
        edgeWidth: CGFloat = VESSInput.edge
    ) -> some View {
        modifier(VESSComposerSurface(shape: shape, tint: VESSColor.fill))
            .overlay(shape.strokeBorder(edge, lineWidth: edgeWidth))
    }
}

extension View {
    /// Groups many inputs' glass into one `GlassEffectContainer` on iOS 26,
    /// so a long list of fields (Scan receipt's review) renders it in one
    /// pass. Spacing 0: neighbouring fields never blend into each other.
    /// Before iOS 26 the inputs are solid and this does nothing.
    @ViewBuilder
    func vessInputGlassContainer() -> some View {
        if #available(iOS 26, *) {
            GlassEffectContainer(spacing: 0) { self }
        } else {
            self
        }
    }
}

/// A round button inside an input's capsule: a 40 pt circle on a subtle
/// fill (`divider`, a step off the glass in both modes) in a 44 pt hit
/// area. The search fields' clear and barcode buttons.
struct VESSInputButton: View {
    let systemImage: String
    let label: LocalizedStringResource
    var ink: Color = VESSColor.text
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.body.weight(.medium))
                .foregroundStyle(ink)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .frame(width: VESSInput.button, height: VESSInput.button)
                .background(VESSColor.divider, in: Circle())
                .frame(minWidth: VESSHitTarget.minimum, minHeight: VESSHitTarget.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
    }
}

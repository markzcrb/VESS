import SwiftUI

/// Button styles for VESS. Use one `.vessPrimary` button per screen at most.
///
///     Button("Add to dinner") { … }
///         .buttonStyle(.vessPrimary)
struct VESSButtonStyle: ButtonStyle {
    enum Variant {
        /// Light capsule (dark in Light mode), full width: the screen's primary action.
        case primary
        /// Raised capsule with a hairline, full width: an equal-weight alternative.
        case secondary
        /// Link-coloured text only, for low-emphasis actions such as "Add to lunch".
        case quiet
        /// Compact raised capsule for inline quick actions such as "+250 ml".
        case quick
        /// Full width on `criticalFill`: confirms that something is deleted or
        /// discarded. Only in a confirmation, never as a screen's main action.
        case destructive
    }

    let variant: Variant

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .vessTextStyle(variant == .quick ? .bodyS : .bodyMStrong)
            .multilineTextAlignment(.center)
            .foregroundStyle(foreground)
            .padding(.horizontal, variant == .quiet ? 0 : VESSSpacing.lg)
            // Only matters at large text sizes, where the label outgrows the
            // minimum height and would otherwise touch the capsule's edge.
            .padding(.vertical, isFullWidth ? VESSSpacing.sm : 0)
            .frame(maxWidth: isFullWidth ? .infinity : nil, minHeight: minHeight)
            .background { background }
            .contentShape(Capsule())
            // Disabled is drawn (raised fill, tertiary text), not faded.
            .opacity(isEnabled && configuration.isPressed ? 0.7 : (isEnabled || isFullWidth ? 1 : 0.4))
            .scaleEffect(configuration.isPressed && !reduceMotion && variant != .quiet ? 0.97 : 1)
            .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: configuration.isPressed)
    }

    private var isFullWidth: Bool {
        variant == .primary || variant == .secondary || variant == .destructive
    }

    private var minHeight: CGFloat {
        isFullWidth ? VESSHitTarget.control : VESSHitTarget.minimum
    }

    private var foreground: Color {
        if !isEnabled && isFullWidth { return VESSColor.tertiaryText }
        return switch variant {
        case .primary: VESSColor.onAccent
        case .secondary, .quick: VESSColor.text
        case .quiet: VESSColor.accent
        case .destructive: VESSColor.onActionFill
        }
    }

    @ViewBuilder
    private var background: some View {
        switch variant {
        case .primary where !isEnabled, .destructive where !isEnabled:
            Capsule().fill(VESSColor.fill)
                .overlay(Capsule().strokeBorder(VESSColor.divider))
        case .primary:
            Capsule().fill(VESSColor.accentFill)
        case .destructive:
            Capsule().fill(VESSColor.criticalFill)
        case .secondary, .quick:
            Capsule().fill(VESSColor.fill)
                .overlay(Capsule().strokeBorder(VESSColor.divider))
        case .quiet:
            Color.clear
        }
    }
}

extension ButtonStyle where Self == VESSButtonStyle {
    static var vessPrimary: VESSButtonStyle { VESSButtonStyle(variant: .primary) }
    static var vessSecondary: VESSButtonStyle { VESSButtonStyle(variant: .secondary) }
    static var vessQuiet: VESSButtonStyle { VESSButtonStyle(variant: .quiet) }
    static var vessQuick: VESSButtonStyle { VESSButtonStyle(variant: .quick) }
    static var vessDestructive: VESSButtonStyle { VESSButtonStyle(variant: .destructive) }
}

/// A round icon button: raised circle with a hairline, or filled (for example
/// an "added" checkmark). 40 pt visual inside a 44 pt hit area.
struct VESSIconButton: View {
    let systemImage: String
    let label: LocalizedStringResource
    var isFilled = false
    let action: () -> Void

    @ScaledMetric(relativeTo: .body) private var size = VESSSize.iconButton

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.body.weight(.medium))
                .foregroundStyle(isFilled ? VESSColor.onAccent : VESSColor.text)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                // Grows with text, but stops before it crowds a title.
                .frame(width: min(size, VESSSize.iconButton * 1.4), height: min(size, VESSSize.iconButton * 1.4))
                .background(Circle().fill(isFilled ? VESSColor.accentFill : VESSColor.fill))
                .overlay(Circle().strokeBorder(VESSColor.divider))
                .frame(minWidth: VESSHitTarget.minimum, minHeight: VESSHitTarget.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
        .accessibilityShowsLargeContentViewer {
            Label { Text(label) } icon: { Image(systemName: systemImage) }
        }
    }
}

/// A text link: sentence case, the accent colour, normal tracking, the arrow
/// inline so it wraps with the words. At least 44 pt tall.
struct VESSTextLink: View {
    let title: LocalizedStringResource
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("\(Text(title)) \(Image(systemName: "arrow.right"))")
                .vessTextStyle(.bodyM)
                .foregroundStyle(VESSColor.accent)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: VESSHitTarget.minimum, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(title))
        .accessibilityAddTraits(.isLink)
    }
}

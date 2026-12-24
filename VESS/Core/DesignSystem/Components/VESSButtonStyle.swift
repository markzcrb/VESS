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
        /// Compact capsule with a hairline outline and no fill, primary text:
        /// a quiet header action such as W01's Finish.
        case outline
    }

    let variant: Variant
    /// The hairline on raised capsules (secondary, quick, and disabled
    /// primary or destructive). `false` is an overhaul proposal (opt-in, no
    /// screen uses it yet): the same capsules set apart by tone only.
    var isBordered = true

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
        case .secondary, .quick, .outline: VESSColor.text
        case .quiet: VESSColor.accent
        case .destructive: VESSColor.onActionFill
        }
    }

    @ViewBuilder
    private var background: some View {
        switch variant {
        case .primary where !isEnabled, .destructive where !isEnabled:
            Capsule().fill(VESSColor.fill)
                .overlay(Capsule().strokeBorder(isBordered ? VESSColor.divider : .clear))
        case .primary:
            Capsule().fill(VESSColor.accentFill)
        case .destructive:
            Capsule().fill(VESSColor.criticalFill)
        case .secondary, .quick:
            Capsule().fill(VESSColor.fill)
                .overlay(Capsule().strokeBorder(isBordered ? VESSColor.divider : .clear))
        case .outline:
            Capsule().strokeBorder(VESSColor.borderStrong, lineWidth: VESSSize.hairline)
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
    static var vessOutline: VESSButtonStyle { VESSButtonStyle(variant: .outline) }
}

/// A round icon button: raised circle with a hairline, or filled (for example
/// an "added" checkmark). 40 pt visual inside a 44 pt hit area.
///
/// `glass` is for a button floating over scrolling content: Liquid Glass in
/// the circle on iOS 26 and later, the thin material with a hairline before
/// (as `VESSDockedBar`). `isFilled` applies to the standard variant only.
struct VESSIconButton: View {
    enum Variant {
        case standard
        case glass
        /// The glyph alone, no circle (R04's inline back chevron).
        case plain
    }

    let systemImage: String
    let label: LocalizedStringResource
    var isFilled = false
    var variant: Variant = .standard
    let action: () -> Void

    @ScaledMetric(relativeTo: .body) private var size = VESSSize.iconButton

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.body.weight(.medium))
                .foregroundStyle(isFilled && variant == .standard ? VESSColor.onAccent : VESSColor.text)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                // Grows with text, but stops before it crowds a title.
                .frame(width: min(size, VESSSize.iconButton * 1.4), height: min(size, VESSSize.iconButton * 1.4))
                .modifier(VESSIconButtonSurface(variant: variant, isFilled: isFilled))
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

/// The icon button's circle: raised with a hairline (or filled), or glass.
private struct VESSIconButtonSurface: ViewModifier {
    let variant: VESSIconButton.Variant
    let isFilled: Bool

    func body(content: Content) -> some View {
        switch variant {
        case .standard:
            content
                .background(Circle().fill(isFilled ? VESSColor.accentFill : VESSColor.fill))
                .overlay(Circle().strokeBorder(VESSColor.divider))
        case .plain:
            content
        case .glass:
            if #available(iOS 26, *) {
                content.glassEffect(.regular.interactive(), in: Circle())
            } else {
                content
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay(Circle().strokeBorder(VESSColor.divider))
            }
        }
    }
}

/// A text link: sentence case, the accent colour, normal tracking, the arrow
/// inline so it wraps with the words (joined to the last one by a
/// non-breaking space, so it never sits alone). At least 44 pt tall.
struct VESSTextLink: View {
    let title: LocalizedStringResource
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("\(Text(title))\u{00A0}\(Image(systemName: "arrow.right"))")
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

#if DEBUG
/// Every button variant, enabled and disabled, today's hairline capsules
/// next to the borderless proposal. Pressed: press and hold.
private struct VESSButtonSamples: View {
    let isBordered: Bool

    var body: some View {
        VStack(spacing: VESSSpacing.sm) {
            Text(verbatim: isBordered ? "Current · hairline" : "Proposed · borderless")
                .vessTextStyle(.labelCaps)
                .foregroundStyle(VESSColor.secondaryText)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("Add to dinner · 312\u{00A0}kcal") {}
                .buttonStyle(VESSButtonStyle(variant: .primary, isBordered: isBordered))
            Button("Disabled") {}
                .buttonStyle(VESSButtonStyle(variant: .primary, isBordered: isBordered))
                .disabled(true)
            Button("Log a workout") {}
                .buttonStyle(VESSButtonStyle(variant: .secondary, isBordered: isBordered))
            Button("Discard") {}
                .buttonStyle(VESSButtonStyle(variant: .destructive, isBordered: isBordered))
            HStack {
                Button("+250\u{00A0}ml") {}
                    .buttonStyle(VESSButtonStyle(variant: .quick, isBordered: isBordered))
                Button("+250\u{00A0}ml") {}
                    .buttonStyle(VESSButtonStyle(variant: .quick, isBordered: isBordered))
                    .disabled(true)
                Button("Finish") {}
                    .buttonStyle(.vessOutline)
                Spacer()
                Button("Add to dinner") {}
                    .buttonStyle(VESSButtonStyle(variant: .quiet, isBordered: isBordered))
            }
        }
    }
}

private struct VESSButtonStates: View {
    var body: some View {
        ScrollView {
            VStack(spacing: VESSSpacing.xl) {
                VESSButtonSamples(isBordered: true)
                VESSButtonSamples(isBordered: false)
            }
            .padding(VESSSpacing.screenInset)
        }
        .background(VESSColor.background)
    }
}

#Preview("Buttons · Dark") {
    VESSButtonStates().preferredColorScheme(.dark)
}

#Preview("Buttons · Light") {
    VESSButtonStates().preferredColorScheme(.light)
}

#Preview("Buttons · AX5") {
    VESSButtonStates()
        .dynamicTypeSize(.accessibility5)
        .preferredColorScheme(.dark)
}

/// The standard icon buttons, and the glass one floating over a scrolling list.
private struct VESSIconButtonSamples: View {
    private let foods = ["Salmon fillet", "Greek yogurt", "Rolled oats", "Blueberries", "Sourdough toast",
                         "Prawns", "Avocado", "Feta", "Brown rice", "Spinach", "Lentil soup", "Banana"]

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: VESSSpacing.sm) {
                        VESSIconButton(systemImage: "plus", label: "Add") {}
                        VESSIconButton(systemImage: "checkmark", label: "Added", isFilled: true) {}
                    }
                    .padding(.bottom, VESSSpacing.md)
                    ForEach(foods, id: \.self) { food in
                        Text(verbatim: food)
                            .vessTextStyle(.bodyM)
                            .foregroundStyle(VESSColor.text)
                            .frame(maxWidth: .infinity, minHeight: VESSSize.rowHeight, alignment: .leading)
                            .overlay(alignment: .bottom) { Rectangle().fill(VESSColor.divider).frame(height: 1) }
                    }
                }
                .padding(.horizontal, VESSSpacing.screenInset)
                .padding(.top, VESSSpacing.huge)
            }
            VESSIconButton(systemImage: "xmark", label: "Close", variant: .glass) {}
                .padding(.trailing, VESSSpacing.md)
        }
        .background(VESSColor.background)
    }
}

#Preview("Icon button · Dark") {
    VESSIconButtonSamples().preferredColorScheme(.dark)
}

#Preview("Icon button · Light") {
    VESSIconButtonSamples().preferredColorScheme(.light)
}

#Preview("Icon button · AX5") {
    VESSIconButtonSamples()
        .dynamicTypeSize(.accessibility5)
        .preferredColorScheme(.dark)
}
#endif

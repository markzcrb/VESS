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
        /// Full width on Liquid Glass (the thin material with a hairline
        /// below iOS 26, as `VESSIconButton`'s glass): an equal-weight
        /// action on a glass sheet, such as W02's −15 s and +15 s.
        case glass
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
            .modifier(VESSButtonGlass(isOn: variant == .glass))
            .contentShape(Capsule())
            // Disabled is drawn (raised fill, tertiary text), not faded.
            .opacity(isEnabled && showsPress(configuration) ? VESSMotion.pressedOpacity : (isEnabled || isFullWidth ? 1 : 0.4))
            .scaleEffect(showsPress(configuration) && !reduceMotion && variant != .quiet ? VESSMotion.pressedScale : 1)
            .animation(reduceMotion ? nil : VESSMotion.press, value: configuration.isPressed)
    }

    private var isFullWidth: Bool {
        variant == .primary || variant == .secondary || variant == .destructive || variant == .glass
    }

    /// Interactive glass answers the touch itself; the material fallback dims and shrinks.
    private func showsPress(_ configuration: Configuration) -> Bool {
        guard configuration.isPressed else { return false }
        if variant == .glass, #available(iOS 26, *) { return false }
        return true
    }

    private var minHeight: CGFloat {
        isFullWidth ? VESSHitTarget.control : VESSHitTarget.minimum
    }

    private var foreground: Color {
        if !isEnabled && isFullWidth { return VESSColor.tertiaryText }
        return switch variant {
        case .primary: VESSColor.onAccent
        case .secondary, .quick, .outline, .glass: VESSColor.text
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
        case .quiet, .glass:
            Color.clear
        }
    }
}

/// `VESSButtonStyle.glass`'s capsule: `VESSIconButtonSurface`'s glass.
private struct VESSButtonGlass: ViewModifier {
    let isOn: Bool

    func body(content: Content) -> some View {
        if isOn {
            content.modifier(VESSIconButtonSurface(variant: .glass, shape: Capsule()))
        } else {
            content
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
    static var vessGlass: VESSButtonStyle { VESSButtonStyle(variant: .glass) }
}

/// Press feedback for anything tappable that isn't a capsule button: card
/// rows, cards and the icon and capsule buttons. While pressed it dims and
/// shrinks a little (`VESSMotion.press`); Reduce Motion: dim only.
///
/// Inside a card `VESSRowGroup`, the group draws the card, so the group
/// shrinks the whole card (the style tells it through `VESSPressedKey`)
/// and the style only dims.
///
///     NavigationLink(value: route) { VESSListRow(…) }
///         .buttonStyle(.vessPress)
struct VESSPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.vessPressScaledByCard) private var isScaledByCard

    func makeBody(configuration: Configuration) -> some View {
        let isPressed = configuration.isPressed
        configuration.label
            .opacity(isPressed ? VESSMotion.pressedOpacity : 1)
            .scaleEffect(isPressed && !reduceMotion && !isScaledByCard ? VESSMotion.pressedScale : 1)
            .animation(reduceMotion ? VESSMotion.reducedCrossfade : VESSMotion.press, value: isPressed)
            .preference(key: VESSPressedKey.self, value: isPressed)
    }
}

extension ButtonStyle where Self == VESSPressStyle {
    static var vessPress: VESSPressStyle { VESSPressStyle() }
}

extension EnvironmentValues {
    /// Set by a card `VESSRowGroup`: it shrinks the pressed card itself.
    @Entry var vessPressScaledByCard = false
}

/// A `VESSPressStyle` button inside is held down.
struct VESSPressedKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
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
        /// The system glass button (`.buttonStyle(.glass)`) on iOS 26;
        /// `standard` on iOS 18 and with Reduce Transparency. Icon and
        /// capsule buttons in this variant share one height.
        case systemGlass
    }

    let systemImage: String
    let label: LocalizedStringResource
    var isFilled = false
    var variant: Variant = .standard
    let action: () -> Void

    @ScaledMetric(relativeTo: .body) private var size = VESSSize.iconButton
    @ScaledMetric(relativeTo: .body) private var glassSide = VESSSize.systemGlassLabel
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        if #available(iOS 26, *), variant == .systemGlass, !reduceTransparency {
            Button(action: action) {
                Image(systemName: systemImage)
                    .font(.body.weight(.medium))
                    .foregroundStyle(VESSColor.text)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .frame(width: min(glassSide, VESSSize.systemGlassLabel * 1.4),
                           height: min(glassSide, VESSSize.systemGlassLabel * 1.4))
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .accessibilityLabel(Text(label))
            .accessibilityShowsLargeContentViewer {
                Label { Text(label) } icon: { Image(systemName: systemImage) }
            }
        } else {
            solidBody
        }
    }

    private var solidBody: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.body.weight(.medium))
                .foregroundStyle(isFilled && variant == .standard ? VESSColor.onAccent : VESSColor.text)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                // Grows with text, but stops before it crowds a title.
                .frame(width: min(size, VESSSize.iconButton * 1.4), height: min(size, VESSSize.iconButton * 1.4))
                .modifier(VESSIconButtonSurface(variant: variant, isFilled: isFilled, shape: Circle()))
                .frame(minWidth: VESSHitTarget.minimum, minHeight: VESSHitTarget.minimum)
                .contentShape(Rectangle())
        }
        .modifier(VESSIconButtonPress(variant: variant))
        .accessibilityLabel(Text(label))
        .accessibilityShowsLargeContentViewer {
            Label { Text(label) } icon: { Image(systemName: systemImage) }
        }
    }
}

/// The icon button's circle, and `VESSCapsuleButton`'s capsule: raised
/// with a hairline (or filled), or glass. One surface for both shapes, so
/// the two buttons always match.
struct VESSIconButtonSurface<S: InsettableShape>: ViewModifier {
    let variant: VESSIconButton.Variant
    var isFilled = false
    let shape: S

    func body(content: Content) -> some View {
        switch variant {
        case .standard, .systemGlass:
            content
                .background(shape.fill(isFilled ? VESSColor.accentFill : VESSColor.fill))
                .overlay(shape.strokeBorder(VESSColor.divider))
        case .plain:
            content
        case .glass:
            if #available(iOS 26, *) {
                content.glassEffect(.regular.interactive(), in: shape)
            } else {
                content
                    .background(.ultraThinMaterial, in: shape)
                    .overlay(shape.strokeBorder(VESSColor.divider))
            }
        }
    }
}

/// The icon and capsule buttons' pressed state: `VESSPressStyle`, except on
/// glass, whose interactive glass already answers the touch. On a card row
/// (a food row's "+") the button shrinks alone, never the card around it.
private struct VESSIconButtonPress: ViewModifier {
    let variant: VESSIconButton.Variant

    func body(content: Content) -> some View {
        Group {
            if variant == .glass {
                content.buttonStyle(.plain)
            } else {
                content.buttonStyle(.vessPress)
            }
        }
        .environment(\.vessPressScaledByCard, false)
        .transformPreference(VESSPressedKey.self) { $0 = false }
    }
}

/// A text action on the icon button's surface: "Restore", "Share", "Done",
/// "Add". The same fill, hairline (or glass) and pressed state as the round
/// ✕ beside it, a sentence-case semibold label in primary ink, 40 pt tall
/// (`.small`: 32 pt, for a row) inside a 44 pt hit area. Like the icon
/// button, it stops growing at accessibility sizes, with the Large Content
/// Viewer instead. A destructive role keeps the critical colour; disabled
/// is dimmed.
///
/// In a toolbar, hide the item's shared glass background
/// (`.vessSharedBackgroundHidden()`) so it isn't drawn twice.
struct VESSCapsuleButton: View {
    enum Size {
        case regular, small
    }

    let title: LocalizedStringResource
    var size: Size = .regular
    var role: ButtonRole?
    var variant: VESSIconButton.Variant = .standard
    let action: () -> Void

    @ScaledMetric(relativeTo: .body) private var glassHeight = VESSSize.systemGlassLabel
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        if #available(iOS 26, *), variant == .systemGlass, !reduceTransparency {
            Button(role: role, action: action) {
                Text(title)
                    .vessTextStyle(.bodyMStrong)
                    .fontWeight(.semibold)
                    .foregroundStyle(role == .destructive ? VESSColor.criticalText : VESSColor.text)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    // The circle's height, so the two glass buttons match.
                    .frame(minHeight: min(glassHeight, VESSSize.systemGlassLabel * 1.4))
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.capsule)
            .accessibilityShowsLargeContentViewer { Text(title) }
        } else {
            Button(role: role, action: action) {
                VESSCapsuleLabel(title: title, size: size, isDestructive: role == .destructive, variant: variant)
            }
            .modifier(VESSIconButtonPress(variant: variant))
            .accessibilityShowsLargeContentViewer { Text(title) }
        }
    }
}

/// `VESSCapsuleButton`'s look, for a `NavigationLink` label (HabitsView's
/// Sober). Add `.buttonStyle(.plain)` and the Large Content Viewer on the link.
struct VESSCapsuleLabel: View {
    let title: LocalizedStringResource
    var size: VESSCapsuleButton.Size = .regular
    var isDestructive = false
    var variant: VESSIconButton.Variant = .standard

    @Environment(\.isEnabled) private var isEnabled
    @ScaledMetric(relativeTo: .body) private var height = VESSSize.iconButton
    @ScaledMetric(relativeTo: .body) private var smallHeight = VESSSize.capsuleButtonSmall

    var body: some View {
        // Grows with text, but stops before it crowds a title (as the circle).
        let visualHeight = size == .small
            ? min(smallHeight, VESSSize.capsuleButtonSmall * 1.4)
            : min(height, VESSSize.iconButton * 1.4)
        Text(title)
            .vessTextStyle(size == .small ? .bodyS : .bodyMStrong)
            .fontWeight(.semibold)
            .foregroundStyle(isDestructive ? VESSColor.criticalText : VESSColor.text)
            .lineLimit(1)
            .padding(.horizontal, size == .small ? VESSSpacing.sm : VESSSpacing.md)
            .frame(minWidth: visualHeight, minHeight: visualHeight)
            .modifier(VESSIconButtonSurface(variant: variant, shape: Capsule()))
            // A toolbar item proposes about a circle's width; without this
            // the word collapses to its first letter ("Sober" as "S") or
            // spills out of its capsule.
            .fixedSize(horizontal: true, vertical: false)
            .opacity(isEnabled ? 1 : 0.4)
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .frame(minWidth: VESSHitTarget.minimum, minHeight: VESSHitTarget.minimum)
            .contentShape(Rectangle())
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
                        VESSCapsuleButton(title: "Restore") {}
                        VESSCapsuleButton(title: "Restore") {}.disabled(true)
                        VESSCapsuleButton(title: "Add", size: .small) {}
                        VESSCapsuleButton(title: "Delete", size: .small, role: .destructive) {}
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

import SwiftUI

/// The one header for sheets: a 44 pt ✕ (or ‹) on the leading side, the
/// centred caps title and an optional trailing action, vertically centred
/// on one 52 pt row under the grabber, 16 pt from the edges. No background
/// at rest; once content scrolls under it, the system bar material with a
/// hairline. Apply with `vessSheetHeader(_:leading:trailing:)` on the
/// sheet's scroll view.
struct VESSSheetHeader: View {
    enum Leading {
        case close(() -> Void)
        case back(() -> Void)
        case none
    }

    static let rowHeight: CGFloat = 52

    let title: LocalizedStringResource
    var leading: Leading = .none
    var isScrolled = false
    var trailing: AnyView?

    var body: some View {
        ZStack {
            Text(title)
                .vessTextStyle(.labelCaps)
                .foregroundStyle(VESSColor.text)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)
                .accessibilityShowsLargeContentViewer { Text(title) }
                // Clear of the buttons on both sides.
                .padding(.horizontal, VESSHitTarget.minimum + VESSSpacing.md)
            HStack(spacing: 0) {
                leadingButton
                Spacer(minLength: 0)
                trailing
            }
        }
        // Like a navigation bar, it stops growing at large text sizes.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .frame(height: Self.rowHeight)
        // The ✕'s circle starts at the content margin, like the content.
        .padding(.horizontal, VESSSpacing.screenInset - (VESSHitTarget.minimum - VESSSize.iconButton) / 2)
        // The grabber's space above the row.
        .padding(.top, VESSSpacing.xs)
        .background {
            if isScrolled {
                Rectangle()
                    .fill(.bar)
                    .ignoresSafeArea(edges: .top)
                    .overlay(alignment: .bottom) { VESSHairline() }
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.15), value: isScrolled)
    }

    @ViewBuilder
    private var leadingButton: some View {
        switch leading {
        case .close(let action):
            VESSSheetCloseButton(action: action)
                .accessibilityIdentifier("sheet.close")
        case .back(let action):
            VESSIconButton(systemImage: "chevron.left", label: "Back", action: action)
                .accessibilityIdentifier("sheet.back")
        case .none:
            Color.clear.frame(width: VESSHitTarget.minimum, height: VESSHitTarget.minimum)
        }
    }
}

extension View {
    /// Puts `VESSSheetHeader` above this scroll view (as a top inset, so
    /// content starts under it and scrolls under it with the material),
    /// and hides the navigation bar it replaces.
    func vessSheetHeader(_ title: LocalizedStringResource, leading: VESSSheetHeader.Leading,
                         trailing: AnyView? = nil) -> some View {
        modifier(VESSSheetHeaderModifier(title: title, leading: leading, trailing: trailing))
    }

    /// Tab roots without a navigation bar: when content scrolls up, the
    /// status bar gets the bar material and a hairline, so text never runs
    /// under the clock unbacked.
    func vessStatusBarBackdrop() -> some View {
        modifier(VESSStatusBarBackdrop())
    }
}

private struct VESSSheetHeaderModifier: ViewModifier {
    let title: LocalizedStringResource
    let leading: VESSSheetHeader.Leading
    let trailing: AnyView?
    @State private var isScrolled = false

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 1 } action: { _, scrolled in
                isScrolled = scrolled
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                VESSSheetHeader(title: title, leading: leading, isScrolled: isScrolled, trailing: trailing)
            }
            .toolbar(.hidden, for: .navigationBar)
    }
}

private struct VESSStatusBarBackdrop: ViewModifier {
    @State private var isScrolled = false

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 1 } action: { _, scrolled in
                isScrolled = scrolled
            }
            .overlay(alignment: .top) {
                GeometryReader { proxy in
                    Rectangle()
                        .fill(.bar)
                        .overlay(alignment: .bottom) { VESSHairline() }
                        .frame(height: proxy.safeAreaInsets.top)
                        .offset(y: -proxy.safeAreaInsets.top)
                        .opacity(isScrolled ? 1 : 0)
                        .animation(.easeOut(duration: 0.15), value: isScrolled)
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
    }
}

/// The one ✕ for sheets: the Add sheet's circle, glyph and weight, a 44 pt
/// target, and it stops growing at accessibility sizes like the header it
/// sits in. In a toolbar, hide the item's shared glass background
/// (`.sharedBackgroundVisibility(.hidden)`) so it isn't drawn twice.
struct VESSSheetCloseButton: View {
    var label: LocalizedStringResource = "Close"
    let action: () -> Void

    var body: some View {
        VESSIconButton(systemImage: "xmark", label: label, action: action)
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

/// A sheet header's trailing text action ("Restore", "Save"): the caps link
/// style in the link accent, centred on the header row with ✕, 44 pt target.
struct VESSSheetHeaderAction: View {
    let title: LocalizedStringResource
    var isDisabled = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .vessTextStyle(.labelCapsLink)
                .foregroundStyle(isDisabled ? VESSColor.tertiaryText : VESSColor.accent)
                .lineLimit(1)
                .frame(minWidth: VESSHitTarget.minimum, minHeight: VESSHitTarget.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
    }
}

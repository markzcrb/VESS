import SwiftUI
import UIKit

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
        /// A sheet without ✕ that needs a leading action instead, such as
        /// the workout summary's delete (its trailing slot holds Share).
        case action(AnyView)
        case none
    }

    static let rowHeight: CGFloat = 52
    /// The whole header: the row and the grabber's space above it.
    static var height: CGFloat { rowHeight + VESSSpacing.xs }

    let title: LocalizedStringResource
    var leading: Leading = .none
    var isScrolled = false
    var trailing: AnyView?
    /// Today's sheets use the centred caps title (`.labelCaps`). Overhaul
    /// proposal (opt-in, no sheet uses it yet): `.titleL`, the Title role
    /// for sheet titles in the design language.
    var titleStyle: VESSTextStyle = .labelCaps
    /// `false` hides the title on screen while something behind the header
    /// carries the page (the paywall's photo); it comes back with the bar
    /// once content scrolls under it. VoiceOver always gets it.
    var showsTitle = true

    /// How far the iPadOS window controls reach into the top-leading corner
    /// (zero on iPhone and wherever the header doesn't touch the corner).
    @State private var cornerInset: CGFloat = 0
    /// The wider of the two sides (a text capsule is wider than ✕): the
    /// title keeps clear of it on both sides, so it stays centred.
    @State private var leadingWidth: CGFloat = VESSHitTarget.minimum
    @State private var trailingWidth: CGFloat = VESSHitTarget.minimum

    var body: some View {
        ZStack {
            Text(title)
                .vessTextStyle(titleStyle)
                // Clear rather than hidden: VoiceOver still finds it.
                .foregroundStyle(showsTitle || isScrolled ? VESSColor.text : .clear)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)
                .accessibilityShowsLargeContentViewer { Text(title) }
                // Clear of the buttons on both sides; it shrinks, then
                // truncates, rather than run under a wide capsule.
                .padding(.horizontal, max(leadingWidth, trailing == nil ? 0 : trailingWidth, VESSHitTarget.minimum) + VESSSpacing.md)
            HStack(spacing: 0) {
                leadingButton
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { if abs($0 - leadingWidth) >= 1 { leadingWidth = $0 } }
                Spacer(minLength: 0)
                trailing
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { if abs($0 - trailingWidth) >= 1 { trailingWidth = $0 } }
            }
            // A full-screen cover reaches the window's corner: ✕ goes right
            // of the window controls instead of under them.
            .padding(.leading, cornerInset)
        }
        // Measured on the row, which the padding above doesn't move: measured
        // on the padded buttons, each new inset changed the next measurement
        // and layout never settled (the app hung under a sheet on iPhone).
        // Only on an iPad: elsewhere the corner inset is a sheet's or the
        // display's rounded corner, not window controls, and stays 0.
        .background {
            if VESSWindowControls.canExist {
                Color.clear.onGeometryChange(for: CGFloat.self) { proxy in
                    if #available(iOS 26, *) { proxy.containerCornerInsets.topLeading.width.rounded() } else { 0 }
                } action: { inset in
                    if abs(inset - cornerInset) >= 1 { cornerInset = inset }
                }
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
        #if DEBUG
        .modifier(VESSHeaderTrace(title: title))
        #endif
    }

    @ViewBuilder
    private var leadingButton: some View {
        switch leading {
        case .close(let action):
            VESSSheetCloseButton(action: action)
                .accessibilityIdentifier("sheet.close")
        case .back(let action):
            VESSIconButton(systemImage: "chevron.left", label: "Back", variant: .glass, action: action)
                .accessibilityIdentifier("sheet.back")
        case .action(let view):
            view
        case .none:
            Color.clear.frame(width: VESSHitTarget.minimum, height: VESSHitTarget.minimum)
        }
    }
}

extension VESSSheetHeader {
    /// The picker sheet's header (`VESSDateSheet`): the title centred in
    /// sentence case and ✕ on the trailing side, nothing leading.
    static func picker(_ title: LocalizedStringResource, onClose: @escaping () -> Void) -> VESSSheetHeader {
        VESSSheetHeader(
            title: title,
            trailing: AnyView(VESSSheetCloseButton(action: onClose).accessibilityIdentifier("sheet.close")),
            titleStyle: .bodyMStrong
        )
    }
}

extension View {
    /// Puts `VESSSheetHeader` above this scroll view (as a top inset, so
    /// content starts under it and scrolls under it with the material),
    /// and hides the navigation bar it replaces.
    func vessSheetHeader(_ title: LocalizedStringResource, leading: VESSSheetHeader.Leading,
                         trailing: AnyView? = nil, titleStyle: VESSTextStyle = .labelCaps,
                         showsTitle: Bool = true) -> some View {
        modifier(VESSSheetHeaderModifier(title: title, leading: leading, trailing: trailing, titleStyle: titleStyle,
                                         showsTitle: showsTitle))
    }

    /// A screen pushed inside a sheet's NavigationStack: the sheet header
    /// with ‹ (back) and, given `onClose`, ✕ (closes the sheet); the system
    /// bar hidden on the destination itself, so it never appears during or
    /// after the push and the header stays where the root's is; and an
    /// opaque background, so the screen under it never shows through.
    /// Apply it to every `navigationDestination` / `NavigationLink`
    /// destination inside a sheet.
    func vessSheetPush(_ title: LocalizedStringResource, onClose: (() -> Void)?,
                       background: Color = VESSColor.background) -> some View {
        modifier(VESSSheetPushModifier(title: title, onClose: onClose, background: background))
    }

    /// For a link in a screen that is shown both in a tab and pushed in a
    /// sheet: the sheet push when `context` (the screen's own
    /// `vessSheetPushContext`) says it's in a sheet, nothing otherwise.
    @ViewBuilder
    func vessSheetPush(_ title: LocalizedStringResource, in context: VESSSheetPushContext?) -> some View {
        if let context {
            vessSheetPush(title, onClose: context.onClose)
        } else {
            self
        }
    }

    /// A screen's trailing action (favourite, info): in the sheet header
    /// when the screen is pushed in a sheet, else in the navigation bar.
    func vessHeaderAccessory<Accessory: View>(@ViewBuilder _ accessory: () -> Accessory) -> some View {
        modifier(VESSHeaderAccessoryModifier(accessory: AnyView(accessory())))
    }

    /// Tab roots without a navigation bar: when content scrolls up, the
    /// status bar gets the bar material and a hairline, so text never runs
    /// under the clock unbacked.
    func vessStatusBarBackdrop() -> some View {
        modifier(VESSStatusBarBackdrop())
    }

    /// A scroll view whose own header sits at the top, with no navigation
    /// bar (Today): on iPadOS 26+ the page starts below the window controls,
    /// still on the margin. A navigation bar already keeps clear of them.
    func vessClearsWindowControls() -> some View {
        modifier(VESSClearsWindowControls())
    }
}

private struct VESSSheetHeaderModifier: ViewModifier {
    let title: LocalizedStringResource
    let leading: VESSSheetHeader.Leading
    let trailing: AnyView?
    let titleStyle: VESSTextStyle
    let showsTitle: Bool
    @State private var isScrolled = false

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 1 } action: { _, scrolled in
                isScrolled = scrolled
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                VESSSheetHeader(title: title, leading: leading, isScrolled: isScrolled, trailing: trailing,
                                titleStyle: titleStyle, showsTitle: showsTitle)
            }
            .toolbar(.hidden, for: .navigationBar)
    }
}

/// What a screen pushed in a sheet knows about it: how to close the sheet.
struct VESSSheetPushContext {
    let onClose: (() -> Void)?
}

extension EnvironmentValues {
    /// Set on screens pushed inside a sheet (`vessSheetPush`), `nil` elsewhere.
    @Entry var vessSheetPushContext: VESSSheetPushContext?

    /// Closes the sheet, for content at the root of the sheet's own
    /// NavigationStack. Set by the view that owns the stack, outside it
    /// (`VESSSheetStack`, `vessClosesSheet(with:)`).
    ///
    /// Use it instead of reading `dismiss` there: on iOS 18 a view inside
    /// the stack sees a changed `dismiss` on every navigation update (any
    /// `DismissAction` handed down through the stack does). A view that
    /// reads it and declares a push (`navigationDestination`) whose
    /// destination captures a closure then rebuilds the destination, which
    /// updates navigation again: a layout pass that never ends, and the app
    /// hangs as soon as the push opens. A reference keeps its identity, so
    /// this one never reads as changed.
    @Entry var vessCloseSheet: VESSSheetCloser?
}

/// The sheet's `dismiss`, behind a reference (see `vessCloseSheet`).
final class VESSSheetCloser {
    fileprivate var dismiss: DismissAction?

    func close() { dismiss?() }
}

extension View {
    /// Gives the content `vessCloseSheet`. Apply it outside the sheet's
    /// NavigationStack, with the `dismiss` read there.
    func vessClosesSheet(with dismiss: DismissAction) -> some View {
        modifier(VESSSheetCloseProvider(dismiss: dismiss))
    }
}

private struct VESSSheetCloseProvider: ViewModifier {
    let dismiss: DismissAction
    @State private var closer = VESSSheetCloser()

    func body(content: Content) -> some View {
        // Kept current without the content seeing a new value.
        closer.dismiss = dismiss
        return content.environment(\.vessCloseSheet, closer)
    }
}

/// A sheet's NavigationStack that gives its content `vessCloseSheet`.
struct VESSSheetStack<Content: View>: View {
    @Environment(\.dismiss) private var dismiss
    @ViewBuilder let content: Content

    var body: some View {
        NavigationStack { content }
            .vessClosesSheet(with: dismiss)
    }
}

private struct VESSHeaderAccessoryKey: PreferenceKey {
    static var defaultValue: AnyView? { nil }
    static func reduce(value: inout AnyView?, nextValue: () -> AnyView?) {
        value = value ?? nextValue()
    }
}

private struct VESSSheetPushModifier: ViewModifier {
    let title: LocalizedStringResource
    let onClose: (() -> Void)?
    let background: Color
    @Environment(\.dismiss) private var dismiss
    @State private var isScrolled = false

    func body(content: Content) -> some View {
        content
            .environment(\.vessSheetPushContext, VESSSheetPushContext(onClose: onClose))
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 1 } action: { _, scrolled in
                isScrolled = scrolled
            }
            // The header's space is reserved at a fixed height (as on the
            // root), and the header is drawn over it with the screen's own
            // trailing action, if it has one.
            .safeAreaInset(edge: .top, spacing: 0) {
                Color.clear.frame(height: VESSSheetHeader.height)
            }
            .overlayPreferenceValue(VESSHeaderAccessoryKey.self, alignment: .top) { accessory in
                VESSSheetHeader(title: title, leading: .back { dismiss() }, isScrolled: isScrolled,
                                trailing: AnyView(trailing(accessory)))
            }
            .background { background.ignoresSafeArea() }
            .toolbar(.hidden, for: .navigationBar)
            // With the bar hidden, UIKit won't start the edge swipe back.
            .background { VESSSwipeBackEnabler().frame(width: 0, height: 0) }
    }

    private func trailing(_ accessory: AnyView?) -> some View {
        HStack(spacing: 0) {
            accessory
            if let onClose {
                VESSSheetCloseButton(action: onClose)
                    .accessibilityIdentifier("sheet.close")
            }
        }
    }
}

/// Keeps the edge swipe back working on a stack whose navigation bar is
/// hidden: UIKit's interactive pop gesture won't begin without a visible
/// bar, so it gets a delegate that lets it begin whenever there's a screen
/// to go back to.
private struct VESSSwipeBackEnabler: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { Controller() }
    func updateUIViewController(_ controller: Controller, context: Context) {}

    final class Controller: UIViewController {
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard let navigation = navigationController, let gesture = navigation.interactivePopGestureRecognizer else { return }
            PopGestureDelegate.shared.navigation = navigation
            gesture.delegate = PopGestureDelegate.shared
            gesture.isEnabled = true
        }
    }

    final class PopGestureDelegate: NSObject, UIGestureRecognizerDelegate {
        static let shared = PopGestureDelegate()
        weak var navigation: UINavigationController?

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            (navigation?.viewControllers.count ?? 0) > 1
        }
    }
}

private struct VESSHeaderAccessoryModifier: ViewModifier {
    let accessory: AnyView
    @Environment(\.vessSheetPushContext) private var sheetPush

    func body(content: Content) -> some View {
        if sheetPush != nil {
            content.preference(key: VESSHeaderAccessoryKey.self, value: accessory)
        } else {
            content.toolbar {
                ToolbarItem(placement: .topBarTrailing) { accessory }
            }
        }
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

private struct VESSClearsWindowControls: ViewModifier {
    /// How far the window controls reach down into the top-leading corner
    /// (zero on iPhone).
    @State private var cornerInset: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .safeAreaPadding(.top, cornerInset)
            // Measured outside the padded content, so the inset can't feed
            // back into its own measurement (see `VESSSheetHeader`).
            .background {
                if VESSWindowControls.canExist {
                    Color.clear.onGeometryChange(for: CGFloat.self) { proxy in
                        if #available(iOS 26, *) { proxy.containerCornerInsets.topLeading.height.rounded() } else { 0 }
                    } action: { inset in
                        if abs(inset - cornerInset) >= 1 { cornerInset = inset }
                    }
                }
            }
    }
}

/// Whether iPadOS window controls can be on screen: only on an iPad. UMEVA
/// is an iPhone app, so on an iPad it runs in compatibility mode, where the
/// idiom may read as phone; the device model still says iPad.
private enum VESSWindowControls {
    static let canExist = UIDevice.current.userInterfaceIdiom == .pad
        || UIDevice.current.model.hasPrefix("iPad")
}

/// The one ✕ for sheets: a glass circle (material below iOS 26, like the
/// system back button on pushed screens), the Add sheet's glyph and weight, a 44 pt
/// target, and it stops growing at accessibility sizes like the header it
/// sits in. In a toolbar, hide the item's shared glass background
/// (`.vessSharedBackgroundHidden()`) so it isn't drawn twice.
struct VESSSheetCloseButton: View {
    var label: LocalizedStringResource = "Close"
    let action: () -> Void

    var body: some View {
        VESSIconButton(systemImage: "xmark", label: label, variant: .glass, action: action)
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

/// A sheet header's text action ("Restore", "Share", "Save"): the text
/// capsule on the ✕'s surface (`VESSCapsuleButton`), centred on the header
/// row with ✕, 44 pt target.
struct VESSSheetHeaderAction: View {
    let title: LocalizedStringResource
    var isDisabled = false
    let action: () -> Void

    var body: some View {
        VESSCapsuleButton(title: title, action: action)
            .disabled(isDisabled)
    }
}

#if DEBUG
/// Every header state: ✕, ‹, a leading action and none; at rest and
/// scrolled; today's caps title and the Title-style proposal.
private struct VESSSheetHeaderStates: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: VESSSpacing.md) {
                ForEach([VESSTextStyle.labelCaps, .titleL], id: \.self) { style in
                    Text(verbatim: style == .labelCaps ? "Current · caps title" : "Proposed · Title")
                        .vessTextStyle(.labelCaps)
                        .foregroundStyle(VESSColor.secondaryText)
                        .padding(.horizontal, VESSSpacing.screenInset)
                    VESSSheetHeader(title: "Add", leading: .close {}, titleStyle: style)
                    VESSSheetHeader(title: "Strength", leading: .back {}, isScrolled: true,
                                    trailing: AnyView(VESSSheetHeaderAction(title: "Save") {}), titleStyle: style)
                    VESSSheetHeader(title: "Strength", leading: .action(AnyView(VESSIconButton(systemImage: "trash", label: "Delete") {})),
                                    trailing: AnyView(VESSSheetHeaderAction(title: "Save", isDisabled: true) {}), titleStyle: style)
                    VESSSheetHeader(title: "Add", titleStyle: style)
                }
            }
        }
        .background(VESSColor.background)
    }
}

#Preview("Sheet header · Dark") {
    VESSSheetHeaderStates().preferredColorScheme(.dark)
}

#Preview("Sheet header · Light") {
    VESSSheetHeaderStates().preferredColorScheme(.light)
}

#Preview("Sheet header · AX5") {
    VESSSheetHeaderStates()
        .dynamicTypeSize(.accessibility5)
        .preferredColorScheme(.dark)
}
#endif

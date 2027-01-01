import SwiftUI

/// Standard scrolling screen container: VESS background, screen insets,
/// consistent section spacing and a native large navigation title.
///
/// Place inside a `NavigationStack`.
struct VESSScreen<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: VESSSpacing.section) {
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, VESSSpacing.screenInset)
            .padding(.top, VESSSpacing.xs)
            .padding(.bottom, VESSSpacing.huge)
        }
        .background(VESSColor.background)
        .navigationTitle(title)
    }
}

/// A section heading: TRACKED CAPS title, then an optional trailing
/// detail or action ("Diary ›"). With `titleAction` the title itself is a
/// link ("HYDRATION ›") to the section's own screen.
struct VESSSectionHeader: View {
    let title: LocalizedStringResource
    var detail: Text?
    var actionTitle: LocalizedStringResource?
    /// Before `action` on purpose: a trailing closure must still bind to
    /// `action` (Swift 5 matches it to the last closure parameter).
    var titleAction: (() -> Void)?
    var action: (() -> Void)?
    /// Primary ink and a heavier weight, for a screen's lead section
    /// (You's My statistics). Opt-in; other headers stay secondary.
    var isProminent = false
    /// A country's flag after the title ("Better swaps · Czechia").
    var flagCode: String? = nil
    /// A control of its own in the action's place, such as a sort `Menu`
    /// or a "See all" `NavigationLink` (label: `VESSHeaderActionLabel`).
    /// Set through `init(title:trailing:)`; it stacks under the title at
    /// accessibility sizes and takes the header's inset, as the action does.
    var trailing: AnyView? = nil
    /// Text that isn't in the catalog (a recipe or meal name), shown as is
    /// in place of `title`. Set through `init(verbatim:)`.
    var verbatimTitle: String? = nil

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// Over card rows: sentence case, bold, primary ink, inset past the
    /// cards' edge (`settings-rows.png`).
    @Environment(\.vessRowStyle) private var rowStyle
    @Environment(\.vessSentenceCaseHeaders) private var sentenceCaseHeaders

    var body: some View {
        // At accessibility sizes the action goes under the title, so neither
        // breaks mid-word.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline))

        layout {
            if let titleAction {
                Button(action: titleAction) {
                    HStack(spacing: 2) {
                        titleText
                            .vessTextStyle(isCardHeader ? .sectionHeader : .labelCaps)
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(VESSColor.tertiaryText)
                            .accessibilityHidden(true)
                    }
                    .foregroundStyle(isCardHeader ? VESSColor.text : VESSColor.secondaryText)
                    .frame(minHeight: VESSHitTarget.minimum, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(.isHeader)
            } else if isCardHeader {
                flagged(titleText
                    .vessTextStyle(.sectionHeader)
                    .foregroundStyle(VESSColor.text)
                    .accessibilityAddTraits(.isHeader))
            } else {
                flagged(titleText
                    .vessTextStyle(isProminent ? .labelCapsStrong : .labelCaps)
                    .foregroundStyle(isProminent ? VESSColor.text : VESSColor.secondaryText)
                    .accessibilityAddTraits(.isHeader))
            }

            if !dynamicTypeSize.isAccessibilitySize {
                Spacer(minLength: VESSSpacing.md)
            }

            if let trailing {
                trailing
            } else if let actionTitle, let action {
                Button(action: action) {
                    VESSHeaderActionLabel(title: actionTitle)
                }
                .buttonStyle(.plain)
            } else if let detail {
                detail
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
            }
        }
        // Inset past the cards' edge over card rows; flush over hairline
        // tables, which start at the margin.
        .padding(.horizontal, rowStyle == .cards ? VESSRowCard.headerInset : 0)
    }

    private var isCardHeader: Bool { rowStyle == .cards || sentenceCaseHeaders }

    private var titleText: Text {
        verbatimTitle.map { Text(verbatim: $0) } ?? Text(title)
    }

    /// The title, with the flag after it when there is one. The title's
    /// baseline still lines up with the action's.
    @ViewBuilder
    private func flagged(_ title: some View) -> some View {
        if let flagCode {
            HStack(spacing: VESSSpacing.xs) {
                title
                VESSFlag(code: flagCode)
            }
        } else {
            title
        }
    }
}

extension VESSSectionHeader {
    /// A header with its own trailing control (a `Menu` or `NavigationLink`).
    init(title: LocalizedStringResource, @ViewBuilder trailing: () -> some View) {
        self.init(title: title)
        self.trailing = AnyView(trailing())
    }

    /// A header whose title isn't in the catalog (a recipe or meal name).
    init(verbatim title: String) {
        self.init(title: LocalizedStringResource(stringLiteral: title))
        self.verbatimTitle = title
    }
}

/// "See all ›": a section header's action, secondary ink, a 44 pt target.
/// The label for a header's own `Menu` or `NavigationLink` too.
struct VESSHeaderActionLabel: View {
    let title: LocalizedStringResource

    var body: some View {
        HStack(spacing: 2) {
            Text(title)
                .vessTextStyle(.bodyS)
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(VESSColor.tertiaryText)
                .accessibilityHidden(true)
        }
        .foregroundStyle(VESSColor.secondaryText)
        .frame(minWidth: VESSHitTarget.minimum, minHeight: VESSHitTarget.minimum, alignment: .trailing)
        .contentShape(Rectangle())
    }
}

/// A compact add action for section headers, such as adding to a meal.
/// The glyph sits on a small raised disc inside a full 44 pt hit area.
struct VESSHeaderAddButton: View {
    let label: LocalizedStringResource
    let action: () -> Void

    @ScaledMetric(relativeTo: .body) private var discSize: CGFloat = 30

    var body: some View {
        Button(action: action) {
            Image(systemName: "plus")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(VESSColor.text)
                .frame(width: discSize, height: discSize)
                .background(VESSColor.fill, in: Circle())
                .overlay(Circle().strokeBorder(VESSColor.divider))
                .frame(minWidth: VESSHitTarget.minimum, minHeight: VESSHitTarget.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
    }
}

/// A section: header plus content with the standard 12 pt gap.
struct VESSSection<Content: View>: View {
    let header: VESSSectionHeader
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            header
            content
        }
    }
}

extension View {
    /// Detail-screen navigation: a centred TRACKED CAPS title with an optional
    /// caption below it, and a transparent bar. `showsTitle: false` hides the
    /// centred title (You at rest) while `navigationTitle` still names the
    /// screen for back buttons.
    func vessDetailTitle(_ title: LocalizedStringResource, subtitle: Text? = nil, showsTitle: Bool = true) -> some View {
        modifier(VESSDetailTitle(title: title, subtitle: subtitle, showsTitle: showsTitle))
    }

    fileprivate func detailTitleBar(_ title: LocalizedStringResource, subtitle: Text?, showsTitle: Bool,
                                band: VESSSectionGradient?) -> some View {
        navigationBarTitleDisplayMode(.inline)
            .navigationTitle(Text(title))
            // Content scrolling under the bar gets a solid edge, never a ghost.
            .vessScrollEdgeEffect(.hard, for: .top)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    VESSDetailTitleLabel(title: title, subtitle: subtitle, band: band)
                    // Like system nav titles: it stops growing, so the bar's
                    // buttons never squeeze it away; long-press shows it large.
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .fixedSize(horizontal: true, vertical: false)
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)
                    .modifier(TitleLargeContentViewer(title: title, isEnabled: showsTitle))
                    .opacity(showsTitle ? 1 : 0)
                    .accessibilityHidden(!showsTitle)
                }
            }
    }

    /// `vessDetailTitle` for a screen shown on its own; nothing when it's
    /// embedded in the Add sheet (21), whose nav bar keeps "ADD" and the X.
    @ViewBuilder
    func vessStandaloneTitle(_ title: LocalizedStringResource, embedded: Bool, hidesTabBar: Bool = true) -> some View {
        if embedded {
            self
        } else if hidesTabBar {
            vessDetailTitle(title).vessHidesTabBar()
        } else {
            vessDetailTitle(title)
        }
    }

    /// Tab roots: content scrolling under the glass tab bar fades into the
    /// canvas, so the bar's mirrored lensing never makes labels hard to read.
    func vessTabBarFade() -> some View {
        vessScrollEdgeEffect(.soft, for: .bottom)
            .overlay(alignment: .bottom) {
                LinearGradient(colors: [VESSColor.background.opacity(0), VESSColor.background], startPoint: .top, endPoint: .bottom)
                    .frame(height: VESSSize.tabBarFade)
                    .ignoresSafeArea(edges: .bottom)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
    }

    /// The screen background: the canvas, with the section's gradient
    /// (`VESSSectionGradient`) fading out at the top; the brand band unless
    /// the screen belongs to a section.
    ///
    /// Content is clipped at the top of the safe area, so text scrolled up
    /// never shows through behind the navigation bar's buttons; it still
    /// runs under the tab bar, and the gradient runs under both bars.
    /// Pass `clipsUnderBar: false` to let content run under the bar and use
    /// the system's soft scroll-edge effect instead of a hard edge.
    ///
    /// Inside the Add sheet it draws nothing: the sheet has one background.
    func vessScreenBackground(_ gradient: VESSSectionGradient = .brand, clipsUnderBar: Bool = true) -> some View {
        modifier(VESSScreenBackground(gradient: gradient, clipsUnderBar: clipsUnderBar))
    }

    /// Content stops at the bottom of the nav bar and fades in over 24 pt
    /// there, so nothing (even at AX5) sits under the title or its buttons.
    func vessFadeUnderNavBar() -> some View {
        mask {
            VStack(spacing: 0) {
                LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                    .frame(height: VESSSpacing.xl)
                Rectangle()
            }
            .ignoresSafeArea(edges: .bottom)
        }
    }

    /// A scroll view that ends above docked buttons fades out over the
    /// last `VESSDock.scrollFade` (24 pt) instead of a hard edge. A mask, so
    /// it works over any background, the brand gradient included.
    func vessFadeAboveDock() -> some View {
        mask {
            VStack(spacing: 0) {
                Rectangle()
                LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: VESSDock.scrollFade)
            }
            .ignoresSafeArea(edges: .top)
        }
    }

    /// The gap above a screen's first content: `standalone` on its own, the
    /// same 24 pt under the carousel's hairline for every Add sheet type.
    func vessContentTop(_ standalone: CGFloat) -> some View {
        modifier(VESSContentTop(standalone: standalone))
    }
}

/// Pushes a value on the enclosing stack's path, for screens that open
/// another from an action rather than a `NavigationLink`. Stacks with a
/// path provide it; without one it's `nil`.
struct VESSPushAction {
    let push: (any Hashable) -> Void

    init(_ push: @escaping (any Hashable) -> Void) {
        self.push = push
    }

    func callAsFunction(_ value: some Hashable) {
        push(value)
    }
}

extension EnvironmentValues {
    /// True for content shown inside the Add sheet (21), which brings its own
    /// background, title and top gap, so the content draws none of them.
    @Entry var vessInAddSheet = false
    @Entry var vessPush: VESSPushAction?
}

/// The band `vessScreenBackground` draws under this view, passed up, so a
/// toolbar declared outside it can still know it.
struct VESSScreenBandPreference: PreferenceKey {
    static let defaultValue: VESSSectionGradient? = nil
    static func reduce(value: inout VESSSectionGradient?, nextValue: () -> VESSSectionGradient?) {
        value = value ?? nextValue()
    }
}

/// `vessDetailTitle`, with the band read from below (the preference).
private struct VESSDetailTitle: ViewModifier {
    let title: LocalizedStringResource
    let subtitle: Text?
    let showsTitle: Bool
    @State private var band: VESSSectionGradient?

    func body(content: Content) -> some View {
        content
            .detailTitleBar(title, subtitle: subtitle, showsTitle: showsTitle, band: band)
            .onPreferenceChange(VESSScreenBandPreference.self) { band = $0 }
    }
}

/// The centred title and caption. The bar sits on the band's strong part,
/// so in Light on a band the caption is `text`, as in `vessOnBand()`;
/// chosen here because the toolbar's UIKit host doesn't pass the on-band
/// trait to its colours. The band comes from below (the preference) or,
/// with the background applied outside the title, from the environment.
private struct VESSDetailTitleLabel: View {
    let title: LocalizedStringResource
    let subtitle: Text?
    let band: VESSSectionGradient?
    @Environment(\.vessScreenBand) private var outerBand
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let isOnBand = (band ?? outerBand) != .plain && colorScheme == .light
        VStack(spacing: 2) {
            Text(title)
                .vessTextStyle(.labelCaps)
                .foregroundStyle(VESSColor.text)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            subtitle?
                .vessTextStyle(.caption)
                .foregroundStyle(isOnBand ? VESSColor.text : VESSColor.secondaryText)
                .lineLimit(1)
        }
    }
}

/// Long-press shows the nav title large, only while the title is shown.
private struct TitleLargeContentViewer: ViewModifier {
    let title: LocalizedStringResource
    let isEnabled: Bool

    func body(content: Content) -> some View {
        if isEnabled {
            content.accessibilityShowsLargeContentViewer { Text(title) }
        } else {
            content
        }
    }
}

private struct VESSScreenBackground: ViewModifier {
    let gradient: VESSSectionGradient
    let clipsUnderBar: Bool
    @Environment(\.vessInAddSheet) private var inAddSheet

    func body(content: Content) -> some View {
        // What `vessOnBand()` blocks and hero rings read: no band in the
        // Add sheet, which has one plain canvas.
        screen(content)
            .environment(\.vessScreenBand, inAddSheet ? .plain : gradient)
            // Up to `vessDetailTitle` too, whichever modifier comes first:
            // its toolbar doesn't see an environment set inside it.
            .preference(key: VESSScreenBandPreference.self, value: inAddSheet ? .plain : gradient)
    }

    @ViewBuilder
    private func screen(_ content: Content) -> some View {
        if inAddSheet {
            // The Add sheet's one canvas, opaque and to the edges, so a
            // screen pushed in the sheet never shows the one under it
            // during the push or the back swipe.
            content.background { VESSColor.background.ignoresSafeArea() }
        } else if clipsUnderBar {
            content
                .mask {
                    Rectangle().ignoresSafeArea(edges: .bottom)
                }
                .modifier(VESSScreenAtmosphere(gradient: gradient))
        } else {
            content.modifier(VESSScreenAtmosphere(gradient: gradient))
        }
    }
}

private struct VESSContentTop: ViewModifier {
    let standalone: CGFloat
    @Environment(\.vessInAddSheet) private var inAddSheet

    func body(content: Content) -> some View {
        content.padding(.top, inAddSheet ? VESSSpacing.xl : standalone)
    }
}

/// The canvas with the section's gradient at the top.
private struct VESSScreenAtmosphere: ViewModifier {
    let gradient: VESSSectionGradient

    func body(content: Content) -> some View {
        content.background(alignment: .top) {
            ZStack(alignment: .top) {
                VESSColor.background
                if gradient != .plain {
                    VESSSectionGradientBand(gradient: gradient)
                }
            }
            .ignoresSafeArea()
        }
    }
}

extension EnvironmentValues {
    /// Goes up by one each time the current tab is selected again.
    @Entry var vessTabReselect = 0
}

extension View {
    /// A tab root's scroll view: back to the top when its tab is selected
    /// again (at once with Reduce Motion).
    func vessScrollsToTopOnReselect() -> some View {
        modifier(VESSScrollToTopOnReselect())
    }
}

private struct VESSScrollToTopOnReselect: ViewModifier {
    @Environment(\.vessTabReselect) private var reselect
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var position = ScrollPosition(edge: .top)

    func body(content: Content) -> some View {
        content
            .scrollPosition($position)
            .onChange(of: reselect) {
                withAnimation(reduceMotion ? nil : .smooth(duration: 0.35)) { position.scrollTo(edge: .top) }
            }
    }
}

/// The (i) button in a nav bar: a 44 pt target around the symbol.
struct VESSToolbarInfoButton: View {
    let label: LocalizedStringResource
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "info.circle")
                .frame(width: VESSHitTarget.minimum, height: VESSHitTarget.minimum)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(Text(label))
    }
}

// MARK: - iOS 26 bar and scroll-edge modifiers, no-ops before

/// The scroll-edge styles the app uses (`ScrollEdgeEffectStyle` exists from iOS 26).
enum VESSScrollEdge {
    case soft, hard
}

extension View {
    /// `scrollEdgeEffectStyle` on iOS 26 and later; before, the system draws
    /// no scroll-edge effect, so there's nothing to change.
    @ViewBuilder
    func vessScrollEdgeEffect(_ style: VESSScrollEdge, for edges: Edge.Set) -> some View {
        if #available(iOS 26.0, *) {
            scrollEdgeEffectStyle(style == .soft ? .soft : .hard, for: edges)
        } else {
            self
        }
    }

    /// `scrollEdgeEffectHidden(true, for:)` on iOS 26 and later; nothing before.
    @ViewBuilder
    func vessScrollEdgeEffectHidden(for edges: Edge.Set) -> some View {
        if #available(iOS 26.0, *) {
            scrollEdgeEffectHidden(true, for: edges)
        } else {
            self
        }
    }
}

extension ToolbarContent {
    /// No shared glass behind this item (it draws its own circle), on iOS 26
    /// and later; before, toolbar items have no shared background.
    @ToolbarContentBuilder
    func vessSharedBackgroundHidden() -> some ToolbarContent {
        if #available(iOS 26.0, *) {
            sharedBackgroundVisibility(.hidden)
        } else {
            self
        }
    }
}

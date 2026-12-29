import SwiftUI

/// The brand screens' plain background: pearl in Light and graphite in
/// Dark (B01–B03, onboarding), or graphite always (B04). No image.
struct BrandBackground: View {
    var color = VESSColor.launchBackground

    var body: some View {
        color.ignoresSafeArea()
    }
}

/// Text-only action under a brand screen's primary button ("I already use
/// UMEVA", "Done"): text colour, 44 pt tall, full width.
struct BrandTextButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .vessTextStyle(.bodyMStrong)
            .foregroundStyle(VESSColor.text)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: VESSHitTarget.minimum)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

extension ButtonStyle where Self == BrandTextButtonStyle {
    static var brandText: BrandTextButtonStyle { BrandTextButtonStyle() }
}

/// A brand screen's layout: fills the screen as designed, and scrolls at
/// large text sizes instead of truncating, so the buttons stay reachable.
/// At accessibility sizes `pinned` (the primary button) stays at the
/// bottom below the scrolling page, which fades out above it; the rest
/// scrolls (see `brandActionSlot`). At other sizes `pinned` isn't shown.
struct BrandScreenLayout<Top: View, Bottom: View, Pinned: View>: View {
    @ViewBuilder var top: Top
    @ViewBuilder var bottom: Bottom
    @ViewBuilder var pinned: Pinned

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize, Pinned.self != EmptyView.self {
            VStack(spacing: 0) {
                page.vessFadeAboveDock()
                pinned
                    .padding(.horizontal, VESSSpacing.screenInset)
                    .padding(.top, VESSSpacing.sm)
                    .padding(.bottom, VESSSpacing.md)
            }
        } else {
            page
        }
    }

    private var page: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    top
                    Spacer(minLength: VESSSpacing.xl)
                    bottom
                }
                .padding(.horizontal, VESSSpacing.screenInset)
                .padding(.bottom, VESSSpacing.md)
                .frame(minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}

extension BrandScreenLayout where Pinned == EmptyView {
    init(@ViewBuilder top: () -> Top, @ViewBuilder bottom: () -> Bottom) {
        self.init(top: top, bottom: bottom, pinned: { EmptyView() })
    }
}

extension View {
    /// Onboarding's rule for its buttons at accessibility sizes: only the
    /// primary stays pinned to the bottom, and a secondary action ("I
    /// already use UMEVA", "Skip") scrolls with the content. At other sizes
    /// the layout stays as designed. An action that moves is placed in both
    /// spots: `accessibility: true` on the copy for accessibility sizes,
    /// `false` on the other; each shows only at its sizes.
    func brandActionSlot(accessibility: Bool) -> some View {
        modifier(BrandActionSlot(accessibility: accessibility))
    }
}

private struct BrandActionSlot: ViewModifier {
    let accessibility: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        if dynamicTypeSize.isAccessibilitySize == accessibility {
            content
        }
    }
}

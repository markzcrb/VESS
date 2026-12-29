import SwiftUI

/// B02, the first screen, shown only before onboarding: the brand
/// gradient (`VESSBrandGradient`), the wordmark exactly where the launch screen and B01 have it
/// (192 pt, centred in the whole screen), one editorial line, Get started
/// (onboarding) and "I already use UMEVA" (sign in first), and the Terms
/// and Privacy Policy links. Where the content would reach the wordmark
/// (small screens, large text), the wordmark moves to the top and the page
/// scrolls.
struct WelcomeView: View {
    let onStart: () -> Void
    let onSignIn: () -> Void

    @State private var contentHeight: CGFloat = 0
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        GeometryReader { screen in
            let wordmarkHeight = LaunchSplash.wordmarkWidth * UMEVAWordmarkShape.viewBox.height / UMEVAWordmarkShape.viewBox.width
            // The launch screen's centre, in this view's (safe-area) space.
            let centreY = (screen.size.height + screen.safeAreaInsets.top + screen.safeAreaInsets.bottom) / 2 - screen.safeAreaInsets.top
            // At accessibility sizes always the scrolling layout, with Get
            // started pinned below it.
            let fits = !dynamicTypeSize.isAccessibilitySize
                && screen.size.height - contentHeight - (centreY + wordmarkHeight / 2) >= VESSSpacing.xl
            if fits {
                ZStack(alignment: .bottom) {
                    UMEVAWordmark(width: LaunchSplash.wordmarkWidth)
                        .foregroundStyle(wordmarkColor)
                        .position(x: screen.size.width / 2, y: centreY)
                    content
                        .padding(.horizontal, VESSSpacing.screenInset)
                        .padding(.bottom, VESSSpacing.md)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
                }
                // Known once the content has been measured.
                .preference(key: WelcomeWordmarkCentredKey.self, value: contentHeight > 0 ? true : nil)
            } else {
                BrandScreenLayout {
                    UMEVAWordmark(width: UMEVAWordmark.headerWidth)
                        .foregroundStyle(wordmarkColor)
                        .padding(.top, VESSSpacing.xxl)
                } bottom: {
                    content
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
                } pinned: {
                    startButton
                }
                .preference(key: WelcomeWordmarkCentredKey.self, value: false)
            }
        }
        // At accessibility sizes the text fills the screen and scrolls: the
        // blobs stay in the band at the top.
        .background {
            VESSBrandGradient(placement: dynamicTypeSize.isAccessibilitySize ? .topBand : .welcome)
                .ignoresSafeArea()
        }
    }

    /// The launch screen's and B01's wordmark colour, so the handoff from
    /// B01 doesn't shift tone.
    private var wordmarkColor: Color {
        colorScheme == .dark ? VESSColor.brandPearl : VESSColor.brandInk
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xl) {
            VStack(alignment: .leading, spacing: VESSSpacing.sm) {
                Text("Your body, in balance.")
                    .vessTextStyle(.editorialL)
                    .foregroundStyle(VESSColor.text)
                    .accessibilityAddTraits(.isHeader)
                Text("Food, drinks, sleep and recovery in one calm place. Your log stays on this iPhone.")
                    .vessTextStyle(.bodyM)
                    .foregroundStyle(VESSColor.secondaryText)
            }
            .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: VESSSpacing.xs) {
                // Pinned instead at accessibility sizes.
                startButton
                    .brandActionSlot(accessibility: false)
                Button("I already use UMEVA", action: onSignIn)
                    .buttonStyle(.brandText)
                    .accessibilityIdentifier("onboarding.signIn")
            }

            // Secondary, not tertiary: tertiary is under 4.5:1 on the gradient.
            Text(legalCaption)
                .vessTextStyle(.caption)
                .foregroundStyle(VESSColor.secondaryText)
                .tint(VESSColor.secondaryText)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var startButton: some View {
        Button("Get started", action: onStart)
            .buttonStyle(.vessPrimary)
            .accessibilityIdentifier("onboarding.getStarted")
    }

    /// The sentence with its two links, which come from `LegalLinks`.
    private var legalCaption: AttributedString {
        var caption = AttributedString(localized: "By continuing you agree to the [Terms of Use](umeva:terms) and [Privacy Policy](umeva:privacy).")
        for run in caption.runs {
            guard let link = run.link else { continue }
            caption[run.range].link = link.absoluteString == "umeva:terms" ? LegalLinks.terms : LegalLinks.privacyPolicy
            caption[run.range].underlineStyle = .single
        }
        return caption
    }
}

#Preview("B02 Light") {
    WelcomeView(onStart: {}, onSignIn: {})
        .preferredColorScheme(.light)
}

#Preview("B02 Dark") {
    WelcomeView(onStart: {}, onSignIn: {})
        .preferredColorScheme(.dark)
}

/// Where B02 put its wordmark, for B01's exit: on the launch screen's pixels
/// (`true`), at the top (`false`, small screens and large text), or not
/// measured yet (`nil`).
struct WelcomeWordmarkCentredKey: PreferenceKey {
    static var defaultValue: Bool? { nil }
    static func reduce(value: inout Bool?, nextValue: () -> Bool?) {
        value = nextValue() ?? value
    }
}

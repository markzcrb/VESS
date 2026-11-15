import SwiftUI
import UIKit

/// B01: the first frame after the launch screen, the same as it: the plain
/// launch colour with the wordmark at the launch image's place and size
/// (centred in the whole screen, 192 pt wide), as vector strokes, so the
/// handoff doesn't jump. B02 puts its wordmark in the same place.
///
/// As `undrawProgress` goes from 0 to 1 (animated by the caller with
/// `VESSMotion.splashUndrawProgress`), the letters retract right to left,
/// Λ first and U last (`splashLetterStagger` apart).
struct LaunchSplash: View {
    /// Width of the wordmark in `LaunchWordmark` (asset catalog); keep the
    /// two equal. That image is this wordmark rendered unclipped (its miter
    /// tips and slanted butt ends reach past the 592 × 100 box), centred on
    /// a 200 × 42 pt canvas, so its centre is the wordmark's centre.
    static let wordmarkWidth: CGFloat = 192

    var undrawProgress: CGFloat = 0
    /// The launch colour only (before B02, the wordmark stays opaque).
    var backgroundOpacity: Double = 1

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let scheme = systemColorScheme ?? colorScheme
        VESSColor.launchBackground
            .opacity(backgroundOpacity)
            .overlay {
                UndrawingWordmark(progress: undrawProgress)
                    .frame(width: Self.wordmarkWidth,
                           height: Self.wordmarkWidth * UMEVAWordmarkShape.viewBox.height / UMEVAWordmarkShape.viewBox.width)
                    .foregroundStyle(scheme == .dark ? VESSColor.brandPearl : VESSColor.brandInk)
            }
            .ignoresSafeArea()
            .environment(\.colorScheme, scheme)
            .accessibilityHidden(true)
    }

    /// The launch screen follows the system appearance, not the app's
    /// Appearance setting (`preferredColorScheme` only overrides the window),
    /// so B01 does too; otherwise Dark (the default) over a Light system
    /// would flash from pearl to graphite at the handoff. (Previews may show
    /// the canvas's appearance whatever `preferredColorScheme` they set.)
    private var systemColorScheme: ColorScheme? {
        let scene = UIApplication.shared.connectedScenes.lazy.compactMap { $0 as? UIWindowScene }.first
        switch scene?.screen.traitCollection.userInterfaceStyle {
        case .dark: return .dark
        case .light: return .light
        default: return nil
        }
    }
}

/// The wordmark with each letter drawn to where `progress` (0…1 of
/// `VESSMotion.splashUndraw`) has retracted it. One animatable value for all
/// five letters keeps them in step with the caller's single animation.
private struct UndrawingWordmark: Shape {
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let count = UMEVAWordmarkShape.letters.count
        let elapsed = progress * VESSMotion.splashUndraw
        for index in 0..<count {
            // The last letter (Λ) goes first, the first (U) last.
            let start = Double(count - 1 - index) * VESSMotion.splashLetterStagger
            let local = min(max((elapsed - start) / VESSMotion.splashLetterDuration, 0), 1)
            let end = 1 - VESSMotion.splashLetterCurve.value(at: local)
            path.addPath(UMEVAWordmarkShape.letter(index, drawnTo: end, in: rect))
        }
        return path
    }
}

#Preview("B01 Light") {
    LaunchSplash().preferredColorScheme(.light)
}

#Preview("B01 Dark") {
    LaunchSplash().preferredColorScheme(.dark)
}

#Preview("B01 un-draw") {
    @Previewable @State var progress: CGFloat = 0
    LaunchSplash(undrawProgress: progress)
        .preferredColorScheme(.dark)
        .onTapGesture {
            withAnimation(VESSMotion.splashUndrawProgress) { progress = progress == 0 ? 1 : 0 }
        }
}

import SwiftUI

/// The soft gradient at the top of a screen (Wave 9, 2026-12-31, Mark): a
/// section's hue as one round, off-centre blob with fine grain
/// (`Redesign/References/gradients/`), or the brand's coral and cyan on
/// every other screen. It fades into `VESSColor.background` at the bottom
/// and the sides, so it has no edge. Drawn by `vessScreenBackground`; static
/// and decorative, so it ignores touches and VoiceOver and moves no layout.
///
/// Section hues are a palette addition, not metric hues: rings, bars and
/// charts keep `VESSMetricKind.tint`.
enum VESSSectionGradient {
    /// Every screen without a section of its own, Today and the tab roots
    /// included: the brand mesh (`VESSBrandGradient`, top band layout).
    case brand
    /// No gradient: the plain canvas, for a screen whose top is a photo
    /// (a recipe's hero), where a band would only show below the photo.
    case plain
    case sleep, heart, stress, steps, workout, hydration, caffeine, alcohol, sober, cycle, energy

    /// The band's height from the top of the screen (status bar included).
    /// The blob is faded out before it ends.
    static let height: CGFloat = 480

    /// The section's hue: Mark's colour in Light, the same at 55 % in Dark.
    fileprivate var hue: Color? {
        switch self {
        case .brand, .plain: nil
        case .sleep: VESSColor.sectionSleep
        case .heart: VESSColor.sectionHeart
        case .stress: VESSColor.sectionStress
        case .steps: VESSColor.sectionSteps
        case .workout: VESSColor.sectionWorkout
        case .hydration: VESSColor.sectionHydration
        case .caffeine: VESSColor.sectionCaffeine
        case .alcohol: VESSColor.sectionAlcohol
        case .sober: VESSColor.sectionSober
        case .cycle: VESSColor.sectionCycle
        case .energy: VESSColor.sectionEnergy
        }
    }

    /// The blob's opacity at its centre, its strongest point. Capped at 0.85
    /// so the field still reads as a soft tint, and lowered where `text`
    /// (#141514 Light, #EDEEEA Dark) on the hue over the canvas (#F6F6F3,
    /// #0B0C0D) would drop below 4.5:1. Contrast at the centre (the nav
    /// title and header buttons sit on a paler part, about 0.85 of it):
    ///
    /// | Section   | Light α | centre | Dark α | centre |
    /// |-----------|---------|--------|--------|--------|
    /// | sleep     | 0.68    | 4.68:1 | 0.85   | 12.2:1 |
    /// | heart     | 0.75    | 4.60:1 | 0.85   | 11.2:1 |
    /// | stress    | 0.62    | 4.70:1 | 0.85   | 13.7:1 |
    /// | steps     | 0.85    | 7.30:1 | 0.85   |  7.8:1 |
    /// | workout   | 0.67    | 4.64:1 | 0.85   | 13.5:1 |
    /// | hydration | 0.85    | 7.74:1 | 0.85   |  7.5:1 |
    /// | caffeine  | 0.85    | 13.8:1 | 0.85   | 4.76:1 |
    /// | alcohol   | 0.57    | 4.65:1 | 0.85   | 14.8:1 |
    /// | sober     | 0.85    | 15.6:1 | 0.80   | 4.66:1 |
    /// | cycle     | 0.85    | 5.47:1 | 0.85   |  9.3:1 |
    /// | energy    | 0.85    | 9.22:1 | 0.85   |  6.6:1 |
    fileprivate func peakOpacity(_ scheme: ColorScheme) -> Double {
        switch (self, scheme) {
        case (.sleep, .light): 0.68
        case (.heart, .light): 0.75
        case (.stress, .light): 0.62
        case (.workout, .light): 0.67
        case (.alcohol, .light): 0.57
        case (.sober, .dark): 0.80
        default: 0.85
        }
    }
}

/// The band `vessScreenBackground` draws at the top of the canvas.
struct VESSSectionGradientBand: View {
    let gradient: VESSSectionGradient
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Group {
            if let hue = gradient.hue {
                let blob = Self.blob(hue.opacity(gradient.peakOpacity(colorScheme)))
                blob.overlay {
                    VESSGrain()
                        .mask { Self.blob(.black) }
                }
            } else if gradient == .brand {
                VESSBrandGradient(placement: .screenTop)
            }
        }
        // Gone by the band's end whatever the blob does, so no edge.
        .mask {
            LinearGradient(
                stops: [.init(color: .black, location: 0.35), .init(color: .clear, location: 1)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .frame(height: VESSSectionGradient.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// One round blob right of centre, as in the references: full at the
    /// centre, soft, gone at the frame's sides.
    private static func blob(_ color: Color) -> some View {
        RadialGradient(
            stops: [
                .init(color: color, location: 0),
                .init(color: color.opacity(0.9), location: 0.25),
                .init(color: color.opacity(0.55), location: 0.55),
                .init(color: color.opacity(0.18), location: 0.82),
                .init(color: color.opacity(0), location: 1),
            ],
            center: UnitPoint(x: 0.58, y: 0.38),
            startRadius: 0,
            endRadius: 330
        )
    }
}

/// Fine, static film grain: one small noise tile made once and repeated.
private struct VESSGrain: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if let tile = Self.tile {
            Image(decorative: tile, scale: 3)
                .resizable(resizingMode: .tile)
                .opacity(colorScheme == .dark ? 0.08 : 0.1)
        }
    }

    /// 128 × 128 grey noise from a fixed seed, so it never changes.
    private static let tile: CGImage? = {
        let side = 128
        var seed: UInt64 = 0x9E37_79B9_7F4A_7C15
        var pixels = [UInt8](repeating: 0, count: side * side)
        for index in pixels.indices {
            seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            pixels[index] = UInt8(truncatingIfNeeded: seed >> 56)
        }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData) else { return nil }
        return CGImage(
            width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: side,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
        )
    }()
}

#if DEBUG
#Preview("Sections Light") {
    ScrollView {
        VStack(spacing: VESSSpacing.sm) {
            ForEach([VESSSectionGradient.brand, .sleep, .heart, .stress, .steps, .workout, .hydration,
                     .caffeine, .alcohol, .sober, .cycle, .energy], id: \.self) { gradient in
                VESSSectionGradientBand(gradient: gradient)
                    .frame(height: 240, alignment: .top)
                    .clipped()
                    .background(VESSColor.background)
                    .overlay(alignment: .top) {
                        Text(verbatim: "\(gradient)".uppercased())
                            .vessTextStyle(.labelCaps)
                            .foregroundStyle(VESSColor.text)
                            .padding(.top, VESSSpacing.xl)
                    }
            }
        }
    }
    .background(VESSColor.background)
    .preferredColorScheme(.light)
}
#endif

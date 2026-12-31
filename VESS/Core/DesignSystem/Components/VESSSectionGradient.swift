import SwiftUI

/// The soft gradient at the top of a screen (Wave 9, 2026-12-31, Mark): a
/// section's hue as one round, off-centre blob with fine grain
/// (`Redesign/References/gradients/`), or the brand's coral and cyan on
/// every other screen. It fades out into `VESSColor.background` at the
/// bottom, so it has no edge; at the sides it is soft, not zero. Drawn by `vessScreenBackground`; static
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

    /// The blob's opacity at its centre, its strongest point: the highest
    /// (capped at 0.85) at which `text` (#141514 Light, #EDEEEA Dark) and
    /// `secondaryText` (#5C605C, #9A9E9A) on the hue over the canvas
    /// (#F6F6F3, #0B0C0D) both keep 4.5:1, since ring captions and
    /// subtitles sit on the centre, and the screen's hero ring (its metric
    /// tint) keeps 3:1 there (WCAG 1.4.11). Contrast at the centre, text /
    /// secondary / ring:
    ///
    /// | Section   | Light α | Light              | Dark α | Dark               |
    /// |-----------|---------|--------------------|--------|--------------------|
    /// | sleep     | 0.14    | 13.3 / 4.66 / 4.73 | 0.85   | 12.2 / 5.23 / 5.68 |
    /// | heart     | 0.15    | 13.2 / 4.62 / 3.83 | 0.85   | 11.2 / 4.82 / 5.15 |
    /// | stress    | 0.14    | 13.2 / 4.60 / 3.57 | 0.85   | 13.7 / 5.88 / 6.28 |
    /// | steps     | 0.25    | 13.2 / 4.62 / 3.10 | 0.56   | 10.8 / 4.64 / 6.34 |
    /// | workout   | 0.15    | 13.3 / 4.63 / 3.11 | 0.85   | 13.5 / 5.81 / 7.94 |
    /// | hydration | 0.26    | 13.2 / 4.61 / 3.58 | 0.54   | 10.8 / 4.63 / 4.95 |
    /// | caffeine  | 0.41    | 15.1 / 5.28 / 3.05 | 0.37   | 10.7 / 4.61 / 6.75 |
    /// | alcohol   | 0.12    | 13.4 / 4.68 / 4.62 | 0.85   | 14.7 / 6.33 / 6.36 |
    /// | sober     | 0.85    | 15.6 / 5.44 / 3.19 | 0.34   | 10.7 / 4.61 / 6.71 |
    /// | cycle     | 0.17    | 13.3 / 4.64 / 3.84 | 0.70   | 10.8 / 4.62 / 4.78 |
    /// | energy    | 0.17    | 14.9 / 5.21 / 3.06 | 0.48   | 10.8 / 4.63 / 5.85 |
    ///
    /// Rings: sleep, heart, alcohol, cycle in their own hue; stress and
    /// hydration water; steps and workout activity; caffeine carbs; sober
    /// statusOptimal; energy calories.
    ///
    /// Not safe on a section band in Light: `accent` (4.24–4.43:1) and
    /// `tertiaryText` (about 3.7–4.0:1). Use `text` or `secondaryText` there.
    fileprivate func peakOpacity(_ scheme: ColorScheme) -> Double {
        switch (self, scheme) {
        case (.sleep, .light), (.stress, .light): 0.14
        case (.heart, .light), (.workout, .light): 0.15
        case (.steps, .light): 0.25
        case (.hydration, .light): 0.26
        case (.alcohol, .light): 0.12
        case (.cycle, .light), (.energy, .light): 0.17
        case (.caffeine, .light): 0.41
        case (.steps, .dark): 0.56
        case (.hydration, .dark): 0.54
        case (.caffeine, .dark): 0.37
        case (.sober, .dark): 0.34
        case (.cycle, .dark): 0.70
        case (.energy, .dark): 0.48
        default: 0.85
        }
    }

    /// The brand mesh's opacity on ordinary screens. Its coral and cyan
    /// run behind the top ~200 pt, where date lines, subtitles, section
    /// headers and links sit, so `text`, `secondaryText` and `accent` must
    /// keep 4.5:1 on them: coral and cyan over the canvas give, text /
    /// secondary / accent, Light at 0.18 14.4 / 5.05 / 4.65 or more, Dark at
    /// 0.45 11.3 / 4.84 / 5.76 or more (ice and mist pass at any opacity).
    fileprivate static func brandOpacity(_ scheme: ColorScheme) -> Double {
        scheme == .dark ? 0.45 : 0.18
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
                    .opacity(VESSSectionGradient.brandOpacity(colorScheme))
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
        // Blob or mesh, grain and masks rasterised once as one layer.
        .drawingGroup()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// One round blob right of centre, as in the references: full at the
    /// centre and soft, at about 0.3 of its peak at the left edge and 0.6
    /// at the right; the band's mask fades it out at the bottom.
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

/// Fine, static film grain: one small noise tile made once and repeated,
/// as specks of the canvas colour. They only ever move the band toward the
/// canvas (lighter in Light, darker in Dark), so text contrast on the band
/// never drops below the `peakOpacity` table.
private struct VESSGrain: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if let tile = Self.tile {
            VESSColor.background
                .mask {
                    Image(decorative: tile, scale: 3)
                        .resizable(resizingMode: .tile)
                }
                .opacity(colorScheme == .dark ? 0.16 : 0.2)
        }
    }

    /// 128 × 128 noise in the alpha channel from a fixed seed, so it never
    /// changes.
    private static let tile: CGImage? = {
        let side = 128
        var seed: UInt64 = 0x9E37_79B9_7F4A_7C15
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        for index in 0..<(side * side) {
            seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            let value = UInt8(truncatingIfNeeded: seed >> 56)
            // Premultiplied white: only the alpha is used, by the mask.
            for channel in 0..<4 { pixels[index * 4 + channel] = value }
        }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData) else { return nil }
        return CGImage(
            width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: side * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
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

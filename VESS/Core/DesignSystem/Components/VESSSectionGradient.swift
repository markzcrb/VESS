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

    /// The blob's opacity at its centre, its strongest point. Dark (Wave 9):
    /// the highest (capped at 0.85) at which `text` and `secondaryText`
    /// keep 4.5:1 and the hero ring 3:1 there. Light (Wave 10, 2027-01-01,
    /// Mark): as strong as Dark reads, Mark's values; AA is kept by what
    /// sits on the band, not by fading it. In Light, a screen's header and
    /// hero block on the band (`vessOnBand()`) draw `secondaryText`,
    /// `tertiaryText` and `accent` in `text`, and its hero ring takes the
    /// darker arc (`ringArc`). Below the depth in the table the grey inks
    /// pass 4.5:1 again; grey text that scrolls up into the band later
    /// keeps its ink (accepted).
    ///
    /// Light, over the canvas (#F6F6F3) at the centre: text / secondary /
    /// tertiary / accent; depth (pt from the screen top, at the blob's
    /// column, no grain) below which secondary / tertiary / accent keep
    /// 4.5:1; the metric hue and the darker arc against the centre (3:1).
    ///
    /// | Section   | α    | Contrast at centre         | Depth       | Ring hue       | Light arc      |
    /// |-----------|------|----------------------------|-------------|----------------|----------------|
    /// | sleep     | 0.45 | 7.43 / 2.60 / 2.22 / 2.39  | 322/380/350 | #4F52B8 2.64   | #4648A2 3.15   |
    /// | heart     | 0.45 | 7.78 / 2.72 / 2.33 / 2.51  | 319/378/347 | #B34A3C 2.25   | #8F3B30 3.14   |
    /// | stress    | 0.45 | 6.98 / 2.44 / 2.09 / 2.25  | 326/382/354 | #3574AA 1.89   | #265279 3.11   |
    /// | workout   | 0.45 | 7.57 / 2.64 / 2.27 / 2.44  | 318/377/346 | #47884A 1.78   | #315E33 3.13   |
    /// | alcohol   | 0.45 | 6.34 / 2.21 / 1.90 / 2.04  | 334/387/360 | no ring        |                |
    /// | steps     | 0.60 | 9.30 / 3.25 / 2.79 / 2.99  | 298/365/330 | no ring        |                |
    /// | hydration | 0.60 | 9.59 / 3.35 / 2.87 / 3.09  | 294/364/328 | #3574AA 2.60   | #2F6797 3.13   |
    /// | cycle     | 0.60 | 7.20 / 2.52 / 2.16 / 2.32  | 332/386/359 | #A94E64 2.09   | #803B4C 3.10   |
    /// | energy    | 0.60 | 10.9 / 3.82 / 3.27 / 3.52  | 266/345/304 | #B5762A 2.24   | #946122 3.14   |
    /// | caffeine  | 0.85 | 13.8 / 4.81 / 4.12 / 4.43  | 0/287/194   | #9E8228 2.78   | #957A26 3.10   |
    /// | sober     | 0.85 | 15.6 / 5.44 / 4.66 / 5.01  | 0/0/0       | #23965F 3.19   | the hue        |
    ///
    /// Dark (unchanged), text / secondary / ring at the centre: sleep 0.85
    /// 12.2 / 5.23 / 5.68; heart 0.85 11.2 / 4.82 / 5.15; stress 0.85
    /// 13.7 / 5.88 / 6.28; steps 0.56 10.8 / 4.64 / 6.34; workout 0.85
    /// 13.5 / 5.81 / 7.94; hydration 0.54 10.8 / 4.63 / 4.95; caffeine 0.37
    /// 10.7 / 4.61 / 6.75; alcohol 0.85 14.7 / 6.33 / 6.36; sober 0.34
    /// 10.7 / 4.61 / 6.71; cycle 0.70 10.8 / 4.62 / 4.78; energy 0.48
    /// 10.8 / 4.63 / 5.85.
    ///
    /// Rings: sleep, heart, cycle in their own hue; stress and hydration
    /// water; workout activity; caffeine carbs; sober statusOptimal; energy
    /// calories. The arcs are tokens (`VESSColor.ringArc…`), Dark = the hue.
    fileprivate func peakOpacity(_ scheme: ColorScheme) -> Double {
        switch (self, scheme) {
        case (.sleep, .light), (.stress, .light), (.heart, .light), (.workout, .light), (.alcohol, .light): 0.45
        case (.steps, .light), (.hydration, .light), (.cycle, .light), (.energy, .light): 0.6
        case (.caffeine, .light), (.sober, .light): 0.85
        case (.steps, .dark): 0.56
        case (.hydration, .dark): 0.54
        case (.caffeine, .dark): 0.37
        case (.sober, .dark): 0.34
        case (.cycle, .dark): 0.70
        case (.energy, .dark): 0.48
        default: 0.85
        }
    }

    /// A hero ring's arc on this band inside `vessOnBand()`: darker than
    /// the metric hue in Light, the hue itself in Dark. Only for the ring
    /// the band was measured with (its section's metric); `nil` keeps the
    /// hue (another metric, no ring on the screen, or it already keeps 3:1).
    func ringArc(for metric: VESSMetricKind) -> Color? {
        switch (self, metric) {
        case (.sleep, .sleep): VESSColor.ringArcSleep
        case (.heart, .heart): VESSColor.ringArcHeart
        case (.stress, .water): VESSColor.ringArcStress
        case (.workout, .activity): VESSColor.ringArcWorkout
        case (.hydration, .water): VESSColor.ringArcHydration
        case (.cycle, .cycle): VESSColor.ringArcCycle
        case (.energy, .energy): VESSColor.ringArcEnergy
        case (.caffeine, .carbs): VESSColor.ringArcCaffeine
        default: nil
        }
    }

    /// The brand mesh's opacity on ordinary screens. Dark 0.45: `text`,
    /// `secondaryText` and `accent` keep 4.5:1 on coral and cyan (11.3 /
    /// 4.84 / 5.76 or more). Light 0.4 (Wave 10, Mark): text / secondary /
    /// tertiary / accent 11.8 / 4.12 / 3.53 / 3.80 on coral, 12.3 / 4.30 /
    /// 3.69 / 3.96 on cyan; they pass again below 220 / 314 / 265 pt, so a
    /// screen's header and hero above that are `vessOnBand()`.
    fileprivate static func brandOpacity(_ scheme: ColorScheme) -> Double {
        scheme == .dark ? 0.45 : 0.4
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

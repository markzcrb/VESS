import SwiftUI

/// The brand's coral and cyan field (`gradient.png`): a saturated
/// salmon-coral blob and a strong cyan blob, blending through grey, on an
/// icy field. A colour exception, used behind onboarding welcome and
/// All set, the paywall hero and the sign-in sheet, and (Wave 9) faded out
/// at the top of every screen without a section hue. Static (nothing moves,
/// so nothing to stop under Reduce Motion) and without grain. Decorative:
/// hidden from VoiceOver.
///
/// The blobs are strong (Light as in `gradient.png`, Dark dimmed but
/// clearly coloured), so text never sits on them: each `Placement` puts
/// them where its screen has no text and keeps the text areas on the ice
/// and mist field. There `text`, `secondaryText`, `warningText` and
/// `accent` keep 4.5:1 or more in both modes (see `VESSColor.brandMesh…`);
/// `tertiaryText` does not, so use `secondaryText` for small print on it.
/// Buttons and cards keep their own fills, so blobs may run under them.
struct VESSBrandGradient: View {
    /// Where the blobs sit: in the screen's empty area, away from its text.
    let placement: Placement

    var body: some View {
        Group {
            if let band = placement.band {
                // A fixed band at the top, whatever the frame's height; the
                // field below it.
                VStack(spacing: 0) {
                    mesh.frame(height: band)
                    VESSColor.brandMeshIce
                }
            } else {
                mesh
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var mesh: some View {
        let layout = placement.layout
        return MeshGradient(
            width: layout.columns.count,
            height: layout.rows.count,
            points: layout.points,
            colors: layout.colors,
            colorSpace: .perceptual
        )
    }

    /// Fractions are of the view's own frame.
    enum Placement {
        /// Onboarding welcome: text, buttons and links fill the lower half
        /// and the wordmark sits at the centre, so both blobs sit side by
        /// side in the upper third and are field again by half-way down.
        case welcome
        /// The paywall hero, the empty band above the title: the blobs fill
        /// its middle and give way to the field before the title (the hero
        /// also fades out there).
        case hero
        /// All set: centred text runs down the middle (title, the energy in
        /// its arc, the note, the text button), so the blobs sit on the side
        /// edges, from beside the arc's foot down behind the tiles and the Sleep
        /// row (their own fills), and are field again before the note.
        case allSet
        /// The sign-in sheet, and welcome and All set at accessibility
        /// sizes: text and links from top to bottom, and the height changes
        /// (the sheet's step, scrolling). So the blobs sit in a fixed band
        /// at the top, behind the sheet's title (coral left, cyan right,
        /// under ✕) or the status bar and the wordmark, where only `text`
        /// is, which keeps 4.5:1 on them too; the field starts before the
        /// secondary line under the title.
        case topBand
        /// The top of every ordinary screen (`vessScreenBackground(.brand)`):
        /// the top band's layout filling the frame, with no field below;
        /// `VESSSectionGradient` fades it out into the canvas.
        case screenTop

        /// The height of a fixed band at the top that holds the blobs, or
        /// `nil` when they're placed in the whole frame.
        fileprivate var band: CGFloat? {
            switch self {
            case .topBand: VESSGradientBand.height
            case .welcome, .hero, .allSet, .screenTop: nil
            }
        }

        fileprivate var layout: Layout {
            switch self {
            case .welcome:
                Layout(columns: [0, 0.3, 0.72, 1], rows: [0, 0.27, 0.5, 1], tones: [
                    .ice, .ice, .ice, .ice,
                    .mist, .coral, .cyan, .cyan,
                    .ice, .mist, .ice, .ice,
                    .ice, .ice, .ice, .ice,
                ])
            case .hero:
                Layout(columns: [0, 0.3, 0.72, 1], rows: [0, 0.45, 0.8, 1], tones: [
                    .ice, .ice, .ice, .ice,
                    .mist, .coral, .cyan, .cyan,
                    .ice, .mist, .ice, .ice,
                    .ice, .ice, .ice, .ice,
                ])
            case .allSet:
                Layout(columns: [0, 0.08, 0.5, 0.92, 1], rows: [0, 0.3, 0.47, 0.62, 0.72, 1], tones: [
                    .ice, .ice, .ice, .ice, .ice,
                    .ice, .ice, .ice, .ice, .ice,
                    .coral, .coral, .ice, .cyan, .cyan,
                    .coral, .coral, .mist, .cyan, .cyan,
                    .ice, .ice, .ice, .ice, .ice,
                    .ice, .ice, .ice, .ice, .ice,
                ])
            case .topBand, .screenTop:
                Layout(columns: [0, 0.3, 0.72, 1], rows: [0, 0.4, 1], tones: [
                    .coral, .coral, .cyan, .cyan,
                    .mist, .coral, .cyan, .cyan,
                    .ice, .ice, .ice, .ice,
                ])
            }
        }
    }

    fileprivate enum Tone {
        case ice, mist, coral, cyan

        var color: Color {
            switch self {
            case .ice: VESSColor.brandMeshIce
            case .mist: VESSColor.brandMeshMist
            case .coral: VESSColor.brandMeshCoral
            case .cyan: VESSColor.brandMeshCyan
            }
        }
    }

    /// A grid of `columns` × `rows` control points, `tones` row by row.
    fileprivate struct Layout {
        let columns: [Float]
        let rows: [Float]
        let tones: [Tone]

        var points: [SIMD2<Float>] {
            rows.flatMap { y in columns.map { x in SIMD2(x, y) } }
        }

        var colors: [Color] { tones.map(\.color) }
    }
}

/// Fixed sizes for `VESSBrandGradient`.
enum VESSGradientBand {
    /// The top band (`Placement.topBand`): the sign-in sheet's top padding
    /// and two-line title.
    static let height: CGFloat = 112
}

#Preview("Welcome Light") {
    VESSBrandGradient(placement: .welcome)
        .ignoresSafeArea()
        .overlay(alignment: .bottomLeading) {
            VStack(alignment: .leading, spacing: VESSSpacing.sm) {
                Text(verbatim: "Your body, in balance.")
                    .vessTextStyle(.editorialL)
                    .foregroundStyle(VESSColor.text)
                Text(verbatim: "Food, drinks, sleep and recovery in one calm place.")
                    .vessTextStyle(.bodyM)
                    .foregroundStyle(VESSColor.secondaryText)
            }
            .padding(VESSSpacing.screenInset)
        }
        .preferredColorScheme(.light)
}

#Preview("Welcome Dark") {
    VESSBrandGradient(placement: .welcome)
        .ignoresSafeArea()
        .overlay(alignment: .bottomLeading) {
            VStack(alignment: .leading, spacing: VESSSpacing.sm) {
                Text(verbatim: "Your body, in balance.")
                    .vessTextStyle(.editorialL)
                    .foregroundStyle(VESSColor.text)
                Text(verbatim: "Food, drinks, sleep and recovery in one calm place.")
                    .vessTextStyle(.bodyM)
                    .foregroundStyle(VESSColor.secondaryText)
            }
            .padding(VESSSpacing.screenInset)
        }
        .preferredColorScheme(.dark)
}

#Preview("Placements") {
    HStack(spacing: VESSSpacing.xs) {
        VESSBrandGradient(placement: .hero)
        VESSBrandGradient(placement: .allSet)
        VESSBrandGradient(placement: .topBand)
    }
    .ignoresSafeArea()
}

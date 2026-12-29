import SwiftUI

/// The brand's soft coral and cyan field (`gradient.png`): pale icy cyan
/// along the top and edges, a coral blob left of centre, a cyan blob lower
/// right, blending through grey. A colour exception, used only behind
/// onboarding welcome and All set, the paywall hero and the sign-in sheet.
/// Static (nothing moves, so nothing to stop under Reduce Motion) and
/// without grain. Decorative: hidden from VoiceOver.
///
/// Text on it: `text`, `secondaryText`, `warningText` and `accent` keep
/// 4.5:1 or more in both modes (see `VESSColor.brandMesh…`);
/// `tertiaryText` does not, so use `secondaryText` for small print on it.
/// Buttons keep their own fills.
struct VESSBrandGradient: View {
    var body: some View {
        MeshGradient(
            width: 4,
            height: 4,
            points: Self.points,
            colors: Self.colors,
            colorSpace: .perceptual
        )
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// A 4×4 grid; the middle rows are pulled towards the two blobs'
    /// centres (coral at about 27 % across, 60 % down; cyan at 72 %, 70 %).
    private static let points: [SIMD2<Float>] = [
        [0, 0], [0.33, 0], [0.67, 0], [1, 0],
        [0, 0.4], [0.3, 0.36], [0.62, 0.38], [1, 0.42],
        [0, 0.64], [0.27, 0.6], [0.72, 0.7], [1, 0.66],
        [0, 1], [0.33, 1], [0.67, 1], [1, 1],
    ]

    private static let colors: [Color] = {
        let ice = VESSColor.brandMeshIce
        let mist = VESSColor.brandMeshMist
        let coral = VESSColor.brandMeshCoral
        let cyan = VESSColor.brandMeshCyan
        return [
            ice, ice, ice, ice,
            mist, mist, mist, ice,
            mist, coral, cyan, cyan,
            mist, mist, cyan, ice,
        ]
    }()
}

#Preview("Light") {
    VESSBrandGradient()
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

#Preview("Dark") {
    VESSBrandGradient()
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

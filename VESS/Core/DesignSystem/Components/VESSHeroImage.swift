import SwiftUI

/// A decorative photo across the full width, filled from its top edge and
/// fading into the canvas at its bottom (a mask, so whatever is behind it
/// shows through). Hidden from VoiceOver.
struct VESSHeroImage: View {
    let name: String
    let height: CGFloat

    var body: some View {
        // Filled from the top edge, centred across: a short frame keeps the
        // top of the photo, a tall one trims its sides.
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .overlay(alignment: .top) {
                Image(name)
                    .resizable()
                    .scaledToFill()
            }
            .clipped()
            .mask {
                LinearGradient(stops: [
                    .init(color: .black, location: 0),
                    .init(color: .black, location: 1 - VESSHero.fadeFraction),
                    .init(color: .clear, location: 1),
                ], startPoint: .top, endPoint: .bottom)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

#Preview {
    VStack(alignment: .leading, spacing: VESSSpacing.md) {
        VESSHeroImage(name: "PaywallHero", height: 320)
        Text(verbatim: "Start your free trial")
            .vessTextStyle(.editorialL)
            .foregroundStyle(VESSColor.text)
            .padding(.horizontal, VESSSpacing.md)
        Spacer()
    }
    .background(VESSColor.background)
    .preferredColorScheme(.dark)
}

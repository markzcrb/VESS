import SwiftUI

/// A small sentence-case capsule for a fact next to a title or under a
/// row: "e1RM 92 kg", "Bodyweight", "New best · 72,5 kg × 9". Not a
/// control (that is `VESSChip`) and not tracked caps (that is `VESSTag`).
/// Positive is data (a new best), so it may use the optimal hue.
struct VESSPill: View {
    enum Tone {
        case neutral
        case positive
    }

    let text: Text
    var tone: Tone = .neutral

    var body: some View {
        text
            .vessTextStyle(.caption)
            .foregroundStyle(tone == .positive ? VESSColor.statusOptimalText : VESSColor.secondaryText)
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, VESSSpacing.xs)
            .padding(.vertical, VESSSpacing.xxs)
            .background(tone == .positive ? VESSColor.tintOptimal : VESSColor.fill,
                        in: RoundedRectangle(cornerRadius: VESSRadius.small, style: .continuous))
    }
}

#if DEBUG
#Preview("Pills") {
    VStack(alignment: .leading, spacing: VESSSpacing.sm) {
        VESSPill(text: Text(verbatim: "e1RM 92 kg"))
        VESSPill(text: Text(verbatim: "Bodyweight"))
        VESSPill(text: Text(verbatim: "New best · 72,5 kg × 9 · e1RM 94 kg"), tone: .positive)
    }
    .padding()
    .background(VESSColor.card)
    .preferredColorScheme(.dark)
}
#endif

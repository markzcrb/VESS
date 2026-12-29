import SwiftUI

/// A daily target as a small card (`all-set-target-ready.png`): the
/// metric's outlined icon in its hue, the value with a small unit, and the
/// label. Tiles sit three in a row and stack at accessibility sizes (the
/// caller decides). VoiceOver reads one element: the label, then the value.
struct VESSTargetTile: View {
    let systemImage: String
    let metric: VESSMetricKind
    let value: VESSNumberWithUnit
    let label: Text

    var body: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
            VESSRowIcon(systemImage: systemImage, tint: metric.tint)
                .padding(.bottom, VESSSpacing.xxs)
            value
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            label
                .vessTextStyle(.bodyS)
                .foregroundStyle(VESSColor.secondaryText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(VESSSpacing.sm)
        .vessRowCardBackground()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(Text(verbatim: value.text))
    }
}

#Preview("Target tiles") {
    HStack(spacing: VESSSpacing.xs) {
        VESSTargetTile(systemImage: "fish", metric: .protein,
                       value: VESSNumberWithUnit("140\u{00A0}g", number: "140", style: .displayS),
                       label: Text(verbatim: "Protein"))
        VESSTargetTile(systemImage: "drop", metric: .water,
                       value: VESSNumberWithUnit("2.2\u{00A0}L", number: "2.2", style: .displayS),
                       label: Text(verbatim: "Water"))
        VESSTargetTile(systemImage: "figure.walk", metric: .activity,
                       value: VESSNumberWithUnit("8\u{202F}000", number: "8\u{202F}000", style: .displayS),
                       label: Text(verbatim: "Steps"))
    }
    .fixedSize(horizontal: false, vertical: true)
    .padding(VESSSpacing.screenInset)
    .background(VESSColor.background)
}

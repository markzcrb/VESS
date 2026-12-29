import SwiftUI

/// Progress in steps, one rounded segment per step, such as W01's sets of
/// an exercise: done segments in the metric hue, the rest on the chart
/// track. Steps can be done in any order, so it takes each one's state.
/// Decorative: the caller says the progress in words (and to VoiceOver).
struct VESSSegmentBar: View {
    /// One entry per segment: `true` when that step is done.
    let segments: [Bool]
    let hue: Color

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: VESSSegmentBar.gap) {
            ForEach(segments.indices, id: \.self) { index in
                Capsule()
                    .fill(segments[index] ? hue : VESSColor.chartTrack)
            }
        }
        .frame(height: VESSSegmentBar.height)
        // A colour change, so the same fade with Reduce Motion.
        .animation(reduceMotion ? VESSMotion.reducedCrossfade : VESSMotion.selection, value: segments)
        .accessibilityHidden(true)
    }

    static let height: CGFloat = VESSSpacing.xxs
    static let gap: CGFloat = VESSSpacing.xxs
}

#if DEBUG
#Preview("Segment bar") {
    VStack(alignment: .leading, spacing: VESSSpacing.md) {
        VESSSegmentBar(segments: [true, true, false], hue: VESSColor.activity)
        VESSSegmentBar(segments: [true, false, true, false, false, false], hue: VESSColor.activity)
        VESSSegmentBar(segments: Array(repeating: true, count: 4), hue: VESSColor.activity)
        VESSSegmentBar(segments: [false], hue: VESSColor.activity)
    }
    .padding()
    .background(VESSColor.card)
    .preferredColorScheme(.dark)
}
#endif

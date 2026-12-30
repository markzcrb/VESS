import SwiftUI

/// A full ring split into equal segments, one hue each, such as All set's
/// legend of the daily targets. Today's ring geometry: stroke from
/// `VESSRing.lineWidth`, flat caps, starting at 12 o'clock, clockwise,
/// `VESSRing.segmentGap` between segments. A legend, not progress: every
/// segment is full. With `isDrawn` the segments draw in one after another
/// on the sweep spring; under Reduce Motion they fade in together.
/// Decorative for VoiceOver; the caller speaks the values.
struct VESSSegmentRing: View {
    let tints: [Color]
    let lineWidth: CGFloat
    /// False before the reveal: nothing drawn.
    var isDrawn = true
    /// Before the first segment starts to draw.
    var delay: Double = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let radius = min(proxy.size.width, proxy.size.height) / 2 - lineWidth / 2
            // The gap as a share of the circumference, half on each side.
            let halfGap = radius > 0 ? VESSRing.segmentGap / (2 * .pi * radius) / 2 : 0
            let share = 1 / Double(max(tints.count, 1))
            ZStack {
                ForEach(Array(tints.enumerated()), id: \.offset) { index, tint in
                    let start = Double(index) * share + halfGap
                    let end = Double(index + 1) * share - halfGap
                    Circle()
                        .inset(by: lineWidth / 2)
                        .trim(from: start, to: isDrawn || reduceMotion ? end : start)
                        .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))
                        .opacity(isDrawn || !reduceMotion ? 1 : 0)
                        .animation(animation(index), value: isDrawn)
                }
            }
            .rotationEffect(.degrees(-90))
        }
        .accessibilityHidden(true)
    }

    /// One after another on the sweep spring; one fade under Reduce Motion.
    private func animation(_ index: Int) -> Animation {
        reduceMotion
            ? VESSMotion.fade
            : VESSMotion.ringSweep.delay(delay + VESSMotion.revealStagger * Double(index))
    }
}

#if DEBUG
#Preview("Segment ring") {
    VESSSegmentRing(tints: [VESSMetricKind.energy.tint, VESSMetricKind.protein.tint, VESSMetricKind.water.tint,
                            VESSMetricKind.activity.tint, VESSMetricKind.sleep.tint],
                    lineWidth: VESSRing.lineWidth(diameter: VESSSize.heroRing))
        .frame(width: VESSSize.heroRing, height: VESSSize.heroRing)
        .padding(VESSSpacing.screenInset)
        .background(VESSColor.background)
        .preferredColorScheme(.dark)
}
#endif

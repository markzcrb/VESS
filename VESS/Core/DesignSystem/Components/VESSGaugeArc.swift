import SwiftUI

/// An open arc around a hero number, such as All set's daily energy
/// (`all-set-target-ready.png`): a track and a progress arc over
/// `VESSGauge.sweep` degrees, open at the bottom, with round caps and the
/// rings' same-hue gradient (softer at the start). Animate `progress` to
/// sweep it. Decorative for VoiceOver; the number inside speaks.
struct VESSGaugeArc: View, Animatable {
    /// 0...1 of the arc.
    var progress: Double
    let tint: Color
    let lineWidth: CGFloat

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let share = VESSGauge.sweep / 360
        let shown = min(max(progress, 0), 1) * share
        ZStack {
            arc(to: share)
                .stroke(VESSColor.chartTrack, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
            if shown > VESSRing.minimumVisibleProgress {
                arc(to: shown)
                    .stroke(AngularGradient(stops: [
                        .init(color: tint.opacity(VESSRing.gradientStartOpacity), location: 0),
                        .init(color: tint, location: shown),
                        .init(color: tint, location: 1),
                    ], center: .center), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
            }
        }
        // The arc's start at lower left, so the gap is centred at the bottom.
        .rotationEffect(.degrees(90 + (360 - VESSGauge.sweep) / 2))
        .accessibilityHidden(true)
    }

    private func arc(to end: Double) -> some Shape {
        Circle()
            .inset(by: lineWidth / 2)
            .trim(from: 0, to: end)
    }
}

#if DEBUG
#Preview("Gauge arc") {
    HStack(spacing: VESSSpacing.lg) {
        VESSGaugeArc(progress: 1, tint: VESSMetricKind.fuel.tint, lineWidth: VESSRing.lineWidth(diameter: 160))
            .frame(width: 160, height: 160)
        VESSGaugeArc(progress: 0.6, tint: VESSMetricKind.energy.tint, lineWidth: VESSRing.lineWidth(diameter: 160))
            .frame(width: 160, height: 160)
    }
    .padding(VESSSpacing.screenInset)
    .background(VESSColor.background)
    .preferredColorScheme(.dark)
}
#endif

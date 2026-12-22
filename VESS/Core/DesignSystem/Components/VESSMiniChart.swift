import SwiftUI

/// A small, non-interactive chart for cards and rows, in one metric hue:
///
/// - `bars`: oldest first, scaled to the largest value; the last bar (today)
///   in the hue and earlier ones muted, or every bar in the hue.
/// - `line`: oldest first, evenly spaced, the last value marked; `nil`
///   breaks the line (a day with nothing logged). `markers: true` draws a
///   thin muted line with a hollow marker on every value, the latest in
///   the hue at full strength; a series of more than 7 values (such as 30
///   days) keeps only the latest marker, so the markers never overlap.
/// - `tickRing`: radial ticks around a dial, filled in the hue clockwise
///   from 12 o'clock up to `progress`, like a timer.
/// - `hypnogram`: horizontal stage bars over time, awake on top and deep at
///   the bottom, in shades of the hue (awake muted).
/// - `stageStrip`: the same stages as one full-height strip of blocks
///   across the night, thin gaps between them, in the same shades.
///
/// Bars and line take an optional `reference` (a goal or average) drawn as a
/// dashed guide. VoiceOver reads the chart as one element: `summary`, a
/// single line such as "Steps, last 7 days, highest today". The chart
/// appears with `VESSMotion.chart` (bars grow, the line and the hypnogram
/// draw left to right, ticks fill); with Reduce Motion it is there at once.
/// The caller sizes it; `tickRing` keeps a square.
struct VESSMiniChart: View {
    enum Style {
        case bars([Double?], highlightsAll: Bool = false)
        case line([Double?], markers: Bool = false)
        /// `progress` 0...1; `ticks` around the full dial.
        case tickRing(progress: Double, ticks: Int = 60)
        case hypnogram([HypnogramSegment])
        case stageStrip([HypnogramSegment])
    }

    enum SleepStage: CaseIterable {
        case awake, rem, core, deep
    }

    /// One stretch of a stage. `start` and `end` in any one unit (minutes,
    /// or seconds since bedtime); the chart spans the earliest start to the
    /// latest end.
    struct HypnogramSegment {
        let stage: SleepStage
        let start: Double
        let end: Double
    }

    let style: Style
    /// The metric hue.
    let hue: Color
    /// A goal or average for `bars` and `line`, in the values' unit.
    var reference: Double?
    /// One line for VoiceOver.
    let summary: Text

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isShown = false

    var body: some View {
        chart
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(summary)
            .accessibilityAddTraits(.isImage)
            .onAppear {
                guard !isShown else { return }
                if reduceMotion {
                    isShown = true
                } else {
                    withAnimation(VESSMotion.chart) { isShown = true }
                }
            }
    }

    @ViewBuilder
    private var chart: some View {
        let drawing = VESSMiniChartDrawing(style: style, hue: hue, reference: reference, reveal: isShown ? 1 : 0)
        if case .tickRing = style {
            drawing.aspectRatio(1, contentMode: .fit)
        } else {
            drawing
        }
    }
}

/// The drawing, animatable over `reveal` (0 hidden, 1 complete) so a
/// single Canvas follows the appear animation frame by frame.
private struct VESSMiniChartDrawing: View, Animatable {
    let style: VESSMiniChart.Style
    let hue: Color
    let reference: Double?
    var reveal: CGFloat

    var animatableData: CGFloat {
        get { reveal }
        set { reveal = newValue }
    }

    // Chart geometry, as in `VESSMiniBars` and `VESSMiniLine`.
    private static let barShare: CGFloat = 0.5
    private static let maxBarWidth: CGFloat = 5
    private static let lineWidth: CGFloat = 1.5
    private static let lineOpacity: Double = 0.6
    private static let dotDiameter: CGFloat = 6
    private static let guideWidth: CGFloat = 1
    private static let guideDash: [CGFloat] = [2, 3]
    /// Tick length and width as shares of the dial's radius.
    private static let tickLength: CGFloat = 0.16
    private static let tickWidth: CGFloat = 0.035
    private static let hypnogramGap: CGFloat = 2
    private static let minSegmentWidth: CGFloat = 1.5

    var body: some View {
        Canvas { context, size in
            switch style {
            case .bars(let values, let highlightsAll):
                drawBars(values, highlightsAll: highlightsAll, in: &context, size: size)
            case .line(let values, let markers):
                if markers {
                    drawMarkedLine(values, in: &context, size: size)
                } else {
                    drawLine(values, in: &context, size: size)
                }
            case .tickRing(let progress, let ticks):
                drawTicks(progress: progress, count: ticks, in: &context, size: size)
            case .stageStrip(let segments):
                drawStageStrip(segments, in: &context, size: size)
            case .hypnogram(let segments):
                drawHypnogram(segments, in: &context, size: size)
            }
        }
    }

    private func drawGuide(at y: CGFloat, in context: inout GraphicsContext, width: CGFloat) {
        var guide = Path()
        guide.move(to: CGPoint(x: 0, y: y))
        guide.addLine(to: CGPoint(x: width, y: y))
        context.stroke(guide, with: .color(VESSColor.chartGuide),
                       style: StrokeStyle(lineWidth: Self.guideWidth, dash: Self.guideDash))
    }

    /// Share of the data's span the guide may sit beyond it; further out it
    /// would squash the data, so it isn't drawn.
    private static let guideReach: Double = 0.5
    /// The smallest span, as a share of the largest value, so a flat week
    /// still allows a nearby guide.
    private static let minimumSpanShare: Double = 0.1

    /// `reference` when it sits within the data's range padded by half its
    /// span; otherwise nil, and the chart scales to the data alone.
    private func guide(low: Double, high: Double) -> Double? {
        guard let reference else { return nil }
        let span = max(high - low, abs(high) * Self.minimumSpanShare, .ulpOfOne)
        let reach = span * Self.guideReach
        return (low - reach)...(high + reach) ~= reference ? reference : nil
    }

    private func drawBars(_ values: [Double?], highlightsAll: Bool, in context: inout GraphicsContext, size: CGSize) {
        guard !values.isEmpty else { return }
        // Bars grow from zero, so the range runs from zero.
        let reference = guide(low: 0, high: values.compactMap { $0 }.max() ?? 0)
        let high = max(values.compactMap { $0 }.max() ?? 0, reference ?? 0, 1)
        let slot = size.width / CGFloat(values.count)
        let barWidth = min(slot * Self.barShare, Self.maxBarWidth)
        if let reference {
            drawGuide(at: size.height * (1 - CGFloat(reference / high)), in: &context, width: size.width)
        }
        for (index, value) in values.enumerated() {
            guard let value, value > 0 else { continue }
            let full = max(size.height * CGFloat(value / high), barWidth)
            let height = full * reveal
            guard height > 0 else { continue }
            let rect = CGRect(x: slot * CGFloat(index) + (slot - barWidth) / 2, y: size.height - height,
                              width: barWidth, height: height)
            let isLast = index == values.count - 1
            context.fill(Path(roundedRect: rect, cornerRadius: min(barWidth, height) / 2),
                         with: .color(highlightsAll || isLast ? hue : VESSColor.chartMuted))
        }
    }

    private static let markerDiameter: CGFloat = 5
    private static let markerStroke: CGFloat = 1.25
    private static let thinLineWidth: CGFloat = 1
    /// Above this many values the markers would crowd, so only the latest shows.
    private static let maxMarkedValues = 7

    /// A thin muted line through hollow markers; the latest marker in the hue.
    /// A long series marks the latest value only.
    private func drawMarkedLine(_ values: [Double?], in context: inout GraphicsContext, size: CGSize) {
        let data = values.compactMap { $0 }
        guard let dataLow = data.min(), let dataHigh = data.max() else { return }
        let reference = guide(low: dataLow, high: dataHigh)
        let low = min(dataLow, reference ?? dataLow)
        let high = max(dataHigh, reference ?? dataHigh)
        let inset = Self.markerDiameter / 2 + Self.markerStroke
        let width = max(size.width - 2 * inset, 0)
        let height = max(size.height - 2 * inset, 0)
        let span = high - low
        func y(_ value: Double) -> CGFloat {
            span > 0 ? inset + height * (1 - CGFloat((value - low) / span)) : size.height / 2
        }
        func x(_ index: Int) -> CGFloat {
            values.count > 1 ? inset + width * CGFloat(index) / CGFloat(values.count - 1) : size.width - inset
        }
        if let reference {
            drawGuide(at: y(reference), in: &context, width: size.width)
        }
        var clipped = context
        clipped.clip(to: Path(CGRect(x: 0, y: 0, width: size.width * reveal, height: size.height)))
        let points: [CGPoint?] = values.enumerated().map { index, value in value.map { CGPoint(x: x(index), y: y($0)) } }
        var line = Path()
        var previous: CGPoint?
        for point in points {
            if let point, let previous { line.move(to: previous); line.addLine(to: point) }
            previous = point
        }
        clipped.stroke(line, with: .color(VESSColor.chartMuted),
                       style: StrokeStyle(lineWidth: Self.thinLineWidth, lineCap: .round, lineJoin: .round))
        let lastIndex = points.lastIndex { $0 != nil }
        let marksEvery = data.count <= Self.maxMarkedValues
        for (index, point) in points.enumerated() {
            guard let point, marksEvery || index == lastIndex else { continue }
            let rect = CGRect(x: point.x - Self.markerDiameter / 2, y: point.y - Self.markerDiameter / 2,
                              width: Self.markerDiameter, height: Self.markerDiameter)
            let isLatest = index == lastIndex
            // Hollow: the card shows through the ring, not the line.
            clipped.fill(Path(ellipseIn: rect), with: .color(VESSColor.card))
            clipped.stroke(Path(ellipseIn: rect), with: .color(isLatest ? hue : VESSColor.chartMuted),
                           lineWidth: isLatest ? Self.markerStroke * 1.2 : Self.markerStroke)
        }
    }

    private func drawLine(_ values: [Double?], in context: inout GraphicsContext, size: CGSize) {
        let data = values.compactMap { $0 }
        guard let dataLow = data.min(), let dataHigh = data.max() else { return }
        let reference = guide(low: dataLow, high: dataHigh)
        let low = min(dataLow, reference ?? dataLow)
        let high = max(dataHigh, reference ?? dataHigh)
        let inset = Self.dotDiameter / 2
        let width = max(size.width - 2 * inset, 0)
        let height = max(size.height - 2 * inset, 0)
        let span = high - low
        func y(_ value: Double) -> CGFloat {
            span > 0 ? inset + height * (1 - CGFloat((value - low) / span)) : size.height / 2
        }
        func x(_ index: Int) -> CGFloat {
            values.count > 1 ? inset + width * CGFloat(index) / CGFloat(values.count - 1) : size.width - inset
        }

        if let reference {
            drawGuide(at: y(reference), in: &context, width: size.width)
        }

        // Drawn left to right: everything right of the reveal is clipped.
        var clipped = context
        clipped.clip(to: Path(CGRect(x: 0, y: 0, width: size.width * reveal, height: size.height)))

        var line = Path()
        var lastPoint: CGPoint?
        var previousWasGap = true
        for (index, value) in values.enumerated() {
            guard let value else {
                previousWasGap = true
                continue
            }
            let point = CGPoint(x: x(index), y: y(value))
            if previousWasGap { line.move(to: point) } else { line.addLine(to: point) }
            // A lone day between gaps still shows, as a short round stroke.
            let nextIsGap = index + 1 >= values.count || values[index + 1] == nil
            if previousWasGap && nextIsGap { line.addLine(to: point) }
            previousWasGap = false
            lastPoint = point
        }
        clipped.stroke(line, with: .color(hue.opacity(Self.lineOpacity)),
                       style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round, lineJoin: .round))
        // The end dot fades in over the last 10 % of the draw instead of popping.
        if let lastPoint, reveal > 0.9 {
            let dot = CGRect(x: lastPoint.x - Self.dotDiameter / 2, y: lastPoint.y - Self.dotDiameter / 2,
                             width: Self.dotDiameter, height: Self.dotDiameter)
            context.fill(Path(ellipseIn: dot), with: .color(hue.opacity(min(1, (reveal - 0.9) / 0.1))))
        }
    }

    private func drawTicks(progress: Double, count: Int, in context: inout GraphicsContext, size: CGSize) {
        guard count > 0 else { return }
        let radius = min(size.width, size.height) / 2
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let width = max(radius * Self.tickWidth, 1)
        let outer = radius - width / 2
        let inner = outer - radius * Self.tickLength
        let filled = Int((min(max(progress, 0), 1) * Double(reveal) * Double(count)).rounded())
        for index in 0..<count {
            // 12 o'clock first, clockwise.
            let angle = 2 * Double.pi * Double(index) / Double(count) - Double.pi / 2
            let direction = CGPoint(x: cos(angle), y: sin(angle))
            var tick = Path()
            tick.move(to: CGPoint(x: center.x + direction.x * inner, y: center.y + direction.y * inner))
            tick.addLine(to: CGPoint(x: center.x + direction.x * outer, y: center.y + direction.y * outer))
            context.stroke(tick, with: .color(index < filled ? hue : VESSColor.chartTrack),
                           style: StrokeStyle(lineWidth: width, lineCap: .round))
        }
    }

    private func drawHypnogram(_ segments: [VESSMiniChart.HypnogramSegment], in context: inout GraphicsContext, size: CGSize) {
        guard let start = segments.map(\.start).min(), let end = segments.map(\.end).max(), end > start else { return }
        let rows = VESSMiniChart.SleepStage.allCases
        let gap = Self.hypnogramGap
        let rowHeight = (size.height - gap * CGFloat(rows.count - 1)) / CGFloat(rows.count)
        guard rowHeight > 0 else { return }
        var clipped = context
        clipped.clip(to: Path(CGRect(x: 0, y: 0, width: size.width * reveal, height: size.height)))
        let span = end - start
        for segment in segments {
            guard let row = rows.firstIndex(of: segment.stage) else { continue }
            let x = size.width * CGFloat((segment.start - start) / span)
            let x2 = size.width * CGFloat((segment.end - start) / span)
            let rect = CGRect(x: x, y: CGFloat(row) * (rowHeight + gap), width: max(x2 - x, Self.minSegmentWidth), height: rowHeight)
            clipped.fill(Path(roundedRect: rect, cornerRadius: min(gap, rowHeight / 2)), with: .color(shade(segment.stage)))
        }
    }

    private static let stripGap: CGFloat = 1
    private static let stripRadius: CGFloat = 2

    private func drawStageStrip(_ segments: [VESSMiniChart.HypnogramSegment], in context: inout GraphicsContext, size: CGSize) {
        guard let start = segments.map(\.start).min(), let end = segments.map(\.end).max(), end > start else { return }
        var clipped = context
        clipped.clip(to: Path(CGRect(x: 0, y: 0, width: size.width * reveal, height: size.height)))
        let span = end - start
        for segment in segments.sorted(by: { $0.start < $1.start }) {
            var x = size.width * CGFloat((segment.start - start) / span)
            var x2 = size.width * CGFloat((segment.end - start) / span)
            // A thin gap between blocks, unless the block is too narrow to give it.
            if x2 - x > 3 * Self.stripGap {
                x += Self.stripGap / 2
                x2 -= Self.stripGap / 2
            }
            let rect = CGRect(x: x, y: 0, width: max(x2 - x, Self.minSegmentWidth), height: size.height)
            clipped.fill(Path(roundedRect: rect, cornerRadius: min(Self.stripRadius, rect.width / 2)), with: .color(shade(segment.stage)))
        }
    }

    /// As on Sleep (`SleepStagesBar`): REM in the hue, core and deep lighter,
    /// awake muted.
    private func shade(_ stage: VESSMiniChart.SleepStage) -> Color {
        switch stage {
        case .rem: hue
        case .core: hue.opacity(0.75)
        case .deep: hue.opacity(0.55)
        case .awake: VESSColor.chartMuted
        }
    }
}

#if DEBUG
private struct VESSMiniChartSamples: View {
    @ScaledMetric(relativeTo: .body) private var height: CGFloat = 48
    @ScaledMetric(relativeTo: .body) private var dial: CGFloat = 96

    private let night: [VESSMiniChart.HypnogramSegment] = [
        .init(stage: .awake, start: 0, end: 12), .init(stage: .core, start: 12, end: 70),
        .init(stage: .deep, start: 70, end: 125), .init(stage: .core, start: 125, end: 180),
        .init(stage: .rem, start: 180, end: 215), .init(stage: .core, start: 215, end: 290),
        .init(stage: .deep, start: 290, end: 320), .init(stage: .rem, start: 320, end: 370),
        .init(stage: .awake, start: 370, end: 376), .init(stage: .core, start: 376, end: 410),
        .init(stage: .rem, start: 410, end: 432),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: VESSSpacing.xl) {
                VESSMiniChart(style: .bars([6200, 8100, nil, 7400, 9900, 5100, 11570]), hue: VESSColor.activity, reference: 8000,
                              summary: Text(verbatim: "Steps, last 7 days, highest today, above the 8 000 goal"))
                    .frame(height: height)
                VESSMiniChart(style: .bars([3, 5, 4, 6, 2, 5, 4], highlightsAll: true), hue: VESSColor.sleep,
                              summary: Text(verbatim: "Sleep, last 7 nights"))
                    .frame(height: height)
                VESSMiniChart(style: .line([1700, 1820, nil, 1650, 1900, 1750, 1250]), hue: VESSColor.calories, reference: 1800,
                              summary: Text(verbatim: "Calories, last 7 days, 1 250 today"))
                    .frame(height: height)
                HStack(spacing: VESSSpacing.xl) {
                    VESSMiniChart(style: .tickRing(progress: 0.42), hue: VESSColor.activity,
                                  summary: Text(verbatim: "Rest, 42 percent done"))
                        .frame(width: dial, height: dial)
                    VESSMiniChart(style: .tickRing(progress: 0.8, ticks: 40), hue: VESSColor.water,
                                  summary: Text(verbatim: "Water, 80 percent of the goal"))
                        .frame(width: dial, height: dial)
                }
                VESSMiniChart(style: .hypnogram(night), hue: VESSColor.sleep,
                              summary: Text(verbatim: "Last night, 7 hours 12 minutes, 2 short wakes"))
                    .frame(height: height)
            }
            .padding(VESSSpacing.screenInset)
        }
        .background(VESSColor.background)
    }
}

#Preview("Mini chart · Dark") {
    VESSMiniChartSamples().preferredColorScheme(.dark)
}

#Preview("Mini chart · Light") {
    VESSMiniChartSamples().preferredColorScheme(.light)
}

#Preview("Mini chart · AX5") {
    VESSMiniChartSamples()
        .dynamicTypeSize(.accessibility5)
        .preferredColorScheme(.dark)
}
#endif

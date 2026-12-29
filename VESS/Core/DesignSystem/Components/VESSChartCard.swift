import Charts
import SwiftUI

/// One value on a chart card. `value == nil` means no data (a day with
/// nothing logged): it is drawn as a gap, never as zero.
struct VESSChartPoint: Identifiable, Hashable {
    let date: Date
    let value: Double?
    var id: Date { date }
}

/// What a chart card plots.
struct VESSChartSeries {
    enum Style {
        /// Rounded gradient bars, one per `barUnit`.
        case bars
        /// A line through the values; `nil` breaks it.
        case line
        /// A line with a soft area under it; `nil` breaks it.
        case area
    }

    enum XAxis {
        /// A short weekday under every bar ("Mon").
        case weekdays
        /// About four dates ("24 Dec").
        case dates
        /// Hour marks of the day ("06 12 18 24"), as on the Energy chart.
        case hours([Date])
    }

    var points: [VESSChartPoint]
    var style: Style
    var xAxis: XAxis = .weekdays
    /// The width of one bar.
    var barUnit: Calendar.Component = .day
    /// A dashed guide (a target or a limit), in the values' unit.
    var target: Double?
    /// Defaults: the bars' days, or the first to the last point.
    var xDomain: ClosedRange<Date>?
    /// Defaults: from 0 for bars and areas, padded around the values for lines.
    var yDomain: ClosedRange<Double>?
    var interpolation: InterpolationMethod = .linear
    /// A dot on every value of a line.
    var showsPoints = false
    /// Drawn larger in the hue: the latest session, or 22:00.
    var highlight: VESSChartPoint?
    /// Separate dots in grey under the line (the weighings behind a trend).
    var scatter: [VESSChartPoint] = []
    /// A dashed straight line between two points (a fitted trend).
    var trend: (start: VESSChartPoint, end: VESSChartPoint)?
    /// A dashed vertical guide, such as now.
    var marker: Date?
    /// The bar whose `barUnit` holds this date (today) is still filling:
    /// drawn lighter (callers' captions say "Today so far"). `nil` for
    /// values that are final once they exist (last night's sleep).
    var inProgress: Date?
    /// The trailing axis labels.
    var axisLabel: (Double) -> String = { VESSFormat.number($0, fractionLength: 0...0) }

    /// The points with a value, oldest first.
    var valued: [(date: Date, value: Double)] {
        points.compactMap { point in point.value.map { (point.date, $0) } }
    }

    /// The valued point nearest to `date`; for bars, the one whose bar
    /// covers it first. Pure, for tests.
    func nearest(to date: Date, calendar: Calendar = .current) -> VESSChartPoint? {
        let candidates = points.filter { $0.value != nil }
        if style == .bars, let same = candidates.first(where: { calendar.isDate($0.date, equalTo: date, toGranularity: barUnit) }) {
            return same
        }
        return candidates.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
    }

    /// Runs of consecutive valued points, so a line breaks at a gap. Pure, for tests.
    var segments: [[(date: Date, value: Double)]] {
        var runs: [[(date: Date, value: Double)]] = []
        var current: [(date: Date, value: Double)] = []
        for point in points {
            if let value = point.value {
                current.append((point.date, value))
            } else if !current.isEmpty {
                runs.append(current)
                current = []
            }
        }
        if !current.isEmpty { runs.append(current) }
        return runs
    }
}

/// Which charts have drawn in, keyed by identity and data, so a card
/// recreated by a tab switch or a lazy scroll doesn't draw again. In
/// memory only.
enum VESSChartMemory {
    private static var drawn: Set<String> = []

    static func hasDrawn(_ id: String) -> Bool { drawn.contains(id) }

    static func remember(_ id: String) { drawn.insert(id) }
}

/// What a chart card derives from its series: scales and line runs.
/// Worked out once per series, not on every scrub move.
struct VESSChartGeometry {
    let xDomain: ClosedRange<Date>
    let yDomain: ClosedRange<Double>
    let segments: [[(date: Date, value: Double)]]
    let valued: [VESSChartPoint]

    init(_ series: VESSChartSeries, calendar: Calendar) {
        segments = series.segments
        valued = series.points.filter { $0.value != nil }
        xDomain = Self.xDomain(series, calendar: calendar)
        yDomain = Self.yDomain(series)
    }

    private static func xDomain(_ series: VESSChartSeries, calendar: Calendar) -> ClosedRange<Date> {
        if let domain = series.xDomain { return domain }
        let dates = series.points.map(\.date)
        guard let first = dates.min(), let last = dates.max() else { return Date()...Date() }
        guard series.style == .bars else { return first...max(last, first.addingTimeInterval(1)) }
        // Whole bars from the first day to the end of the last, so empty
        // days at either end keep their slot.
        let start = calendar.dateInterval(of: series.barUnit, for: first)?.start ?? first
        let end = calendar.dateInterval(of: series.barUnit, for: last)?.end ?? last
        return start...end
    }

    private static func yDomain(_ series: VESSChartSeries) -> ClosedRange<Double> {
        if let domain = series.yDomain { return domain }
        let values = series.valued.map(\.value) + series.scatter.compactMap(\.value)
            + [series.trend?.start.value, series.trend?.end.value].compactMap { $0 }
        let high = max(values.max() ?? 1, series.target ?? 0)
        if series.style == .line {
            let low = min(values.min() ?? 0, series.target ?? .infinity)
            let pad = max((high - low) * 0.15, 1)
            return (low - pad)...(high + pad)
        }
        return 0...max(high * 1.15, 1)
    }
}

/// Keeps a chart card's geometry until its series changes. Not observed.
private final class VESSChartGeometryCache {
    private var key: Key?
    private var value: VESSChartGeometry?

    private struct Key: Equatable {
        let points: [VESSChartPoint]
        let scatter: [VESSChartPoint]
        let trend: [VESSChartPoint]
        let target: Double?
        let style: VESSChartSeries.Style
        let barUnit: Calendar.Component
        let xDomain: ClosedRange<Date>?
        let yDomain: ClosedRange<Double>?
    }

    func geometry(for series: VESSChartSeries, calendar: Calendar) -> VESSChartGeometry {
        let key = Key(points: series.points, scatter: series.scatter,
                      trend: series.trend.map { [$0.start, $0.end] } ?? [], target: series.target,
                      style: series.style, barUnit: series.barUnit,
                      xDomain: series.xDomain, yDomain: series.yDomain)
        if key == self.key, let value { return value }
        let geometry = VESSChartGeometry(series, calendar: calendar)
        self.key = key
        value = geometry
        return geometry
    }
}

/// The big number at the top of a chart card and the line under it.
struct VESSChartHeadline {
    var value: String
    var unit: String?
    var caption: Text?
    /// What VoiceOver reads for the value and unit together, when the
    /// shown form doesn't speak well ("≈ 45 mg" → "about 45 mg").
    var spokenValue: String?
}

/// A chart in a card (polish round, `chart-card.jpg`): a title, a large
/// number in the metric hue, the chart with a trailing axis and a dashed
/// target. Dragging across the chart scrubs: the selected point follows the
/// finger, the headline shows its value, and a line's area fills up to it.
/// `headline(nil)` is the summary when nothing is selected.
///
/// Bars grow and lines draw left to right on appear; with Reduce Motion the
/// chart fades in. VoiceOver reads `summary` as one element; swiping up or
/// down steps through the points. Axis labels stop growing at accessibility
/// sizes; the title and headline wrap.
struct VESSChartCard<Accessory: View>: View {
    let title: Text
    let hue: Color
    let series: VESSChartSeries
    /// One sentence for VoiceOver: what the chart shows.
    let summary: Text
    let headline: (VESSChartPoint?) -> VESSChartHeadline
    /// The chart element's identifier, for UI tests.
    var chartIdentifier: String?
    /// Beside the title: a period, or a chevron to the details.
    @ViewBuilder var accessory: () -> Accessory

    @ScaledMetric(relativeTo: .body) private var height: CGFloat = 180
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The selected point: changes only when the nearest point does, so
    /// scrubbing within one point doesn't rebuild the card.
    @State private var selected: VESSChartPoint?
    @State private var shown = false
    @State private var cache = VESSChartGeometryCache()

    private let calendar = Calendar.current
    private static var maxHeight: CGFloat { 240 }

    /// The chart's identity and data: it draws in once per both.
    private var drawKey: String { "\(chartIdentifier ?? "").\(series.points.hashValue)" }

    /// Drawn in (now or by an earlier card with the same data).
    private var isShown: Bool { shown || VESSChartMemory.hasDrawn(drawKey) }

    /// The finger's position, reduced to the nearest point.
    private var selection: Binding<Date?> {
        Binding(get: { selected?.date }, set: { select($0) })
    }

    private func select(_ date: Date?) {
        let point = date.flatMap { series.nearest(to: $0, calendar: calendar) }
        if point != selected { selected = point }
    }

    var body: some View {
        let geometry = cache.geometry(for: series, calendar: calendar)
        VESSCard(padding: VESSSpacing.md) {
            VStack(alignment: .leading, spacing: VESSSpacing.md) {
                header(headline(selected))
                if geometry.valued.isEmpty {
                    Text("No data for these days yet.")
                        .vessTextStyle(.bodyS)
                        .foregroundStyle(VESSColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    chart(selected: selected, geometry: geometry)
                }
            }
        }
        // New data (another period): no stale point stays selected.
        .onChange(of: series.points) { selected = nil }
        // Each new point under the finger; not when the finger lifts.
        .vessHaptic(.selection, trigger: selected?.date) { _, new in new != nil }
    }

    // MARK: Header

    private func header(_ headline: VESSChartHeadline) -> some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: VESSSpacing.sm) {
                    titleText.fixedSize()
                    Spacer(minLength: 0)
                    accessory()
                }
                VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                    titleText
                    accessory()
                }
            }
            VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                HStack(alignment: .firstTextBaseline, spacing: VESSSpacing.xxs) {
                    Text(verbatim: headline.value)
                        .vessTextStyle(.displayM)
                        .foregroundStyle(hue)
                        .vessNumericText(value: headline.value)
                    if let unit = headline.unit {
                        Text(verbatim: unit)
                            .vessTextStyle(.bodyM)
                            .foregroundStyle(VESSColor.secondaryText)
                    }
                }
                .accessibilityElement(children: .combine)
                .modifier(SpokenValue(value: headline.spokenValue))
                if let caption = headline.caption {
                    caption
                        .vessTextStyle(.bodyS)
                        .foregroundStyle(VESSColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    private var titleText: some View {
        title
            .vessTextStyle(.bodyMStrong)
            .foregroundStyle(VESSColor.text)
            .accessibilityAddTraits(.isHeader)
    }

    // MARK: Chart

    private func chart(selected: VESSChartPoint?, geometry: VESSChartGeometry) -> some View {
        let yDomain = geometry.yDomain
        return Chart {
            if let target = series.target {
                RuleMark(y: .value("Target", target))
                    .foregroundStyle(VESSColor.decorative)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 4]))
            }
            switch series.style {
            case .bars: bars(selected: selected)
            case .line, .area: line(selected: selected, geometry: geometry)
            }
            ForEach(Array(series.scatter.enumerated()), id: \.offset) { _, point in
                if let value = point.value {
                    PointMark(x: .value("Date", point.date), y: .value("Value", value))
                        .foregroundStyle(VESSColor.tertiaryText)
                        .symbolSize(20)
                }
            }
            if let trend = series.trend, let start = trend.start.value, let end = trend.end.value {
                LineMark(x: .value("Date", trend.start.date), y: .value("Value", start), series: .value("Series", "trend"))
                    .foregroundStyle(VESSColor.tertiaryText)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 4]))
                LineMark(x: .value("Date", trend.end.date), y: .value("Value", end), series: .value("Series", "trend"))
                    .foregroundStyle(VESSColor.tertiaryText)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 4]))
            }
            if let marker = series.marker {
                RuleMark(x: .value("Now", marker))
                    .foregroundStyle(VESSColor.decorative)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [2, 3]))
            }
            if selected == nil, let highlight = series.highlight, let value = highlight.value {
                PointMark(x: .value("Date", highlight.date), y: .value("Value", value))
                    .foregroundStyle(hue)
                    .symbolSize(60)
            }
            if let selected, let value = selected.value {
                if series.style == .bars {
                    RuleMark(x: .value("Selected", selected.date, unit: series.barUnit))
                        .foregroundStyle(VESSColor.decorative)
                        .lineStyle(StrokeStyle(lineWidth: 1))
                } else {
                    RuleMark(x: .value("Selected", selected.date))
                        .foregroundStyle(VESSColor.decorative)
                        .lineStyle(StrokeStyle(lineWidth: 1))
                    PointMark(x: .value("Selected", selected.date), y: .value("Value", value))
                        .foregroundStyle(hue)
                        .symbolSize(90)
                    PointMark(x: .value("Selected", selected.date), y: .value("Value", value))
                        .foregroundStyle(VESSColor.card)
                        .symbolSize(24)
                }
            }
        }
        .chartXScale(domain: geometry.xDomain)
        .chartYScale(domain: yDomain)
        .chartXAxis { xAxis }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { value in
                AxisGridLine().foregroundStyle(VESSColor.chartGuide)
                AxisValueLabel {
                    // A line's floor isn't zero: its label would sit on the
                    // date labels, so only the grid line shows there.
                    if let number = value.as(Double.self), series.style != .line || number > yDomain.lowerBound {
                        Text(verbatim: series.axisLabel(number))
                            .vessTextStyle(.caption)
                            .foregroundStyle(VESSColor.tertiaryText)
                    }
                }
            }
        }
        .chartXSelection(value: selection)
        .chartPlotStyle { plot in
            plot
                .mask(alignment: .leading) {
                    // Lines draw from the left; bars grow from the baseline
                    // (below). With Reduce Motion the chart only fades in.
                    Rectangle()
                        .scaleEffect(x: series.style == .bars || reduceMotion || isShown ? 1 : 0, anchor: .leading)
                        .padding(.vertical, -VESSSpacing.huge)
                        // Room for a dot on the first or last value.
                        .padding(.horizontal, -VESSSpacing.sm)
                }
                .opacity(reduceMotion && !isShown ? 0 : 1)
        }
        // Grows with text a little, but a plot taller than this only
        // pushes the numbers off screen at accessibility sizes.
        .frame(height: min(height, Self.maxHeight))
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .onAppear {
            guard !isShown else { return }
            withAnimation(reduceMotion ? VESSMotion.fade : VESSMotion.chart) { shown = true }
            VESSChartMemory.remember(drawKey)
        }
        // Swift Charts exposes every mark; one summary replaces them, and
        // swiping up or down steps through the points.
        .accessibilityRepresentation {
            summary
                .accessibilityValue(selected.map { spoken($0) } ?? Text(verbatim: ""))
                .accessibilityAdjustableAction(adjust)
                .accessibilityIdentifier(chartIdentifier ?? "")
        }
    }

    @ChartContentBuilder
    private func bars(selected: VESSChartPoint?) -> some ChartContent {
        let gradient = LinearGradient(colors: [hue, hue.opacity(0.7)], startPoint: .top, endPoint: .bottom)
        ForEach(series.points) { point in
            if let value = point.value {
                BarMark(
                    x: .value("Date", point.date, unit: series.barUnit),
                    y: .value("Value", isShown || reduceMotion ? value : 0),
                    width: .ratio(0.72)
                )
                .foregroundStyle(isInProgress(point) ? AnyShapeStyle(hue.opacity(0.4)) : AnyShapeStyle(gradient))
                .cornerRadius(VESSRadius.tag)
                .opacity(selected == nil || selected?.date == point.date ? 1 : 0.35)
            }
        }
    }

    @ChartContentBuilder
    private func line(selected: VESSChartPoint?, geometry: VESSChartGeometry) -> some ChartContent {
        let fill = LinearGradient(colors: [hue.opacity(0.32), hue.opacity(0.02)], startPoint: .top, endPoint: .bottom)
        let floor = geometry.yDomain.lowerBound
        ForEach(Array(geometry.segments.enumerated()), id: \.offset) { index, segment in
            ForEach(segment, id: \.date) { point in
                LineMark(x: .value("Date", point.date), y: .value("Value", point.value), series: .value("Segment", index))
                    .foregroundStyle(hue)
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(series.interpolation)
                // The area fills up to the finger while scrubbing.
                if series.style == .area || selected != nil, point.date <= (selected?.date ?? .distantFuture) {
                    AreaMark(x: .value("Date", point.date), yStart: .value("Floor", floor), yEnd: .value("Value", point.value),
                             series: .value("Segment", index))
                        .foregroundStyle(fill)
                        .interpolationMethod(series.interpolation)
                }
                if series.showsPoints {
                    PointMark(x: .value("Date", point.date), y: .value("Value", point.value))
                        .foregroundStyle(hue)
                        .symbolSize(20)
                }
            }
        }
    }

    @AxisContentBuilder
    private var xAxis: some AxisContent {
        switch series.xAxis {
        case .weekdays:
            AxisMarks(values: .stride(by: series.barUnit)) { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: VESSSize.guideLine, dash: VESSSize.guideDash))
                    .foregroundStyle(VESSColor.chartGuide)
                AxisValueLabel(format: .dateTime.weekday(.abbreviated), centered: true)
                    .foregroundStyle(VESSColor.tertiaryText)
            }
        case .dates:
            AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                AxisValueLabel(format: .dateTime.day().month(.abbreviated))
                    .foregroundStyle(VESSColor.tertiaryText)
            }
        case .hours(let marks):
            AxisMarks(values: marks) { value in
                // The first label starts at its tick and the last ends at
                // its tick, so both stay inside the card.
                let anchor: UnitPoint = value.index == 0 ? .topLeading : (value.index == value.count - 1 ? .topTrailing : .top)
                AxisValueLabel(anchor: anchor, collisionResolution: .disabled) {
                    if let date = value.as(Date.self) {
                        // Hours since the first mark's midnight, so the end of the day reads 24.
                        let midnight = calendar.startOfDay(for: marks.first ?? date)
                        Text(verbatim: VESSFormat.axisHour(Int((date.timeIntervalSince(midnight) / 3600).rounded())))
                            .vessTextStyle(.caption)
                            .foregroundStyle(VESSColor.tertiaryText)
                    }
                }
            }
        }
    }

    /// A bar still filling (today's): see `VESSChartSeries.inProgress`.
    private func isInProgress(_ point: VESSChartPoint) -> Bool {
        guard series.style == .bars, let now = series.inProgress else { return false }
        return calendar.isDate(point.date, equalTo: now, toGranularity: series.barUnit)
    }

    // MARK: VoiceOver

    private func spoken(_ point: VESSChartPoint) -> Text {
        let headline = headline(point)
        let value = headline.spokenValue
            ?? [headline.value, headline.unit].compactMap { $0 }.joined(separator: VESSFormat.unitSpace)
        if let caption = headline.caption { return Text("\(value), \(caption)") }
        return Text(verbatim: value)
    }

    private func adjust(_ direction: AccessibilityAdjustmentDirection) {
        let valued = cache.geometry(for: series, calendar: calendar).valued
        guard !valued.isEmpty else { return }
        let current = selected.flatMap { valued.firstIndex(of: $0) }
        let index: Int
        switch direction {
        case .increment: index = current.map { min($0 + 1, valued.count - 1) } ?? valued.count - 1
        case .decrement: index = current.map { max($0 - 1, 0) } ?? valued.count - 1
        @unknown default: return
        }
        select(valued[index].date)
    }
}

/// Replaces the headline's spoken value when it has one.
private struct SpokenValue: ViewModifier {
    let value: String?

    func body(content: Content) -> some View {
        if let value {
            content.accessibilityLabel(Text(verbatim: value))
        } else {
            content
        }
    }
}

extension VESSChartCard where Accessory == EmptyView {
    init(title: Text, hue: Color, series: VESSChartSeries, summary: Text, chartIdentifier: String? = nil,
         headline: @escaping (VESSChartPoint?) -> VESSChartHeadline) {
        self.init(title: title, hue: hue, series: series, summary: summary, headline: headline, chartIdentifier: chartIdentifier) { EmptyView() }
    }
}

#if DEBUG
private func previewWeek(_ values: [Double?]) -> [VESSChartPoint] {
    let today = Calendar.current.startOfDay(for: AppClock.now)
    return values.enumerated().compactMap { index, value in
        Calendar.current.date(byAdding: .day, value: index - values.count + 1, to: today).map { VESSChartPoint(date: $0, value: value) }
    }
}

private struct VESSChartCardSample: View {
    @State private var period = 0

    var body: some View {
        let points = previewWeek([2210, 2380, nil, 2150, 2460, 2290, 1840])
        ScrollView {
            VStack(spacing: VESSSpacing.lg) {
                VESSSegmented(selection: $period, options: [(value: 0, title: "Week"), (value: 1, title: "Month")])
                VESSChartCard(
                    title: Text(verbatim: "Energy"),
                    hue: VESSColor.calories,
                    series: VESSChartSeries(points: points, style: .bars, target: 2400, axisLabel: VESSFormat.calories),
                    summary: Text(verbatim: "Energy, last 7 days")
                ) { selected in
                    if let selected, let value = selected.value {
                        return VESSChartHeadline(value: VESSFormat.calories(value), unit: "kcal",
                                                 caption: Text(selected.date, format: .dateTime.weekday(.wide).day().month()))
                    }
                    return VESSChartHeadline(value: "2 222", unit: "kcal", caption: Text(verbatim: "average · 93 % of your target"))
                }
                VESSChartCard(
                    title: Text(verbatim: "Weight"),
                    hue: VESSColor.text,
                    series: VESSChartSeries(points: previewWeek([72.4, 72.1, nil, 71.9, 72.0, 71.6, 71.5]), style: .line, xAxis: .dates,
                                            interpolation: .monotone, axisLabel: VESSFormat.quantity),
                    summary: Text(verbatim: "Weight")
                ) { selected in
                    VESSChartHeadline(value: VESSFormat.quantity(selected?.value ?? 71.5), unit: "kg", caption: nil)
                }
            }
            .padding(VESSSpacing.screenInset)
        }
        .background(VESSColor.background)
    }
}

#Preview("Chart card · Dark") {
    VESSChartCardSample().preferredColorScheme(.dark)
}

#Preview("Chart card · Light") {
    VESSChartCardSample().preferredColorScheme(.light)
}
#endif

import Charts
import SwiftUI

/// Which exercise W03 shows, for a push from W04.
struct StrengthExerciseRoute: Hashable, Identifiable {
    let id: String
    let name: String
}

/// W03: one exercise over time. Metric chips, the value and what changed, a
/// line chart with its trend, range chips, records and the session history.
/// Everything is read from finished sessions; weights are shown in the
/// profile's unit. Estimates are called estimates.
struct StrengthExerciseDetailView: View {
    let exerciseId: String
    let exerciseName: String
    /// In a sheet: the card background instead of the screen atmosphere, no tab bar to hide.
    var inSheet = false

    @Environment(LocalStore.self) private var store
    @State private var metric = ExerciseMetric.estimatedOneRepMax
    @State private var range = StrengthRange.threeMonths
    @State private var selectedDate: Date?
    @State private var showInfo = false

    private let calendar = Calendar.current

    var body: some View {
        let display = StrengthDisplay(unit: store.profile?.strengthWeightUnit)
        let records = StrengthProgress.records(of: exerciseId, in: store.finishedWorkoutSessions,
                                               bodyWeightKg: store.profile?.weightKilograms)
        let series = StrengthExerciseSeries(records: records, metric: metric, range: range, now: AppClock.now, calendar: calendar)

        ScrollView {
            VStack(alignment: .leading, spacing: VESSSpacing.section) {
                VStack(alignment: .leading, spacing: VESSSpacing.md) {
                    metricChips
                    if let empty = series.empty, empty != .noSessionsInRange {
                        emptyText(empty)
                    } else {
                        valueBlock(series: series, display: display)
                    }
                }
                if !records.isEmpty {
                    chartBlock(series: series, display: display)
                    recordsSection(StrengthProgress.records(from: records), display: display)
                    historySection(records, display: display)
                    Text("Estimated 1RM uses the Epley formula: weight × (1 + reps ÷ 30). It's an estimate from your sets, not a tested maximum.")
                        .vessTextStyle(.caption)
                        .foregroundStyle(VESSColor.tertiaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("strength.detail.footnote")
                }
            }
            .padding(.horizontal, VESSSpacing.screenInset)
            .padding(.top, VESSSpacing.xs)
            .padding(.bottom, VESSSpacing.huge)
        }
        .background { if inSheet { VESSColor.card.ignoresSafeArea() } }
        .modifier(DetailChrome(inSheet: inSheet))
        .vessDetailTitle("\(exerciseName)")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                VESSToolbarInfoButton(label: "How this is estimated") { showInfo = true }
                    .accessibilityIdentifier("strength.detail.info")
            }
        }
        .sheet(isPresented: $showInfo) { StrengthExerciseInfoSheet() }
        .onChange(of: metric) { selectedDate = nil }
        .onChange(of: range) { selectedDate = nil }
    }

    // MARK: Chips

    private var metricChips: some View {
        VESSChipFlow {
            chip("Estimated 1RM", .estimatedOneRepMax)
            chip("Heaviest", .heaviest)
            chip("Volume", .volume)
        }
    }

    private func chip(_ title: LocalizedStringResource, _ value: ExerciseMetric) -> some View {
        VESSChip(title: title, isSelected: metric == value) { metric = value }
            .accessibilityIdentifier("strength.detail.metric.\(value.rawValue)")
    }

    private var rangeChips: some View {
        VESSChipFlow {
            rangeChip("1M", .month)
            rangeChip("3M", .threeMonths)
            rangeChip("6M", .sixMonths)
            rangeChip("1Y", .year)
            rangeChip("All", .all)
        }
    }

    private func rangeChip(_ title: LocalizedStringResource, _ value: StrengthRange) -> some View {
        VESSChip(title: title, isSelected: range == value) { range = value }
            .accessibilityLabel(Text(value.spokenName))
            .accessibilityIdentifier("strength.detail.range.\(value.rawValue)")
    }

    // MARK: Value

    private func valueBlock(series: StrengthExerciseSeries, display: StrengthDisplay) -> some View {
        let shown = series.point(near: selectedDate) ?? series.points.last
        return VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
            if let shown {
                VESSMetric(value: Text(verbatim: StrengthExerciseSeries.number(shown.valueKg, metric: metric, display: display)),
                           context: Text(display.unitTitle), style: .metricHero, contextStyle: .bodyM)
                    .foregroundStyle(VESSColor.text)
                    .vessNumericText(value: shown.valueKg)
                Text(verbatim: caption(series: series, shown: shown, isScrubbing: selectedDate != nil, display: display))
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                if series.points.count == 1 {
                    Text("A trend needs at least two sessions.")
                        .vessTextStyle(.bodyS)
                        .foregroundStyle(VESSColor.secondaryText)
                }
            } else {
                Text("No sessions in this range.")
                    .vessTextStyle(.bodyM)
                    .foregroundStyle(VESSColor.secondaryText)
                    .accessibilityIdentifier("strength.detail.empty")
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("strength.detail.value")
    }

    /// "Estimated 1RM · 31 Oct · +9,5 kg in 3 months"; while scrubbing, the metric and the date.
    private func caption(series: StrengthExerciseSeries, shown: ProgressPoint, isScrubbing: Bool, display: StrengthDisplay) -> String {
        let date = shown.date.formatted(.dateTime.day().month(.abbreviated))
        let head = String(localized: metric.captionTitle(grouping: range.exerciseGrouping))
        let base = String(localized: "\(head) · \(date)", comment: "W03: the chart value's caption: what it is and its date, such as Estimated 1RM · 31 Oct.")
        guard !isScrubbing, let change = series.change else { return base }
        let signed = StrengthExerciseSeries.signed(change, metric: metric, display: display)
        let tail = range.changePhrase(signed)
        return String(localized: "\(base) · \(tail)", comment: "W03: the value's caption with the change over the range, such as Estimated 1RM · 31 Oct · +9,5 kg in 3 months.")
    }

    private func emptyText(_ empty: StrengthExerciseSeries.Empty) -> some View {
        Group {
            switch empty {
            case .noSets: Text("No sets logged for this exercise yet.")
            case .noWeight: Text("No weighted sets yet, so there is no estimate to chart.")
            case .needsReps: Text("No estimate yet. Estimated 1RM needs a working set of 1 to 12 reps with weight.")
            case .noSessionsInRange: Text("No sessions in this range.")
            }
        }
        .vessTextStyle(.bodyM)
        .foregroundStyle(VESSColor.secondaryText)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityIdentifier("strength.detail.empty")
    }

    // MARK: Chart

    @ViewBuilder
    private func chartBlock(series: StrengthExerciseSeries, display: StrengthDisplay) -> some View {
        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            if series.points.count >= 2 {
                StrengthProgressChart(
                    points: series.points.map { $0.displayed(in: display.unit) },
                    trend: series.trend.map { TrendLine(start: $0.start.displayed(in: display.unit), end: $0.end.displayed(in: display.unit)) },
                    selectedDate: $selectedDate,
                    summary: summary(series: series, display: display),
                    selectionValue: { point in
                        StrengthExerciseSeries.number(point.valueKg, metric: metric, display: display, isDisplayed: true)
                            + VESSFormat.unitSpace + String(localized: display.unitTitle)
                    },
                    xFormat: range == .month || range == .threeMonths ? .dateTime.day().month(.abbreviated) : .dateTime.month(.abbreviated).year(.twoDigits)
                )
                .id("\(metric.rawValue).\(range.rawValue)")
            }
            rangeChips
        }
    }

    /// "Estimated 1RM, 3 months: 12 sessions, from 84 to 94 kg, up 9,5 kg".
    private func summary(series: StrengthExerciseSeries, display: StrengthDisplay) -> String {
        guard let first = series.points.first, let last = series.points.last else { return "" }
        let name = String(localized: metric.title)
        let from = StrengthExerciseSeries.number(first.valueKg, metric: metric, display: display)
        let to = StrengthExerciseSeries.number(last.valueKg, metric: metric, display: display) + VESSFormat.unitSpace + String(localized: display.unitTitle)
        let count = series.points.count
        let change: String
        switch series.change {
        case let value? where value > 0: change = String(localized: "up \(StrengthExerciseSeries.signed(value, metric: metric, display: display, showsSign: false))")
        case let value? where value < 0: change = String(localized: "down \(StrengthExerciseSeries.signed(value, metric: metric, display: display, showsSign: false))")
        default: change = String(localized: "no change")
        }
        return String(localized: "\(name), \(String(localized: range.spokenName)): \(count) sessions, from \(from) to \(to), \(change)",
                      comment: "VoiceOver summary of the W03 chart, such as Estimated 1RM, 3 months: 12 sessions, from 84 to 94 kg, up 9,5 kg.")
    }

    // MARK: Records and history

    private func recordsSection(_ records: ExerciseRecords, display: StrengthDisplay) -> some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
            VESSSectionHeader(title: "Records")
            if records.isEmpty {
                Text("No weighted sets yet, so there are no bests to show.")
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
            } else {
                VESSRowGroup {
                    if let best = records.bestEstimatedOneRepMax {
                        recordRow("Best estimated 1RM", best, value: display.estimate(best.valueKg), display: display, id: "e1rm")
                    }
                    if let heaviest = records.heaviestSet {
                        recordRow("Heaviest set", heaviest, value: display.weightWithUnit(heaviest.valueKg), display: display, id: "heaviest")
                    }
                    if let volume = records.bestSetVolume {
                        recordRow("Best set volume", volume, value: display.estimate(volume.valueKg), display: display, id: "volume")
                    }
                }
                .vessHairlineBottom()
            }
        }
        .accessibilityIdentifier("strength.detail.records")
    }

    private func recordRow(_ title: LocalizedStringResource, _ record: ExerciseRecord, value: String, display: StrengthDisplay, id: String) -> some View {
        let date = record.date.formatted(.dateTime.day().month(.abbreviated))
        let load = String(localized: "\(display.weightWithUnit(record.weightKg)) × \(record.reps)", comment: "A strength set: weight with unit × reps, such as 72,5 kg × 9.")
        return VESSListRow(title: Text(title),
                           subtitle: Text(verbatim: String(localized: "\(date) · \(load)", comment: "W03 record row: the date and the set, such as 31 Oct · 72,5 kg × 9.")),
                           value: Text(verbatim: value), showsChevron: false)
            .accessibilityIdentifier("strength.detail.record.\(id)")
    }

    private func historySection(_ records: [ExerciseSessionRecord], display: StrengthDisplay) -> some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
            VESSSectionHeader(title: "History")
            VESSRowGroup {
                ForEach(Array(records.reversed().enumerated()), id: \.element.id) { offset, record in
                    historyRow(record, display: display)
                        .accessibilityIdentifier("strength.detail.history.\(offset)")
                }
            }
            .vessHairlineBottom()
        }
    }

    private func historyRow(_ record: ExerciseSessionRecord, display: StrengthDisplay) -> some View {
        let sets = record.workingSets.isEmpty ? record.sets : record.workingSets
        let detail = StrengthExerciseSeries.setsSummary(sets, display: display)
        let subtitle = String(localized: "\(sets.count) sets · \(detail)", comment: "W03 history row: how many sets and what was done, such as 3 sets · 72,5 × 8, 9, 8.")
        return VESSListRow(title: Text(record.date, format: .dateTime.weekday(.abbreviated).day().month(.abbreviated)),
                           subtitle: Text(verbatim: subtitle),
                           value: record.volumeKg > 0 ? Text(verbatim: display.estimate(record.volumeKg)) : nil,
                           showsChevron: false, subtitleLineLimit: 2)
    }
}

/// Tab bar and atmosphere for the pushed screen; nothing extra in a sheet.
private struct DetailChrome: ViewModifier {
    let inSheet: Bool

    func body(content: Content) -> some View {
        if inSheet {
            content
        } else {
            content
                .vessScreenBackground(.activity, clipsUnderBar: false)
                .vessScrollEdgeEffect(.soft, for: .top)
                .vessHidesTabBar()
        }
    }
}

// MARK: - Data

/// W03's numbers for one metric and range, in kilograms.
struct StrengthExerciseSeries {
    enum Empty { case noSets, noWeight, needsReps, noSessionsInRange }

    let points: [ProgressPoint]
    let trend: TrendLine?
    let change: Double?
    let empty: Empty?

    init(records: [ExerciseSessionRecord], metric: ExerciseMetric, range: StrengthRange, now: Date, calendar: Calendar) {
        points = StrengthProgress.points(metric, from: records, range: range, now: now, calendar: calendar)
        trend = StrengthProgress.trend(points)
        change = StrengthProgress.change(points)
        if records.isEmpty {
            empty = .noSets
        } else if StrengthProgress.points(metric, from: records, range: .all, now: now, calendar: calendar).isEmpty {
            let hasWeight = records.contains { $0.heaviestKg != nil }
            empty = metric == .estimatedOneRepMax && hasWeight ? .needsReps : .noWeight
        } else if points.isEmpty {
            empty = .noSessionsInRange
        } else {
            empty = nil
        }
    }

    /// The point closest in time to `date`.
    func point(near date: Date?) -> ProgressPoint? {
        guard let date else { return nil }
        return points.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
    }

    /// A value without its unit, in the profile's unit. e1RM and volume are
    /// whole numbers; the heaviest weight keeps its half kilos.
    static func number(_ value: Double, metric: ExerciseMetric, display: StrengthDisplay, isDisplayed: Bool = false) -> String {
        let converted = isDisplayed ? value : display.unit.display(fromKilograms: value)
        let whole = metric != .heaviest
        return VESSFormat.number(converted, fractionLength: whole ? 0...0 : 0...(display.unit == .kilograms ? 2 : 1))
    }

    /// "+9,5 kg", "−2 kg", "±0 kg" (e1RM and volume: whole numbers).
    static func signed(_ kilograms: Double, metric: ExerciseMetric, display: StrengthDisplay, showsSign: Bool = true) -> String {
        let value = display.unit.display(fromKilograms: kilograms)
        let digits: ClosedRange<Int> = metric == .heaviest ? 0...1 : 0...0
        let text = VESSFormat.number(abs(value), fractionLength: digits)
        let unit = VESSFormat.unitSpace + String(localized: display.unitTitle)
        if text == VESSFormat.number(0, fractionLength: digits) { return "±" + text + unit }
        guard showsSign else { return text + unit }
        return (value > 0 ? "+" : "−") + text + unit
    }

    /// "72,5 × 8, 9, 8 · 60 × 10": consecutive sets at one weight share it.
    static func setsSummary(_ sets: [SetEntry], display: StrengthDisplay) -> String {
        var groups: [(weight: Double?, reps: [Int])] = []
        for set in sets {
            let weight = set.weightKg.flatMap { $0 > 0 ? $0 : nil }
            if let last = groups.last, last.weight == weight {
                groups[groups.count - 1].reps.append(set.reps)
            } else {
                groups.append((weight, [set.reps]))
            }
        }
        return groups.map { group in
            let weight = group.weight.map(display.weight) ?? String(localized: "BW", comment: "Bodyweight, in the strength set table. Keep it two or three letters.")
            let reps = group.reps.map(String.init).joined(separator: ", ")
            return String(localized: "\(weight) × \(reps)", comment: "W03 history: a weight and the reps done at it, such as 72,5 × 8, 9, 8.")
        }
        .joined(separator: " · ")
    }
}

extension ProgressPoint {
    /// The point with its value in `unit` (the chart plots the display unit).
    fileprivate func displayed(in unit: WeightUnit) -> ProgressPoint {
        ProgressPoint(date: date, valueKg: unit.display(fromKilograms: valueKg))
    }
}

extension ExerciseMetric {
    var title: LocalizedStringResource {
        switch self {
        case .estimatedOneRepMax: "Estimated 1RM"
        case .heaviest: "Heaviest"
        case .volume: "Volume"
        }
    }

    /// Volume says what it adds up: "Volume per week".
    func captionTitle(grouping: StrengthGrouping) -> LocalizedStringResource {
        guard self == .volume else { return title }
        switch grouping {
        case .session: return "Volume per session"
        case .week: return "Volume per week"
        case .month: return "Volume per month"
        }
    }
}

extension StrengthRange {
    /// What VoiceOver says for the chip and the chart summary: "3 months".
    var spokenName: LocalizedStringResource {
        switch self {
        case .month: "1 month"
        case .threeMonths: "3 months"
        case .sixMonths: "6 months"
        case .year: "1 year"
        case .all: "All time"
        }
    }

    /// "+9,5 kg in 3 months".
    func changePhrase(_ change: String) -> String {
        switch self {
        case .month: String(localized: "\(change) in 1 month", comment: "W03: a change over the range, such as +9,5 kg in 1 month.")
        case .threeMonths: String(localized: "\(change) in 3 months", comment: "W03: a change over the range, such as +9,5 kg in 3 months.")
        case .sixMonths: String(localized: "\(change) in 6 months", comment: "W03: a change over the range, such as +9,5 kg in 6 months.")
        case .year: String(localized: "\(change) in 1 year", comment: "W03: a change over the range, such as +9,5 kg in 1 year.")
        case .all: String(localized: "\(change) across all sessions", comment: "W03: a change over every session, such as +9,5 kg across all sessions.")
        }
    }
}

// MARK: - Chart

/// The line with its points, the dashed trend, the latest point highlighted;
/// drag to scrub. One accessibility element with a text summary; adjusting it
/// steps through the points.
private struct StrengthProgressChart: View {
    let points: [ProgressPoint]
    let trend: TrendLine?
    @Binding var selectedDate: Date?
    let summary: String
    let selectionValue: (ProgressPoint) -> String
    let xFormat: Date.FormatStyle

    @ScaledMetric(relativeTo: .body) private var height: CGFloat = 220

    var body: some View {
        let selected = selectedPoint
        let latest = points.last
        let values = points.map(\.valueKg) + (trend.map { [$0.start.valueKg, $0.end.valueKg] } ?? [])
        let low = values.min() ?? 0
        let high = values.max() ?? 1
        let pad = max((high - low) * 0.15, 1)

        Chart {
            ForEach(Array(points.enumerated()), id: \.offset) { _, point in
                LineMark(x: .value("Date", point.date), y: .value("Value", point.valueKg), series: .value("Series", "value"))
                    .foregroundStyle(VESSColor.activity)
                    .lineStyle(StrokeStyle(lineWidth: 1.75, lineCap: .round, lineJoin: .round))
                if point != latest {
                    PointMark(x: .value("Date", point.date), y: .value("Value", point.valueKg))
                        .foregroundStyle(VESSColor.activity)
                        .symbolSize(24)
                }
            }
            if let trend {
                LineMark(x: .value("Date", trend.start.date), y: .value("Value", trend.start.valueKg), series: .value("Series", "trend"))
                    .foregroundStyle(VESSColor.tertiaryText)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 4]))
                LineMark(x: .value("Date", trend.end.date), y: .value("Value", trend.end.valueKg), series: .value("Series", "trend"))
                    .foregroundStyle(VESSColor.tertiaryText)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 4]))
            }
            if let latest {
                PointMark(x: .value("Date", latest.date), y: .value("Value", latest.valueKg))
                    .foregroundStyle(VESSColor.statusOptimal)
                    .symbolSize(70)
            }
            if let selected {
                RuleMark(x: .value("Date", selected.date))
                    .foregroundStyle(VESSColor.decorative)
                    .lineStyle(StrokeStyle(lineWidth: 1))
                PointMark(x: .value("Date", selected.date), y: .value("Value", selected.valueKg))
                    .foregroundStyle(VESSColor.text)
                    .symbolSize(70)
            }
        }
        .chartXSelection(value: $selectedDate)
        .chartYScale(domain: (low - pad)...(high + pad))
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 3)) { _ in
                AxisValueLabel(format: xFormat)
                    .foregroundStyle(VESSColor.tertiaryText)
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { value in
                AxisGridLine().foregroundStyle(VESSColor.chartGuide)
                AxisValueLabel {
                    if let number = value.as(Double.self) {
                        Text(verbatim: VESSFormat.number(number, fractionLength: 0...0))
                            .vessTextStyle(.caption)
                            .foregroundStyle(VESSColor.tertiaryText)
                    }
                }
            }
        }
        .chartPlotStyle { plot in plot.modifier(LineDrawReveal()) }
        .frame(height: height)
        // Axis labels stop growing at the largest sizes, like the Energy chart.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .vessHaptic(.selection, trigger: selected?.date)
        // Swift Charts exposes its marks as separate elements; one summary replaces them.
        .accessibilityRepresentation {
            Text(verbatim: summary)
                .accessibilityValue(Text(verbatim: selected.map { "\(selectionValue($0)), \($0.date.formatted(.dateTime.day().month(.wide)))" } ?? ""))
                .accessibilityAdjustableAction(adjust)
                .accessibilityIdentifier("strength.detail.chart")
        }
    }

    private var selectedPoint: ProgressPoint? {
        guard let selectedDate else { return nil }
        return points.min { abs($0.date.timeIntervalSince(selectedDate)) < abs($1.date.timeIntervalSince(selectedDate)) }
    }

    /// VoiceOver's swipe up and down moves through the sessions.
    private func adjust(_ direction: AccessibilityAdjustmentDirection) {
        let index = selectedPoint.flatMap { points.firstIndex(of: $0) } ?? (points.count - 1)
        switch direction {
        case .increment: selectedDate = points[min(index + 1, points.count - 1)].date
        case .decrement: selectedDate = points[max(index - 1, 0)].date
        @unknown default: break
        }
    }
}

// MARK: - Info

private struct StrengthExerciseInfoSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: VESSSpacing.lg) {
                    Text("How this is estimated")
                        .vessTextStyle(.editorialM)
                        .foregroundStyle(VESSColor.text)
                    item("Estimated 1RM", "The Epley formula turns a set into the weight you might lift once: weight × (1 + reps ÷ 30). It uses working sets of 1 to 12 reps and not warm-ups. It's an estimate from your sets, not a tested maximum.")
                    item("Heaviest", "The heaviest weight in a working set.")
                    item("Volume", "Weight × reps over the working sets. From 6 months on, it adds up each week or month.")
                    item("The dashed line", "A straight line fitted through the points, to show the direction. It isn't a forecast.")
                    Text("These numbers describe what you logged. They aren't advice.")
                        .vessTextStyle(.bodyS)
                        .foregroundStyle(VESSColor.secondaryText)
                }
                .padding(VESSSpacing.screenInset)
            }
            .background(VESSColor.card)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    VESSSheetCloseButton { dismiss() }
                }
                .vessSharedBackgroundHidden()
            }
        }
        .presentationDetents([.medium, .large])
        .presentationCornerRadius(VESSRadius.sheet)
    }

    private func item(_ title: LocalizedStringResource, _ text: LocalizedStringResource) -> some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
            Text(title)
                .vessTextStyle(.labelCaps)
                .foregroundStyle(VESSColor.text)
            Text(text)
                .vessTextStyle(.bodyM)
                .foregroundStyle(VESSColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Sheet

/// W03 as a sheet with its own stack, from the session and the exercise picker.
struct StrengthExerciseDetailSheet: View {
    let exerciseId: String
    let exerciseName: String

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            StrengthExerciseDetailView(exerciseId: exerciseId, exerciseName: exerciseName, inSheet: true)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        VESSSheetCloseButton { dismiss() }
                    }
                    .vessSharedBackgroundHidden()
                }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(VESSRadius.sheet)
        .presentationBackground(VESSColor.card)
    }
}

#if DEBUG
#Preview("Exercise detail") {
    NavigationStack {
        StrengthExerciseDetailView(exerciseId: "bench-press", exerciseName: "Bench press")
    }
    .previewEnvironment(LocalStore.preview())
    .preferredColorScheme(.dark)
}
#endif

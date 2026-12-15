import Charts
import SwiftUI

/// You › Weight: the latest weight, then the weighings over 7, 30 or 90
/// days as dots with a smoothed trend line through them (`WeightTrend`).
/// Facts only: the change in kilograms, no verdict, no goal. During
/// pregnancy only the latest weight shows, no trend and no change.
struct WeightDetailView: View {
    @Environment(LocalStore.self) private var store
    @Environment(HealthDataStore.self) private var health

    @State private var period: WeightTrend.Period = .month

    private let calendar = Calendar.current

    var body: some View {
        let now = AppClock.now
        ScrollView {
            if let profile = store.profile {
                let history = health.state.snapshot?.weightHistory ?? []
                let latest = health.state.snapshot?.latestWeight
                let kilograms = BodyRules.weight(profile: profile, health: latest)
                let fromHealth = latest.map { $0.measuredAt > profile.updatedAt } ?? false
                VStack(alignment: .leading, spacing: VESSSpacing.section) {
                    VESSMetric(
                        value: Text(verbatim: VESSFormat.quantity(kilograms)),
                        context: fromHealth
                            ? Text("kg · Apple Health, \(latest?.measuredAt ?? now, format: .dateTime.day().month(.abbreviated))")
                            : Text("kg · from your profile"),
                        style: .displayL,
                        contextStyle: .bodyM
                    )
                    .foregroundStyle(VESSColor.text)
                    .accessibilityElement(children: .combine)

                    if WeightTrend.shows(profile: profile) {
                        trend(history, now: now)
                    }

                    VESSRowGroup {
                        NavigationLink(value: ProfileRoute.body) {
                            VESSListRow(systemImage: "figure.stand",
                                        title: BodyRules.showsBMI(profile: profile, now: now, calendar: calendar) ? Text("Body & BMI") : Text("Body"))
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("weight.body")
                    }

                    ActivityFootnote(text: WeightTrend.shows(profile: profile)
                        ? Text("Weighings come from Apple Health. The line is a 7-day average: each point averages your weighings from the 7 days before it, so one day's reading moves it less.")
                        : Text("Weight trends are hidden during pregnancy."))
                }
                .padding(.horizontal, VESSSpacing.screenInset)
                .padding(.vertical, VESSSpacing.lg)
            }
        }
        .vessScreenBackground()
        .vessDetailTitle("Weight")
        .vessHidesTabBar()
    }

    @ViewBuilder
    private func trend(_ history: [BodyMassSample], now: Date) -> some View {
        let weighings = WeightTrend.weighings(history, in: period, now: now, calendar: calendar)
        let line = WeightTrend.line(history, in: period, now: now, calendar: calendar)
        let change = WeightTrend.change(history, in: period, now: now, calendar: calendar)
        VStack(alignment: .leading, spacing: VESSSpacing.md) {
            VESSSegmented(selection: $period, options: [
                (value: .week, title: "7 days"),
                (value: .month, title: "30 days"),
                (value: .quarter, title: "90 days"),
            ])
            .accessibilityIdentifier("weight.period")
            if weighings.isEmpty {
                Text("No weighings in Apple Health in this period.")
                    .vessTextStyle(.bodyM)
                    .foregroundStyle(VESSColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                WeightTrendChart(weighings: weighings, line: line,
                                 start: WeightTrend.start(of: period, now: now, calendar: calendar), end: now)
                legend
                changeText(change)
                    .vessTextStyle(.bodyM)
                    .foregroundStyle(VESSColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("weight.change")
            }
        }
    }

    /// "Weighings" as a dot, "7-day average" as a line.
    private var legend: some View {
        HStack(spacing: VESSSpacing.md) {
            HStack(spacing: VESSSpacing.xs) {
                Circle().fill(VESSColor.secondaryText).frame(width: 6, height: 6)
                Text("Weighings")
            }
            HStack(spacing: VESSSpacing.xs) {
                Capsule().fill(VESSColor.text).frame(width: 14, height: 2)
                Text("7-day average")
            }
        }
        .vessTextStyle(.caption)
        .foregroundStyle(VESSColor.secondaryText)
        .accessibilityHidden(true)
    }

    /// "30-day trend: −0.6 kg", or why there's none.
    private func changeText(_ change: Double?) -> Text {
        guard let change else { return Text("A trend appears once there are weighings on two different days in this period.") }
        if abs(change) < 0.05 { return Text("\(period.days)-day trend: no change") }
        let value = change.formatted(.number.precision(.fractionLength(1)).sign(strategy: .always(includingZero: false)))
        return Text("\(period.days)-day trend: \(value)\u{00A0}kg")
    }
}

/// Weighings as dots and the trend as a line over the period. Decorative
/// for VoiceOver; the screen states the change.
private struct WeightTrendChart: View {
    let weighings: [BodyMassSample]
    let line: [TimedValue]
    let start: Date
    let end: Date

    @ScaledMetric(relativeTo: .body) private var height: CGFloat = 180

    var body: some View {
        let values = weighings.map(\.kilograms) + line.map(\.value)
        let low = ((values.min() ?? 0) - 0.5).rounded(.down)
        let high = ((values.max() ?? 0) + 0.5).rounded(.up)
        Chart {
            // By position: two sources can share a timestamp.
            ForEach(Array(weighings.enumerated()), id: \.offset) { _, sample in
                PointMark(x: .value("Day", sample.measuredAt), y: .value("Weight", sample.kilograms))
                    .foregroundStyle(VESSColor.secondaryText)
                    .symbolSize(24)
            }
            ForEach(Array(line.enumerated()), id: \.offset) { _, point in
                LineMark(x: .value("Day", point.date), y: .value("Trend", point.value))
                    .foregroundStyle(VESSColor.text)
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.monotone)
            }
        }
        .chartXScale(domain: start...end)
        .chartYScale(domain: low...high)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                AxisValueLabel(format: .dateTime.day().month(.abbreviated))
                    .foregroundStyle(VESSColor.tertiaryText)
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { value in
                AxisGridLine().foregroundStyle(VESSColor.chartGuide)
                AxisValueLabel {
                    if let kg = value.as(Double.self) {
                        Text(verbatim: VESSFormat.quantity(kg))
                            .vessTextStyle(.caption)
                            .foregroundStyle(VESSColor.tertiaryText)
                    }
                }
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

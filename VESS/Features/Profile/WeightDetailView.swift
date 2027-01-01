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
                let fromHealth = BodyRules.isFromHealth(profile: profile, health: latest)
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
                    .vessOnBand()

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
                    .vessRowStyle(.cards)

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
                trendCard(weighings: weighings, line: line, change: change, now: now)
                    .id(period)
                legend
            }
        }
    }

    /// The 7-day average as a line over the weighings. The headline is the
    /// latest average with the change over the period; scrubbing shows the
    /// average on that day.
    private func trendCard(weighings: [BodyMassSample], line: [TimedValue], change: Double?, now: Date) -> some View {
        let series = VESSChartSeries(
            points: line.map { VESSChartPoint(date: $0.date, value: $0.value) },
            style: .line,
            xAxis: .dates,
            xDomain: WeightTrend.start(of: period, now: now, calendar: calendar)...now,
            yDomain: Self.yDomain(weighings.map(\.kilograms) + line.map(\.value)),
            interpolation: .monotone,
            scatter: weighings.map { VESSChartPoint(date: $0.measuredAt, value: $0.kilograms) },
            axisLabel: VESSFormat.quantity
        )
        return VESSChartCard(
            title: Text("7-day average"),
            hue: VESSColor.text,
            series: series,
            summary: changeText(change)
        ) { selected in
            let kilograms = selected?.value ?? line.last?.value ?? weighings.last?.kilograms ?? 0
            return VESSChartHeadline(
                value: VESSFormat.quantity(kilograms),
                unit: String(localized: "kg"),
                caption: selected.map { Text("7-day average · \(Text($0.date, format: .dateTime.weekday(.wide).day().month(.abbreviated)))") }
                    ?? changeText(change)
            )
        }
        .accessibilityIdentifier("weight.change")
    }

    /// Whole kilos around the values, half a kilo of room on each side.
    private static func yDomain(_ values: [Double]) -> ClosedRange<Double> {
        let low = ((values.min() ?? 0) - 0.5).rounded(.down)
        let high = ((values.max() ?? 0) + 0.5).rounded(.up)
        return low...max(high, low + 1)
    }

    /// "Weighings" as a dot, "7-day average" as a line.
    private var legend: some View {
        HStack(spacing: VESSSpacing.md) {
            HStack(spacing: VESSSpacing.xs) {
                Circle().fill(VESSColor.tertiaryText).frame(width: VESSSize.legendDot, height: VESSSize.legendDot)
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
        // The true minus sign, as on Strength.
        let value = (change > 0 ? "+" : "\u{2212}") + VESSFormat.number(abs(change), fractionLength: 1...1)
        return Text("\(period.days)-day trend: \(value)\u{00A0}kg")
    }
}

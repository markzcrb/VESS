import Charts
import SwiftUI

/// A stat card: a title with its change against the previous period, the
/// value with its unit and a sparkline. The change is never red: up is the
/// positive tone, down and no change are plain secondary text, and a card
/// without a comparison shows nothing there. VoiceOver reads one element:
/// the title, then the value with the change in words.
struct VESSSparklineCard: View {
    struct Change {
        /// "+18 %", "−0,9", "±0".
        let text: String
        let isUp: Bool
    }

    let title: LocalizedStringResource
    /// "48 210".
    let value: String
    /// "kg", "a week".
    let unit: LocalizedStringResource
    var change: Change?
    /// One value per week or month, oldest first.
    let series: [Double]
    /// "48 210 kg, up 18 percent on the previous period".
    let spokenValue: String

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VESSCard(padding: VESSSpacing.md) {
            VStack(alignment: .leading, spacing: VESSSpacing.xs) {
                header
                VESSMetric(value: Text(verbatim: value), context: Text(unit), style: .metric, contextStyle: .caption, spacing: VESSSpacing.xxs)
                    .foregroundStyle(VESSColor.text)
                VESSSparkline(series: series)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text(verbatim: spokenValue))
    }

    /// Title and change side by side; stacked when they don't fit.
    private var header: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: VESSSpacing.xs) {
                titleText
                Spacer(minLength: VESSSpacing.xxs)
                changeText
            }
            VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                titleText
                changeText
            }
        }
    }

    private var titleText: some View {
        Text(title)
            .vessTextStyle(.bodyS)
            .foregroundStyle(VESSColor.secondaryText)
    }

    @ViewBuilder
    private var changeText: some View {
        if let change {
            Text(verbatim: change.text)
                .vessTextStyle(.bodyS)
                .foregroundStyle(change.isUp ? VESSColor.statusOptimalText : VESSColor.secondaryText)
        }
    }
}

/// A small line over a series, with its last value marked. No axes.
struct VESSSparkline: View {
    let series: [Double]

    @ScaledMetric(relativeTo: .body) private var height: CGFloat = 48

    var body: some View {
        let low = series.min() ?? 0
        let high = series.max() ?? 1
        let pad = max((high - low) * 0.1, 0.5)

        Chart {
            ForEach(Array(series.enumerated()), id: \.offset) { index, value in
                LineMark(x: .value("Index", index), y: .value("Value", value))
                    .foregroundStyle(VESSColor.activity)
                    .lineStyle(StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
            }
            if let last = series.last {
                PointMark(x: .value("Index", series.count - 1), y: .value("Value", last))
                    .foregroundStyle(VESSColor.activity)
                    .symbolSize(24)
            }
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartYScale(domain: (low - pad)...(high + pad))
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// A share as a bar: name, bar and percent, such as sets by muscle group.
/// Stacked at accessibility sizes so the name never breaks.
struct VESSShareRow: View {
    let name: LocalizedStringResource
    /// 0...1.
    let share: Double
    /// "26 %".
    let percent: String

    @ScaledMetric(relativeTo: .body) private var barHeight: CGFloat = 6
    @ScaledMetric(relativeTo: .body) private var nameWidth: CGFloat = 96
    @ScaledMetric(relativeTo: .body) private var percentWidth: CGFloat = 44
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                    HStack(alignment: .firstTextBaseline) {
                        nameText
                        Spacer(minLength: VESSSpacing.xs)
                        percentText
                    }
                    bar
                }
            } else {
                HStack(spacing: VESSSpacing.sm) {
                    nameText.frame(width: nameWidth, alignment: .leading)
                    bar
                    percentText.frame(minWidth: percentWidth, alignment: .trailing)
                }
            }
        }
        .padding(.vertical, VESSSpacing.xs)
        .frame(minHeight: VESSHitTarget.minimum)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(name))
        .accessibilityValue(Text(verbatim: percent))
    }

    private var nameText: some View {
        Text(name)
            .vessTextStyle(.bodyM)
            .foregroundStyle(VESSColor.text)
    }

    private var percentText: some View {
        Text(verbatim: percent)
            .vessTextStyle(.bodyM)
            .foregroundStyle(VESSColor.secondaryText)
            .lineLimit(1)
    }

    private var bar: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(VESSColor.chartTrack)
                Capsule()
                    .fill(VESSColor.activity)
                    .frame(width: proxy.size.width * min(max(share, 0), 1))
            }
        }
        .frame(height: barHeight)
        .accessibilityHidden(true)
    }
}

#if DEBUG
#Preview("Sparkline card and share row") {
    VStack(spacing: VESSSpacing.md) {
        VESSSparklineCard(title: "Volume", value: "48 210", unit: "kg", change: .init(text: "+18 %", isUp: true),
                          series: [3, 4, 3.5, 5, 6, 5.5, 7, 8], spokenValue: "48 210 kg, up 18 percent on the previous period")
        VESSShareRow(name: "Chest", share: 0.26, percent: "26 %")
    }
    .padding(VESSSpacing.screenInset)
    .background(VESSColor.background)
    .preferredColorScheme(.dark)
}
#endif

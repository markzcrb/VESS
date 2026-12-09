import SwiftUI

/// A stat card: a title with its change against the previous period, the
/// value with its unit and a sparkline. The change is plain secondary text
/// whichever way it goes (no green, no red), and a card without a comparison
/// shows nothing there. VoiceOver reads one element:
/// the title, then the value with the change in words.
struct VESSSparklineCard: View {
    struct Change {
        /// "+18 %", "−0,9", "±0".
        let text: String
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
                .foregroundStyle(VESSColor.secondaryText)
        }
    }
}

/// A small line over a series, with its last value marked. No axes. Drawn,
/// not charted: Swift Charts exposes one accessibility child per point, and
/// the card already speaks the summary as one element.
struct VESSSparkline: View {
    let series: [Double]

    @ScaledMetric(relativeTo: .body) private var height: CGFloat = 48
    private let lineWidth: CGFloat = 1.5
    private let dotDiameter: CGFloat = 5

    var body: some View {
        Canvas { context, size in
            let points = Self.points(of: series, in: size, inset: dotDiameter)
            guard let last = points.last else { return }
            if points.count > 1 {
                var line = Path()
                line.addLines(points)
                context.stroke(line, with: .color(VESSColor.activity),
                               style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
            }
            let dot = CGRect(x: last.x - dotDiameter / 2, y: last.y - dotDiameter / 2, width: dotDiameter, height: dotDiameter)
            context.fill(Path(ellipseIn: dot), with: .color(VESSColor.activity))
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }

    /// The series scaled into `size`, oldest on the left. A flat series sits
    /// on the middle line; one value sits at the right end.
    static func points(of series: [Double], in size: CGSize, inset: CGFloat) -> [CGPoint] {
        guard let low = series.min(), let high = series.max() else { return [] }
        let width = max(size.width - 2 * inset, 0)
        let heightRange = max(size.height - 2 * inset, 0)
        let span = high - low
        return series.enumerated().map { index, value in
            let x = series.count > 1 ? inset + width * CGFloat(index) / CGFloat(series.count - 1) : size.width - inset
            let y = span > 0 ? inset + heightRange * (1 - CGFloat((value - low) / span)) : size.height / 2
            return CGPoint(x: x, y: y)
        }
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
        VESSSparklineCard(title: "Volume", value: "48 210", unit: "kg", change: .init(text: "+18 %"),
                          series: [3, 4, 3.5, 5, 6, 5.5, 7, 8], spokenValue: "48 210 kg, up 18 percent on the previous period")
        VESSShareRow(name: "Chest", share: 0.26, percent: "26 %")
    }
    .padding(VESSSpacing.screenInset)
    .background(VESSColor.background)
    .preferredColorScheme(.dark)
}
#endif

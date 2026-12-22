import SwiftUI

/// A My statistics card on You: a metric icon and tracked-caps title, a big
/// rounded number with its unit near its size but paler, one line
/// below it, and a tiny chart. Tiles (two side by side) put the chart under
/// the number; wide cards put it on the right. Without data the card says so
/// in a short line and, at most, offers one action in the link accent; it
/// never shows zeros standing in for data. The card is borderless: it sits
/// on the canvas by tone, with soft elevation in light mode only.
///
/// `small`, `medium` and `large` are the overhaul's sizes (opt-in; `tile`
/// and `wide` render as before): the number in `VESSNumberWithUnit`
/// (`displayS`, or `display` for large) with its unit at 60 %, a 12 pt caps
/// header, a borderless card that sits on the canvas by tone (soft
/// elevation in light mode only), and the empty-state action set like
/// `VESSTextLink`. Small stacks like a tile, medium sits like a wide card,
/// large puts a hero number over a taller chart.
///
/// The whole card is one button and one VoiceOver element; the chart is
/// decorative and `accessibilityLabel` states the facts. At accessibility
/// sizes the chart goes and the number wraps rather than shrinking.
struct VESSStatCard<Chart: View>: View {
    enum Layout {
        /// Half width: header, number, chart, detail.
        case tile
        /// Full width: the number and detail on the left, the chart on the right.
        case wide
        /// Overhaul, half width: header, number, chart, detail.
        case small
        /// Overhaul, full width: number and detail on the left, chart on the right.
        case medium
        /// Overhaul, full width: a `display` number, a taller chart, detail.
        case large

        fileprivate var isOverhaul: Bool {
            switch self {
            case .tile, .wide: false
            case .small, .medium, .large: true
            }
        }
    }

    /// Small labels under a tile's chart: bedtime and wake at the two ends,
    /// or equal columns from the leading edge (hours 0 6 12 18).
    enum ChartAxis {
        case ends(Text, Text)
        case columns([Text])
    }

    enum Content {
        case value(VESSStatValue, detail: Text?)
        /// `message` says what's missing; `action` names the one thing to do.
        case empty(message: Text?, action: Text?)
    }

    let systemImage: String
    let title: LocalizedStringResource
    /// The metric hue, on the icon only. The chart passes its own.
    var tint: Color = VESSColor.secondaryText
    var layout: Layout = .wide
    let content: Content
    let accessibilityLabel: Text
    /// What the chart shows, read as the card's VoiceOver value (the card is
    /// one element, so the chart's own label is never reached).
    var chartSummary: Text? = nil
    /// Tile only: labels under the chart, gone with it at accessibility sizes.
    var chartAxis: ChartAxis? = nil
    let action: () -> Void
    @ViewBuilder var chart: Chart

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var tileChartHeight: CGFloat = 40
    @ScaledMetric(relativeTo: .body) private var wideChartWidth: CGFloat = 92
    @ScaledMetric(relativeTo: .body) private var wideChartHeight: CGFloat = 40
    /// The small chart at the bottom right of a wide card.
    @ScaledMetric(relativeTo: .body) private var cornerChartWidth: CGFloat = 56
    @ScaledMetric(relativeTo: .body) private var cornerChartHeight: CGFloat = 44
    @ScaledMetric(relativeTo: .body) private var largeChartHeight: CGFloat = 64

    var body: some View {
        Button(action: action) {
            if layout.isOverhaul {
                overhaulCard
            } else {
                card
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityValue(chartSummary ?? Text(verbatim: ""))
        .accessibilityAddTraits(.isButton)
    }

    private var hasValue: Bool {
        if case .value = content { return true }
        return false
    }

    // MARK: Tile and wide

    private var card: some View {
        let shape = RoundedRectangle(cornerRadius: VESSRadius.large, style: .continuous)
        return VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            header
            if layout == .wide && !showsChartBelow {
                HStack(alignment: .bottom, spacing: VESSSpacing.md) {
                    main
                    Spacer(minLength: 0)
                    if hasValue {
                        chart.frame(width: cornerChartWidth, height: cornerChartHeight)
                    }
                }
            } else {
                main
            }
        }
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(VESSSpacing.sm)
        // The shadow belongs to the card shape only, not to every text layer.
        .background { shape.fill(VESSColor.card).vessElevation() }
        .contentShape(shape)
    }

    /// Tiles, and every card at accessibility sizes, stack their content.
    private var showsChartBelow: Bool {
        layout == .tile || dynamicTypeSize.isAccessibilitySize
    }

    private var header: some View {
        HStack(spacing: VESSSpacing.xs - 2) {
            Image(systemName: systemImage)
                .font(.caption)
                .foregroundStyle(tint)
            Text(title)
                .vessTextStyle(.labelCapsS)
                .foregroundStyle(VESSColor.secondaryText)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
            Spacer(minLength: 0)
            // Full-width cards only; tiles go without.
            if layout == .wide {
                Image(systemName: "chevron.right")
                    .vessTextStyle(.chevronS)
                    .foregroundStyle(VESSColor.tertiaryText)
                    .accessibilityHidden(true)
            }
        }
    }

    @ViewBuilder
    private var main: some View {
        switch content {
        case .value(let value, let detail):
            // Wide cards set the goal line tight under the value.
            VStack(alignment: .leading, spacing: layout == .wide ? VESSSpacing.xxs : VESSSpacing.xs) {
                value
                // Decorative and small: gone at accessibility sizes.
                if layout == .tile && !dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                        chart.frame(maxWidth: .infinity).frame(height: tileChartHeight)
                        axis
                    }
                }
                detail?
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        case .empty(nil, let actionTitle?) where layout == .wide && !dynamicTypeSize.isAccessibilitySize:
            wideActionOnly(actionTitle)
        case .empty(let message, let actionTitle):
            VStack(alignment: .leading, spacing: VESSSpacing.xs) {
                message?
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                // The look of `VESSTextLink`; the card itself is the button.
                if let actionTitle {
                    Text("\(actionTitle)\u{00A0}\(Image(systemName: "arrow.right"))")
                        .vessTextStyle(.bodyM)
                        .foregroundStyle(VESSColor.accent)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(minHeight: VESSHitTarget.minimum, alignment: .leading)
                }
            }
        }
    }

    /// A wide card with only an action ("Start a workout") keeps the height
    /// of a wide card with a value: an empty value row, then the link where
    /// the goal line sits. The link sits on that line without growing it
    /// (the whole card is the 44 pt target).
    private func wideActionOnly(_ actionTitle: Text) -> some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
            VESSStatValue(text: "0", numbers: ["0"]).hidden()
            Text(verbatim: "0")
                .vessTextStyle(.bodyS)
                .hidden()
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .leading) {
                    Text("\(actionTitle)\u{00A0}\(Image(systemName: "arrow.right"))")
                        .vessTextStyle(.bodyM)
                        .foregroundStyle(VESSColor.accent)
                        .lineLimit(1)
                        .fixedSize(horizontal: false, vertical: true)
                }
        }
    }

    @ViewBuilder
    private var axis: some View {
        switch chartAxis {
        case .ends(let leading, let trailing):
            HStack(spacing: VESSSpacing.xs) {
                leading
                Spacer(minLength: 0)
                trailing
            }
            .modifier(AxisLabelStyle())
        case .columns(let labels):
            HStack(spacing: 0) {
                ForEach(Array(labels.enumerated()), id: \.offset) { _, label in
                    label.frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .modifier(AxisLabelStyle())
        case nil:
            EmptyView()
        }
    }

    // MARK: Small, medium and large

    private var overhaulCard: some View {
        let shape = RoundedRectangle(cornerRadius: VESSRadius.card, style: .continuous)
        return VStack(alignment: .leading, spacing: VESSSpacing.xs) {
            overhaulHeader
            if layout == .medium && hasValue && !dynamicTypeSize.isAccessibilitySize {
                HStack(alignment: .bottom, spacing: VESSSpacing.md) {
                    overhaulMain
                    Spacer(minLength: 0)
                    chart.frame(width: wideChartWidth, height: wideChartHeight)
                }
            } else {
                overhaulMain
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(VESSSpacing.md)
        // The shadow belongs to the card shape only, not to every text layer.
        .background { shape.fill(VESSColor.card).vessElevation() }
        .contentShape(shape)
    }

    private var overhaulHeader: some View {
        HStack(spacing: VESSSpacing.xxs) {
            Image(systemName: systemImage)
                .font(.caption.weight(.semibold))
                .foregroundStyle(tint)
            Text(title)
                .vessTextStyle(.labelCaps)
                .foregroundStyle(VESSColor.secondaryText)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
            Spacer(minLength: VESSSpacing.xxs)
            Image(systemName: "chevron.right")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(VESSColor.tertiaryText)
        }
    }

    /// Small and large stack the chart under the number; medium puts it
    /// beside. Decorative: gone at accessibility sizes.
    private var chartBelowHeight: CGFloat? {
        guard !dynamicTypeSize.isAccessibilitySize else { return nil }
        switch layout {
        case .small: return tileChartHeight
        case .large: return largeChartHeight
        case .tile, .wide, .medium: return nil
        }
    }

    @ViewBuilder
    private var overhaulMain: some View {
        switch content {
        case .value(let value, let detail):
            VStack(alignment: .leading, spacing: VESSSpacing.xs) {
                VESSNumberWithUnit(value.text, numbers: value.numbers, style: layout == .large ? .display : .displayS)
                if let chartBelowHeight {
                    chart.frame(maxWidth: .infinity).frame(height: chartBelowHeight)
                }
                detail?
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        case .empty(let message, let actionTitle):
            VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                message?
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                // Set like `VESSTextLink`; the card itself is the button.
                if let actionTitle {
                    Text("\(actionTitle) \(Image(systemName: "arrow.right"))")
                        .vessTextStyle(.bodyM)
                        .foregroundStyle(VESSColor.accent)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

/// A tile's chart axis labels: caption, secondary, one line each.
private struct AxisLabelStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .vessTextStyle(.caption)
            .foregroundStyle(VESSColor.secondaryText)
            .lineLimit(1)
            .accessibilityHidden(true)
    }
}

/// A stat card's figure: the whole localized phrase ("11 570 steps",
/// "7 h 12 min") with the numbers in it set large and the rest as the unit.
/// One phrase, so word order stays the translator's; it wraps between
/// words at large sizes and never shrinks.
struct VESSStatValue: View {
    /// The whole phrase, from the string catalog.
    let text: String
    /// The numbers inside `text`, in order, to set large.
    let numbers: [String]

    @ScaledMetric(relativeTo: .title2) private var valueSize: CGFloat = VESSTextStyle.statCardValue.spec.size
    @ScaledMetric(relativeTo: .title2) private var unitSize: CGFloat = VESSTextStyle.statCardUnit.spec.size
    @ScaledMetric(relativeTo: .title2) private var compactUnitSize: CGFloat = VESSTextStyle.statCardUnitCompact.spec.size

    var body: some View {
        // The unit near the number's size while the phrase fits on one line;
        // a size down where it would wrap (a half-width tile), wrapping
        // between words as before at accessibility sizes.
        ViewThatFits(in: .horizontal) {
            Text(attributed(unit: .statCardUnit, size: unitSize))
                .lineLimit(1)
            Text(attributed(unit: .statCardUnitCompact, size: compactUnitSize))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func attributed(unit: VESSTextStyle, size unitSize: CGFloat) -> AttributedString {
        let valueSpec = VESSTextStyle.statCardValue.spec
        let unitSpec = unit.spec
        var string = AttributedString(text)
        string.font = unitSpec.font(size: unitSize)
        string.foregroundColor = VESSColor.statUnitText
        string.tracking = unitSize * unitSpec.trackingPercent / 100
        var searchStart = string.startIndex
        for number in numbers {
            guard let range = string[searchStart...].range(of: number) else { continue }
            string[range].font = valueSpec.font(size: valueSize)
            string[range].foregroundColor = VESSColor.text
            string[range].tracking = valueSize * valueSpec.trackingPercent / 100
            searchStart = range.upperBound
        }
        return string
    }
}

// MARK: - Mini charts

/// Tiny bars, oldest first, scaled to the largest value. The last bar (today)
/// in `tint`, earlier ones muted; `nil` leaves the slot empty. Decorative.
struct VESSMiniBars: View {
    let values: [Double?]
    var tint: Color
    /// Every bar in `tint` instead of only the last.
    var highlightsAll = false

    var body: some View {
        Canvas { context, size in
            guard !values.isEmpty else { return }
            let high = max(values.compactMap { $0 }.max() ?? 0, 1)
            let slot = size.width / CGFloat(values.count)
            let barWidth = min(slot * 0.62, 7)
            for (index, value) in values.enumerated() {
                guard let value, value > 0 else { continue }
                let height = max(size.height * CGFloat(value / high), barWidth)
                let rect = CGRect(x: slot * CGFloat(index) + (slot - barWidth) / 2, y: size.height - height, width: barWidth, height: height)
                let isLast = index == values.count - 1
                context.fill(Path(roundedRect: rect, cornerRadius: barWidth / 2),
                             with: .color(highlightsAll || isLast ? tint : VESSColor.chartMuted))
            }
        }
        .accessibilityHidden(true)
    }
}

/// A tiny line, oldest first, evenly spaced, with the last value marked.
/// `nil` breaks the line (a day with nothing logged) unless `connectsGaps`.
/// Decorative.
struct VESSMiniLine: View {
    let values: [Double?]
    var tint: Color
    var connectsGaps = false

    private let lineWidth: CGFloat = 1.5
    private let dotDiameter: CGFloat = 6

    var body: some View {
        Canvas { context, size in
            let known = values.compactMap { $0 }
            guard let low = known.min(), let high = known.max(), values.count > 0 else { return }
            let inset = dotDiameter / 2
            let width = max(size.width - 2 * inset, 0)
            let height = max(size.height - 2 * inset, 0)
            let span = high - low
            func point(_ index: Int, _ value: Double) -> CGPoint {
                let x = values.count > 1 ? inset + width * CGFloat(index) / CGFloat(values.count - 1) : size.width - inset
                let y = span > 0 ? inset + height * (1 - CGFloat((value - low) / span)) : size.height / 2
                return CGPoint(x: x, y: y)
            }

            // A dashed guide at the middle, as quiet as the chart track.
            var guide = Path()
            guide.move(to: CGPoint(x: 0, y: size.height - inset))
            guide.addLine(to: CGPoint(x: size.width, y: size.height - inset))
            context.stroke(guide, with: .color(VESSColor.chartGuide), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))

            var line = Path()
            var lastPoint: CGPoint?
            var previousWasGap = true
            for (index, value) in values.enumerated() {
                guard let value else {
                    if !connectsGaps { previousWasGap = true }
                    continue
                }
                let current = point(index, value)
                if previousWasGap { line.move(to: current) } else { line.addLine(to: current) }
                previousWasGap = false
                lastPoint = current
            }
            context.stroke(line, with: .color(tint.opacity(0.6)),
                           style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
            // Lone days between gaps still show as small dots.
            for (index, value) in values.enumerated() {
                guard let value, !connectsGaps else { continue }
                let before = index > 0 ? values[index - 1] : nil
                let after = index + 1 < values.count ? values[index + 1] : nil
                if before == nil && after == nil {
                    let p = point(index, value)
                    context.fill(Path(ellipseIn: CGRect(x: p.x - 1.5, y: p.y - 1.5, width: 3, height: 3)), with: .color(tint.opacity(0.6)))
                }
            }
            if let lastPoint {
                let dot = CGRect(x: lastPoint.x - dotDiameter / 2, y: lastPoint.y - dotDiameter / 2, width: dotDiameter, height: dotDiameter)
                context.fill(Path(ellipseIn: dot), with: .color(tint))
            }
        }
        .accessibilityHidden(true)
    }
}

#if DEBUG
#Preview("Stat cards") {
    ScrollView {
        VStack(spacing: VESSSpacing.sm) {
            HStack(alignment: .top, spacing: VESSSpacing.sm) {
                VESSStatCard(systemImage: "bed.double.fill", title: "Sleep", tint: VESSColor.sleep, layout: .tile,
                             content: .value(VESSStatValue(text: "7\u{00A0}h 12\u{00A0}min", numbers: ["7", "12"]), detail: Text(verbatim: "11:04 PM – 6:58 AM")),
                             accessibilityLabel: Text(verbatim: "Sleep, 7 hours 12 minutes"), action: {}) {
                    VESSMiniBars(values: [3, 5, 4, 6, 2, 5, 4], tint: VESSColor.sleep, highlightsAll: true)
                }
                VESSStatCard(systemImage: "heart.fill", title: "Heart", tint: VESSColor.heart, layout: .tile,
                             content: .empty(message: Text(verbatim: "Steps, sleep and heart come from Apple Health."), action: Text(verbatim: "Connect Apple Health")),
                             accessibilityLabel: Text(verbatim: "Heart, connect Apple Health"), action: {}) {
                    EmptyView()
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            VESSStatCard(systemImage: "figure.walk", title: "Steps", tint: VESSColor.activity,
                         content: .value(VESSStatValue(text: "11\u{202F}570 steps", numbers: ["11\u{202F}570"]), detail: Text(verbatim: "Goal 7\u{202F}000 steps")),
                         accessibilityLabel: Text(verbatim: "Steps, 11 570, goal 7 000"), action: {}) {
                VESSMiniBars(values: [6200, 8100, nil, 7400, 9900, 5100, 11570], tint: VESSColor.activity)
            }
            VESSStatCard(systemImage: "fork.knife", title: "Nutrition", tint: VESSColor.calories,
                         content: .value(VESSStatValue(text: "1\u{202F}250 kcal", numbers: ["1\u{202F}250"]), detail: Text(verbatim: "of 1\u{202F}800 kcal · 84 g protein")),
                         accessibilityLabel: Text(verbatim: "Nutrition, 1 250 of 1 800 kcal"), action: {}) {
                VESSMiniLine(values: [1700, 1820, nil, 1650, 1900, 1750, 1250], tint: VESSColor.calories)
            }
        }
        .padding(VESSSpacing.screenInset)
    }
    .background(VESSColor.background)
    .preferredColorScheme(.dark)
}

/// The overhaul sizes, opt-in: small tiles, a medium card, a large card and
/// an empty state.
private struct VESSStatCardSizes: View {
    var body: some View {
        ScrollView {
            VStack(spacing: VESSSpacing.sm) {
                HStack(alignment: .top, spacing: VESSSpacing.sm) {
                    VESSStatCard(systemImage: "bed.double.fill", title: "Sleep", tint: VESSColor.sleep, layout: .small,
                                 content: .value(VESSStatValue(text: "7\u{00A0}h 12\u{00A0}min", numbers: ["7", "12"]), detail: Text(verbatim: "11:04 PM – 6:58 AM")),
                                 accessibilityLabel: Text(verbatim: "Sleep, 7 hours 12 minutes"), action: {}) {
                        VESSMiniBars(values: [3, 5, 4, 6, 2, 5, 4], tint: VESSColor.sleep, highlightsAll: true)
                    }
                    VESSStatCard(systemImage: "heart.fill", title: "Heart", tint: VESSColor.heart, layout: .small,
                                 content: .empty(message: Text(verbatim: "Steps, sleep and heart come from Apple Health."), action: Text(verbatim: "Connect Apple Health")),
                                 accessibilityLabel: Text(verbatim: "Heart, connect Apple Health"), action: {}) {
                        EmptyView()
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                VESSStatCard(systemImage: "figure.walk", title: "Steps", tint: VESSColor.activity, layout: .medium,
                             content: .value(VESSStatValue(text: "11\u{202F}570 steps", numbers: ["11\u{202F}570"]), detail: Text(verbatim: "Goal 7\u{202F}000 steps")),
                             accessibilityLabel: Text(verbatim: "Steps, 11 570, goal 7 000"), action: {}) {
                    VESSMiniBars(values: [6200, 8100, nil, 7400, 9900, 5100, 11570], tint: VESSColor.activity)
                }
                VESSStatCard(systemImage: "fork.knife", title: "Nutrition", tint: VESSColor.calories, layout: .large,
                             content: .value(VESSStatValue(text: "1\u{202F}250\u{00A0}kcal", numbers: ["1\u{202F}250"]), detail: Text(verbatim: "of 1\u{202F}800 kcal · 84 g protein")),
                             accessibilityLabel: Text(verbatim: "Nutrition, 1 250 of 1 800 kcal"), action: {}) {
                    VESSMiniLine(values: [1700, 1820, nil, 1650, 1900, 1750, 1250], tint: VESSColor.calories)
                }
            }
            .padding(VESSSpacing.screenInset)
        }
        .background(VESSColor.background)
    }
}

#Preview("Stat card sizes · Dark") {
    VESSStatCardSizes().preferredColorScheme(.dark)
}

#Preview("Stat card sizes · Light") {
    VESSStatCardSizes().preferredColorScheme(.light)
}

#Preview("Stat card sizes · AX5") {
    VESSStatCardSizes()
        .dynamicTypeSize(.accessibility5)
        .preferredColorScheme(.dark)
}
#endif

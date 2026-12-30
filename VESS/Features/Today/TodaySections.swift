import SwiftUI

// MARK: - Header

/// Date in tracked caps, the greeting, and the Coach entry.
struct TodayHeader: View {
    let date: Date
    let greeting: String
    var onCoach: (() -> Void)?

    var body: some View {
        HStack(alignment: .center, spacing: VESSSpacing.sm) {
            VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                Text(date, format: .dateTime.weekday(.wide).day().month(.wide))
                    .vessTextStyle(.labelCapsS)
                    .foregroundStyle(VESSColor.secondaryText)
                Text(greeting)
                    .vessTextStyle(.titleL)
                    .foregroundStyle(VESSColor.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            if let onCoach {
                VESSIconButton(systemImage: "bubble.left", label: "Coach", variant: .glass, action: onCoach)
            }
        }
    }
}

// MARK: - Metric strip

/// The user's rings, in their order, as a horizontal scroll that snaps to
/// ring edges, ending with an Edit ring. Each opens its detail; long-press
/// for Edit rings / Open details. A vertical list of rows at AX sizes.
struct TodayMetricStrip: View {
    let readings: [TodayRingReading]
    /// Apple Health is out of date: its rings are drawn at half opacity.
    var dimsHealth = false
    let onOpen: (TodayRing) -> Void
    let onEdit: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var position = ScrollPosition(edge: .leading)
    @State private var width: CGFloat = 0

    /// Four full rings after the leading margin and half of the fifth at
    /// the screen edge, which shows the strip scrolls.
    private static let fullRings: CGFloat = 4
    private static let margin = VESSSpacing.screenInset

    /// The ring's width in the strip (`VESSMetricStripItem` caps it at 64).
    @ScaledMetric(relativeTo: .body) private var scaledRing = VESSSize.stripRing
    private var ring: CGFloat { min(scaledRing, 64) }

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            // AX sizes: a vertical list of rows (J04).
            VStack(alignment: .leading, spacing: 0) {
                ForEach(readings) { reading in
                    Button { onOpen(reading.ring) } label: {
                        VESSMetricRow(systemImage: reading.ring.symbol, label: reading.ring.shortTitle, value: reading.valueWithUnit)
                            .opacity(dimsHealth && reading.ring.isHealth ? 0.5 : 1)
                            .contentShape(Rectangle())
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(Text(reading.ring.shortTitle))
                            .accessibilityValue(reading.spoken)
                    }
                    .buttonStyle(.plain)
                    .vessHairlineBottom()
                    .modifier(RingHint(ring: reading.ring))
                    .modifier(RingActions(reading: reading, onOpen: onOpen, onEdit: onEdit))
                    .modifier(HeroFuelOnly(ring: reading.ring))
                }
                Button("Edit rings", systemImage: "plus", action: onEdit)
                    .buttonStyle(.vessQuiet)
                    .accessibilityIdentifier("today.editRings")
            }
        } else {
            // `width` is the screen width (the strip runs past the margins), so
            // the fifth ring starts half a ring before the edge.
            let slot = width > 0 ? (width - Self.margin - ring / 2) / Self.fullRings : ring + VESSSpacing.xl
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: 0) {
                    ForEach(readings) { reading in
                        Button { onOpen(reading.ring) } label: {
                            VESSMetricStripItem(value: reading.value, label: reading.ring.shortTitle, progress: reading.progress,
                                                metric: reading.ring.metric, spokenValue: reading.spoken, band: reading.band,
                                                sweepDelay: sweepDelay(for: reading))
                                .opacity(dimsHealth && reading.ring.isHealth ? 0.5 : 1)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .modifier(RingHint(ring: reading.ring))
                        .modifier(RingActions(reading: reading, onOpen: onOpen, onEdit: onEdit))
                        .modifier(HeroFuelOnly(ring: reading.ring))
                        .accessibilityIdentifier("today.ring.\(reading.ring.rawValue)")
                        .frame(width: slot, alignment: .leading)
                    }
                    // Its own width, so it ends at the right margin.
                    TodayEditRingButton(action: onEdit)
                }
                .scrollTargetLayout()
            }
            .scrollIndicators(.hidden)
            .contentMargins(.leading, Self.margin, for: .scrollContent)
            // The last item stops at the right margin.
            .contentMargins(.trailing, Self.margin, for: .scrollContent)
            .scrollPosition($position)
            .modifier(RingSnapping(isOn: !reduceMotion))
            // Scrolls past the screen margins to the edges.
            .padding(.horizontal, -Self.margin)
            // Measured inside the screen margins; the strip spans the screen.
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 + 2 * Self.margin }
            // Back to the start each time Today opens.
            .onAppear { position.scrollTo(edge: .leading) }
        }
    }
}

extension TodayMetricStrip {
    /// Leading ring first, `VESSMotion.ringStagger` apart.
    private func sweepDelay(for reading: TodayRingReading) -> Double {
        Double(readings.firstIndex { $0.id == reading.id } ?? 0) * VESSMotion.ringStagger
    }
}

/// The strip only shows with the hero Fuel ring below it, so VoiceOver
/// reads Fuel once, on the hero; the strip's small Fuel ring is skipped.
private struct HeroFuelOnly: ViewModifier {
    let ring: TodayRing

    func body(content: Content) -> some View {
        content.accessibilityHidden(ring == .fuel)
    }
}

/// What a ring opens, for VoiceOver: Water opens Hydration.
private struct RingHint: ViewModifier {
    let ring: TodayRing

    func body(content: Content) -> some View {
        if ring == .water {
            content.accessibilityHint("Opens Hydration")
        } else {
            content
        }
    }
}

/// Long-press menu and the VoiceOver action on each ring.
private struct RingActions: ViewModifier {
    let reading: TodayRingReading
    let onOpen: (TodayRing) -> Void
    let onEdit: () -> Void

    func body(content: Content) -> some View {
        content
            .contextMenu {
                Button("Edit rings", systemImage: "slider.horizontal.3", action: onEdit)
                Button("Open details", systemImage: "chevron.right") { onOpen(reading.ring) }
            }
            .accessibilityAction(named: Text("Edit rings"), onEdit)
    }
}

/// Snaps to ring edges; free scrolling with Reduce Motion.
private struct RingSnapping: ViewModifier {
    let isOn: Bool

    func body(content: Content) -> some View {
        if isOn {
            content.scrollTargetBehavior(.viewAligned)
        } else {
            content
        }
    }
}

/// The strip's last item: a dashed ring with a plus.
struct TodayEditRingButton: View {
    let action: () -> Void

    @ScaledMetric(relativeTo: .body) private var scaledDiameter = VESSSize.stripRing

    var body: some View {
        Button(action: action) {
            VStack(spacing: VESSSpacing.xs) {
                Circle()
                    .strokeBorder(VESSColor.borderStrong, style: StrokeStyle(lineWidth: 1.5, dash: [3, 4]))
                    .overlay {
                        Image(systemName: "plus")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(VESSColor.secondaryText)
                    }
                    .frame(width: min(scaledDiameter, 64), height: min(scaledDiameter, 64))
                Text("Edit")
                    .vessTextStyle(.caption)
                    .foregroundStyle(VESSColor.secondaryText)
                    .lineLimit(1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Edit rings")
        .accessibilityIdentifier("today.editRings")
    }
}

// MARK: - Fuel ring

struct TodayFuelRing: View {
    let fuel: FuelScore?
    /// Breakfast, lunch and dinner are all logged.
    let mainMealsLogged: Bool
    /// F01 Fuel.
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            ring
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier("today.fuel")
        .accessibilityHint("Opens Fuel: what makes today's score. A summary of today's logging, not a health measurement.")
    }

    private var ring: some View {
        VESSScoreRing(
            value: fuel.map { "\($0.value)" } ?? "—",
            label: "Fuel",
            // "Building" while the day is still being logged.
            sublabel: mainMealsLogged ? Text("Main meals logged") : Text("Building"),
            progress: Double(fuel?.value ?? 0) / 100
        )
    }
}

// MARK: - Breakdown

/// Energy, protein, fibre and hydration so far, each with its trend versus
/// the prior 30 days when there is enough history (`TrendRule`). "—" before
/// anything is logged; fibre shows "—" when no logged food reports it. The
/// legend appears only when at least one trend is shown.
struct TodayBreakdown: View {
    struct Trends {
        var energy: Trend?
        var protein: Trend?
        var fibre: Trend?
        var hydration: Trend?

        var isEmpty: Bool { [energy, protein, fibre, hydration].allSatisfy { $0 == nil } }
    }

    let summary: DaySummary
    let hasLogged: Bool
    var trends = Trends()
    /// W01 Hydration.
    var onOpenHydration: (() -> Void)?

    var body: some View {
        VStack(spacing: VESSSpacing.sm + 2) {
            VESSRowGroup(staggered: true) {
                NavigationLink(value: FuelRoute.energy) {
                    VESSMetricRow(systemImage: "flame", label: "Energy", value: value(VESSFormat.calories(summary.consumed.calories)), trend: mark(trends.energy))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                NavigationLink(value: FuelRoute.macros) {
                    VESSMetricRow(systemImage: "fish", label: "Protein", value: value("\(VESSFormat.grams(summary.consumed.proteinGrams))\u{00A0}g"), trend: mark(trends.protein))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                // Macros has no fibre focus, so it opens as from Protein.
                NavigationLink(value: FuelRoute.macros) {
                    VESSMetricRow(systemImage: "leaf", label: "Fibre", value: summary.consumed.fiberGrams.map { value("\(VESSFormat.grams($0))\u{00A0}g") } ?? "—", trend: mark(trends.fibre))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens Macros")
                .accessibilityIdentifier("today.breakdown.fibre")
                Button { onOpenHydration?() } label: {
                    VESSMetricRow(
                        systemImage: "drop",
                        label: "Hydration",
                        value: summary.hydration.consumedMilliliters > 0
                            ? "\(VESSFormat.liters(fromMilliliters: summary.hydration.consumedMilliliters))\u{00A0}L"
                            : "—",
                        trend: mark(trends.hydration)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens Hydration")
                .accessibilityIdentifier("today.breakdown.hydration")
            }
            // Each metric its own card (Mark's call for these rows only;
            // the rest of Today stays hairline).
            .vessRowStyle(.cards)
            if hasLogged && !trends.isEmpty {
                VESSLegendChip()
                    .accessibilityIdentifier("today.legend")
            }
        }
    }

    private func mark(_ trend: Trend?) -> VESSTrend? {
        guard hasLogged else { return nil }
        return switch trend {
        case .up: .up
        case .down: .down
        case .flat: .flat
        case nil: nil
        }
    }

    private func value(_ text: String) -> String {
        hasLogged ? text : "—"
    }
}

// MARK: - Intake

/// Today's energy: the total, the target and what's left, then a 24-hour
/// strip with one bar per logged meal time.
struct TodayIntake: View {
    let summary: DaySummary
    let entries: [FoodLogEntry]
    let calendar: Calendar

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // At accessibility sizes the link goes under the header.
        let header = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout())

        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            header {
                VESSSectionHeader(title: "Intake today")
                NavigationLink(value: FuelRoute.energy) {
                    HStack(spacing: 2) {
                        Text("Energy")
                            .vessTextStyle(.bodyS)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(VESSColor.tertiaryText)
                            .accessibilityHidden(true)
                    }
                    .foregroundStyle(VESSColor.secondaryText)
                    .frame(minHeight: VESSHitTarget.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("today.openEnergy")
            }
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: VESSSpacing.xs) {
                    total
                    context
                }
                VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                    total
                    context
                }
            }
            .accessibilityElement(children: .combine)
            IntakeChart(entries: entries, total: summary.consumed.calories, calendar: calendar)
                .padding(.top, VESSSpacing.sm)
        }
    }

    private var total: some View {
        Text(VESSFormat.calories(summary.consumed.calories))
            .vessTextStyle(.displayM)
            .foregroundStyle(VESSColor.text)
            .vessNumericText(value: summary.consumed.calories)
    }

    private var context: some View {
        let remaining = summary.caloriesRemaining
        let balance = remaining >= 0
            ? String(localized: "\(VESSFormat.calories(remaining)) left")
            : String(localized: "\(VESSFormat.calories(-remaining)) above")
        return Text("of \(VESSFormat.calories(summary.targets.calories))\u{00A0}kcal · \(balance)")
            .vessTextStyle(.bodyS)
            .foregroundStyle(VESSColor.secondaryText)
    }
}

/// One bar per logging time, height relative to the largest. VoiceOver
/// reads one element, "1 843 kcal today, most at lunch", with an audio graph
/// of the logging times.
private struct IntakeChart: View {
    let entries: [FoodLogEntry]
    /// The day's energy, drinks included, as in the total above.
    let total: Double
    let calendar: Calendar

    @ScaledMetric(relativeTo: .body) private var chartHeight: CGFloat = 64
    @State private var grown = false

    var body: some View {
        let bars = Self.bars(entries, calendar: calendar)
        let largest = bars.map(\.calories).max() ?? 1

        VStack(spacing: VESSSpacing.xs) {
            GeometryReader { proxy in
                ZStack(alignment: .bottomLeading) {
                    Line()
                        .stroke(VESSColor.decorative, style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                        .frame(height: 1)
                    ForEach(Array(bars.enumerated()), id: \.element.minute) { index, bar in
                        Capsule()
                            .fill(VESSColor.calories)
                            .frame(width: 3, height: max(4, chartHeight * bar.calories / largest) * (grown ? 1 : 0.02))
                            .vessBarGrow(index: index, isGrown: grown)
                            .offset(x: proxy.size.width * Double(bar.minute) / 1440 - 1.5)
                    }
                }
                .frame(maxHeight: .infinity, alignment: .bottom)
            }
            .frame(height: chartHeight)
            HStack {
                ForEach([0, 6, 12, 18, 24], id: \.self) { hour in
                    Text(verbatim: VESSFormat.axisHour(hour))
                        .vessTextStyle(.caption)
                        .foregroundStyle(VESSColor.tertiaryText)
                    if hour != 24 { Spacer(minLength: 0) }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Intake through the day"))
        .accessibilityValue(spokenSummary)
        .accessibilityChartDescriptor(AudioGraph(bars: bars, calendar: calendar))
        .onAppear { grown = true }
    }

    /// "1 843 kcal today, most at lunch".
    private var spokenSummary: Text {
        let byMeal = Dictionary(grouping: entries, by: \.mealType).mapValues { $0.reduce(0) { $0 + $1.nutrition.calories } }
        guard let top = byMeal.max(by: { $0.value < $1.value })?.key else {
            return Text("\(VESSFormat.calories(total))\u{00A0}kcal today")
        }
        return Text("\(VESSFormat.calories(total))\u{00A0}kcal today, most at \(String(localized: top.title).lowercased())")
    }

    private struct Bar {
        let minute: Int
        let calories: Double
    }

    /// The bars as an audio graph: time of day against kcal logged then.
    private struct AudioGraph: AXChartDescriptorRepresentable {
        let bars: [Bar]
        let calendar: Calendar

        func makeChartDescriptor() -> AXChartDescriptor {
            let start = calendar.startOfDay(for: AppClock.now)
            let time = AXNumericDataAxisDescriptor(
                title: String(localized: "Time"), range: 0...1440, gridlinePositions: [0, 360, 720, 1080, 1440]
            ) { minute in
                VESSFormat.time(start.addingTimeInterval(minute * 60))
            }
            let energy = AXNumericDataAxisDescriptor(
                title: String(localized: "Energy"), range: 0...max(bars.map(\.calories).max() ?? 0, 1), gridlinePositions: []
            ) { kcal in
                "\(VESSFormat.calories(kcal))\u{00A0}kcal"
            }
            let logged = AXDataSeriesDescriptor(
                name: String(localized: "Logged"), isContinuous: false,
                dataPoints: bars.map { AXDataPoint(x: Double($0.minute), y: $0.calories) }
            )
            return AXChartDescriptor(
                title: String(localized: "Intake through the day"), summary: nil,
                xAxis: time, yAxis: energy, additionalAxes: [], series: [logged]
            )
        }
    }

    private static func bars(_ entries: [FoodLogEntry], calendar: Calendar) -> [Bar] {
        var byMinute: [Int: Double] = [:]
        for entry in entries {
            let parts = calendar.dateComponents([.hour, .minute], from: entry.loggedAt)
            byMinute[(parts.hour ?? 0) * 60 + (parts.minute ?? 0), default: 0] += entry.nutrition.calories
        }
        return byMinute.map { Bar(minute: $0.key, calories: $0.value) }.sorted { $0.minute < $1.minute }
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            Path { path in
                path.move(to: CGPoint(x: rect.minX, y: rect.midY))
                path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            }
        }
    }
}

// MARK: - Meals

/// The day's meals, each on its own card; each row opens the Nutrition diary.
struct TodayMeals: View {
    let entries: [FoodLogEntry]
    let onOpenDiary: () -> Void

    var body: some View {
        let logged = MealType.dayOrder.filter { !entries.entries(for: $0).isEmpty }

        VStack(alignment: .leading, spacing: 0) {
            VESSSectionHeader(title: "Meals", actionTitle: "Diary", action: onOpenDiary)
            VESSRowGroup {
                ForEach(logged) { meal in
                    let mealEntries = entries.entries(for: meal)
                    Button(action: onOpenDiary) {
                        VESSMealRow(
                            time: mealEntries.map(\.loggedAt).min() ?? AppClock.now,
                            title: Text(meal.title),
                            detail: Text(Self.itemList(mealEntries.map(\.foodName))),
                            calories: VESSFormat.calories(mealEntries.totalNutrition.calories),
                            systemImage: meal.symbol
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens Nutrition")
                }
            }
            // Each meal its own card, as the breakdown's metric rows; the
            // header stays caps.
            .vessRowStyle(.cards)
        }
    }
}

extension TodayMeals {
    /// "Greek yogurt, oats, blueberries": items after the first start in
    /// lowercase, unless they begin with an acronym or brand capital pair.
    static func itemList(_ names: [String]) -> String {
        names.enumerated().map { index, name in
            guard index > 0, let first = name.first, first.isUppercase else { return name }
            let second = name.dropFirst().first
            if let second, second.isUppercase { return name }
            return first.lowercased() + name.dropFirst()
        }
        .formatted(.list(type: .and, width: .narrow))
    }
}

// MARK: - Hydration

/// Water counted toward the target, with a quick +250 ml and the full drink sheet.
struct TodayHydration: View {
    let hydration: HydrationProgress
    let lastDrink: Date?
    let onAddWater: () -> Void
    let onAddDrink: () -> Void
    /// W01: the header's title and the water bar open it.
    var onOpen: (() -> Void)?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // At accessibility sizes the button goes under the sentence (J03),
        // so the sentence keeps the full width.
        let lastDrinkLayout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: VESSSpacing.sm))
            : AnyLayout(HStackLayout(alignment: .center, spacing: VESSSpacing.sm))

        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            VESSSectionHeader(title: "Hydration", actionTitle: "Add drink", titleAction: onOpen, action: onAddDrink)
                .accessibilityIdentifier("today.hydration.open")
            // The water bar and the last drink on one card, as the
            // breakdown's rows; the header stays caps.
            VStack(alignment: .leading, spacing: VESSSpacing.sm) {
                Button { onOpen?() } label: {
                    VESSMacroBar(
                        name: "Water",
                        value: VESSFormat.liters(fromMilliliters: hydration.consumedMilliliters),
                        target: "/ \(VESSFormat.liters(fromMilliliters: hydration.targetMilliliters))\u{00A0}L",
                        adding: hydration.fractionComplete,
                        metric: .water
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(onOpen == nil)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Water")
                .accessibilityValue(Text("\(VESSFormat.liters(fromMilliliters: hydration.consumedMilliliters)) of \(VESSFormat.liters(fromMilliliters: hydration.targetMilliliters)) liters"))
                .accessibilityHint(onOpen == nil ? Text(verbatim: "") : Text("Opens Hydration"))
                .accessibilityAddTraits(onOpen == nil ? [] : .isButton)
                .accessibilityIdentifier("today.water.value")
                lastDrinkLayout {
                    Group {
                        if let lastDrink {
                            Text("Last drink \(VESSFormat.time(lastDrink)).")
                        } else {
                            Text("No drinks logged yet.")
                        }
                    }
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    if !dynamicTypeSize.isAccessibilitySize {
                        Spacer(minLength: 0)
                    }
                    Button("+250\u{00A0}ml", action: onAddWater)
                        .buttonStyle(.vessQuick)
                        .fixedSize()
                        .accessibilityLabel("Add 250 milliliters of water")
                        .accessibilityIdentifier("today.water.add250")
                }
            }
            // The card rows' insets: "+250 ml" lines up with the Meals
            // cards' kcal above it.
            .padding(.leading, dynamicTypeSize.isAccessibilitySize ? VESSRowCard.accessibilityInset : VESSRowCard.iconInset)
            .padding(.trailing, dynamicTypeSize.isAccessibilitySize ? VESSRowCard.accessibilityInset : VESSRowCard.chevronInset)
            .padding(.vertical, VESSSpacing.md)
            .vessRowCardBackground()
        }
    }
}

// MARK: - Loading (S2)

/// Skeleton shown while Apple Health syncs, with a slow shimmer (static with
/// Reduce Motion). The "Syncing…" label is pinned above the tab bar by the
/// screen (`TodaySyncingLabel`).
struct TodaySkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.section) {
            VStack(alignment: .leading, spacing: VESSSpacing.sm) {
                block(width: 140, height: 12)
                block(width: 240, height: 22)
            }
            HStack {
                ForEach(0..<5, id: \.self) { index in
                    VStack(spacing: VESSSpacing.xs) {
                        Circle().fill(VESSColor.fill).frame(width: VESSSize.stripRing, height: VESSSize.stripRing)
                        block(width: 36, height: 6)
                    }
                    if index < 4 { Spacer(minLength: 0) }
                }
            }
            Circle()
                .stroke(VESSColor.fill, lineWidth: VESSRing.lineWidth(diameter: VESSSize.heroRing))
                .frame(width: VESSSize.heroRing, height: VESSSize.heroRing)
                .frame(maxWidth: .infinity)
            VStack(spacing: VESSSpacing.md) {
                block(width: 280, height: 24)
                block(width: 180, height: 24)
            }
            .frame(maxWidth: .infinity)
            VStack(spacing: VESSSize.rowHeight) {
                ForEach(0..<4, id: \.self) { _ in
                    HStack(spacing: VESSSpacing.sm) {
                        Circle().fill(VESSColor.fill).frame(width: 20, height: 20)
                        block(width: 120, height: 10)
                        Spacer()
                        block(width: 64, height: 14)
                    }
                }
            }
        }
        .vessShimmer()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Syncing with Apple Health")
    }

    private func block(width: CGFloat, height: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: VESSRadius.small, style: .continuous)
            .fill(VESSColor.fill)
            .frame(width: width, height: height)
    }
}

extension View {
    /// A slow highlight sweep across skeleton blocks; static with Reduce Motion.
    func vessShimmer() -> some View {
        modifier(ShimmerModifier())
    }
}

private struct ShimmerModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase: CGFloat = -1

    func body(content: Content) -> some View {
        content
            .overlay {
                if !reduceMotion {
                    GeometryReader { proxy in
                        LinearGradient(
                            colors: [.clear, VESSColor.chartGuide, .clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: proxy.size.width * 0.6)
                        .offset(x: phase * proxy.size.width)
                    }
                    .mask(content)
                    .clipped()
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
            }
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.linear(duration: 1.4).repeatForever(autoreverses: false)) { phase = 1.2 }
            }
    }
}

/// "Syncing with Apple Health…", pinned above the tab bar during S2.
struct TodaySyncingLabel: View {
    var body: some View {
        Text("Syncing with Apple Health…")
            .vessTextStyle(.bodyS)
            .foregroundStyle(VESSColor.secondaryText)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, VESSSpacing.screenInset)
            .padding(.vertical, VESSSpacing.sm)
            .background(VESSColor.background)
    }
}

/// Under the strip while Apple Health is out of date: "Apple Health ·
/// updated 3 h ago · Retry". Calm, never red.
struct TodayHealthStaleLine: View {
    let updatedAt: Date?
    let onRetry: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: VESSSpacing.xs) {
            Text(text)
                .vessTextStyle(.bodyS)
                .foregroundStyle(VESSColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: onRetry) {
                Text("Retry")
                    .frame(minWidth: VESSHitTarget.minimum, minHeight: VESSHitTarget.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.vessQuiet)
            .accessibilityIdentifier("today.healthRetry")
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("today.healthStale")
    }

    private var text: String {
        guard let updatedAt else { return String(localized: "Apple Health · not updated") }
        switch HealthFreshness.age(since: updatedAt, now: AppClock.now) {
        case .minutes(let minutes): return String(localized: "Apple Health · updated \(minutes)\u{00A0}min ago")
        case .hours(let hours): return String(localized: "Apple Health · updated \(hours)\u{00A0}h ago")
        case .days(let days): return String(AttributedString(localized: "Apple Health · updated ^[\(days) day](inflect: true) ago").characters)
        }
    }
}

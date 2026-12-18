#if DEBUG
import SwiftUI

/// Every design system token and component on one screen, for checking Dark,
/// Light and Dynamic Type in Xcode Previews against
/// `Redesign/Design/components/*.png`. Values follow `Redesign/docs/DATA.md`.
/// Not shipped.
private struct DesignSystemGallery: View {
    /// Which slice to show; `nil` shows everything. Previews can't scroll,
    /// so each page fits roughly one screen.
    var page: Int?

    @State private var range = 0
    @State private var collection = 0
    @State private var weight = "78.4"
    @State private var allergies: Set<Allergen> = [.nuts]
    @State private var goal: WellnessGoal? = .maintainWeight
    @State private var showsConfirm = false
    @State private var mealFilter = "all"

    private let calendar = Calendar.current

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: VESSSpacing.section) {
                    if shows(0) {
                        header
                        strip
                        VESSScoreRing(value: "78", label: "Fuel", sublabel: Text("3 of 4 meals logged"), progress: 0.78)
                            .frame(maxWidth: .infinity)
                        Text("A steady day. Protein is the one to watch.")
                            .vessTextStyle(.editorialL)
                            .foregroundStyle(VESSColor.text)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                        metricRows
                    }
                    if shows(1) {
                        statusRows
                        VESSInsightCard(text: Text("Protein is at 108 of 140\u{00A0}g, and 70% of it came after noon. A protein-led dinner closes the gap."))
                        macroBars
                        impactRows
                    }
                    if shows(2) {
                        meals
                        controls
                        tags
                        inputs
                    }
                    if shows(3) {
                        buttons
                        typeScale
                    }
                    if shows(4) {
                        calendarDays
                        habitRows
                        pickTiles
                        statCards
                    }
                    if shows(5) {
                        statCardSizes
                        miniCharts
                        chipRow
                        iconButtons
                    }
                }
                .padding(.horizontal, VESSSpacing.screenInset)
                .padding(.bottom, 140)
            }
            .vessScreenBackground(.fuel)
            .vessDetailTitle("Design system", subtitle: Text("Tokens and components"))
        }
    }

    private func shows(_ index: Int) -> Bool {
        page == nil || page == index
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
            Text(verbatim: "Tuesday, 6 October")
                .vessTextStyle(.labelCapsS)
                .foregroundStyle(VESSColor.secondaryText)
            Text(verbatim: "Good evening, Mark")
                .vessTextStyle(.titleL)
                .foregroundStyle(VESSColor.text)
        }
    }

    private var strip: some View {
        VESSMetricStrip {
            VESSMetricStripItem(value: "78", label: "Fuel", progress: 0.78, metric: .fuel)
            VESSMetricStripItem(value: "77", label: "Energy", progress: 0.77, metric: .energy)
            VESSMetricStripItem(value: "77", label: "Protein", progress: 0.77, metric: .protein)
            VESSMetricStripItem(value: "73", label: "Water", progress: 0.73, metric: .water)
            VESSMetricStripItem(value: "—", label: "Steps", progress: 0, metric: .activity)
        }
    }

    private var metricRows: some View {
        VStack(spacing: VESSSpacing.sm + 2) {
            VESSRowGroup {
                VESSMetricRow(systemImage: "flame", label: "Energy", value: "1,840", trend: .up)
                VESSMetricRow(systemImage: "fish", label: "Protein", value: "108\u{00A0}g", trend: .down)
                VESSMetricRow(systemImage: "leaf", label: "Fibre", value: "21\u{00A0}g", trend: .flat)
                VESSMetricRow(systemImage: "drop", label: "Hydration", value: "1.6\u{00A0}L", trend: .up)
            }
            VESSLegendChip()
        }
    }

    private var statusRows: some View {
        VESSRowGroup {
            VESSStatusRow(systemImage: "flame", label: "Energy vs. target", value: "77%", level: .sufficient)
            VESSStatusRow(systemImage: "clock", label: "Meal regularity", value: "92%", level: .optimal)
            VESSStatusRow(systemImage: "sun.max", label: "Before noon", value: "34%", level: .poor)
        }
    }

    private var macroBars: some View {
        VStack(spacing: 22) {
            VESSMacroBar(name: "Protein", value: "+31\u{00A0}g", target: "→\u{00A0}139 / 140\u{00A0}g", logged: 108.0 / 140, adding: 31.0 / 140, metric: .protein)
            VESSMacroBar(name: "Carbs", value: "+12\u{00A0}g", target: "→\u{00A0}208 / 260\u{00A0}g", logged: 196.0 / 260, adding: 12.0 / 260, metric: .carbs)
            VESSMacroBar(name: "Water", value: "1.6", target: "/ 2.2\u{00A0}L", adding: 0.73, metric: .water)
        }
    }

    private var impactRows: some View {
        VStack(spacing: VESSSpacing.xs) {
            VESSImpactRow(label: "Drank 2\u{00A0}L or more", impactPercent: 24)
            VESSImpactRow(label: "Ate fish", impactPercent: 2, isNew: true)
            VESSImpactRow(label: "Late dinner", impactPercent: -11)
        }
    }

    private var meals: some View {
        VStack(spacing: 0) {
            VESSSectionHeader(title: "Meals", actionTitle: "Diary", action: {})
            VESSRowGroup {
                VESSMealRow(time: time(7, 45), title: Text(verbatim: "Breakfast"), detail: Text(verbatim: "Greek yogurt, oats, blueberries"), calories: "520")
                VESSMealRow(time: time(16, 10), title: Text(verbatim: "Snack"), detail: Text(verbatim: "Skyr, pumpkin seeds, apple"), calories: "210")
                VESSMealRow(time: time(19, 30), title: Text(verbatim: "Dinner · planned"), detail: Text(verbatim: "Miso-glazed cod, bok choy, rice"), calories: "620", isPlanned: true)
                VESSListRow(systemImage: "calendar", title: Text(verbatim: "Plan ready · 2,350\u{00A0}kcal"), subtitle: Text(verbatim: "Overnight oats · Tuna niçoise · Prawn curry"))
            }
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.md) {
            VESSSegmented(selection: $range, options: [(0, "Day"), (1, "Week"), (2, "Month")])
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: VESSSpacing.xs) {
                    VESSChip(title: "Recent", isSelected: collection == 0) { collection = 0 }
                    VESSChip(title: "Saved meals", isSelected: collection == 1) { collection = 1 }
                    VESSChip(title: "Favourites", isSelected: collection == 2) { collection = 2 }
                }
            }
            HStack {
                VESSIconButton(systemImage: "plus", label: "Add") {}
                VESSIconButton(systemImage: "checkmark", label: "Added", isFilled: true) {}
                VESSHeaderAddButton(label: "Add to dinner") {}
            }
        }
    }

    private var tags: some View {
        HStack(spacing: VESSSpacing.xs) {
            VESSTag(text: Text("Recorded"), tone: .positive)
            VESSTag(text: Text("Entered"))
            VESSTag(text: Text("Missing"), tone: .warning)
            VESSTag(text: Text("Use by Thu"), tone: .accent)
        }
    }

    private var inputs: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.md) {
            VESSTextField("Weight", text: $weight, unit: "kg")
                .keyboardType(.decimalPad)
            VESSChipFlow {
                ForEach(Allergen.allCases, id: \.self) { allergen in
                    VESSChip(title: allergen.title, isSelected: allergies.contains(allergen)) {
                        allergies.formSymmetricDifference([allergen])
                    }
                }
            }
            VESSOptionRow(title: "Maintain weight", isSelected: goal == .maintainWeight) { goal = .maintainWeight }
            VESSOptionRow(title: "Eat healthier", detail: "More whole foods", isSelected: goal == .eatHealthier) { goal = .eatHealthier }
            VESSVesselLine(value: 0.73, tint: VESSColor.water, segments: 9)
        }
    }

    private var buttons: some View {
        VStack(spacing: VESSSpacing.sm) {
            Button("Add to dinner · 312\u{00A0}kcal") {}
                .buttonStyle(.vessPrimary)
            Button("Log a workout") {}
                .buttonStyle(.vessSecondary)
            HStack {
                Button("+250\u{00A0}ml") {}
                    .buttonStyle(.vessQuick)
                Spacer()
                Button("Add to dinner") {}
                    .buttonStyle(.vessQuiet)
            }
            Button("Disabled") {}
                .buttonStyle(.vessPrimary)
                .disabled(true)
            Button("Discard") {}
                .buttonStyle(.vessDestructive)
            Button { showsConfirm = true } label: { Text(verbatim: "Confirm sheet") }
                .buttonStyle(.vessSecondary)
                .vessConfirmSheet(
                    isPresented: $showsConfirm,
                    systemImage: "flag.checkered",
                    title: "Finish workout?",
                    message: "Sets you haven't checked aren't saved.",
                    confirmTitle: "Finish"
                ) {}
        }
    }

    private var typeScale: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xs) {
            ForEach(Array(Self.scale.enumerated()), id: \.offset) { _, item in
                Text(verbatim: item.sample)
                    .vessTextStyle(item.style)
                    .foregroundStyle(VESSColor.text)
            }
            Text("Tertiary text, at least 4.5:1")
                .vessTextStyle(.caption)
                .foregroundStyle(VESSColor.tertiaryText)
        }
    }

    private static let scale: [(style: VESSTextStyle, sample: String)] = [
        (.displayHero, "78"), (.displayTimer, "1:12"), (.timerHero, "32:15"), (.timerBar, "1:43"), (.displayL, "312"), (.displayM, "1,840"), (.titleL, "Good evening, Mark"),
        (.numberRow, "108\u{00A0}g"), (.numberS, "620\u{00A0}kcal"), (.bodyM, "Protein is on track for today"),
        (.bodyMStrong, "Miso-glazed cod with greens"), (.bodyS, "Saved meal · 3 items"), (.caption, "Last synced 17:12"),
        (.labelCaps, "Heart of the breakdown"), (.labelCapsS, "Refreshed daily"), (.labelCapsLink, "Break down my day"),
        (.editorialL, "A steady day."), (.editorialM, "Holding steady inside your range."),
    ]

    /// CalendarDay: Default, Muted, Logged, Estimated, Today, and a logged today.
    private var calendarDays: some View {
        let day = AppClock.now
        let other = calendar.date(byAdding: .month, value: -1, to: day) ?? day
        return VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            VESSSectionHeader(title: "Calendar day")
            HStack(spacing: 0) {
                VESSCalendarDay(date: day)
                VESSCalendarDay(date: other, state: .muted)
                VESSCalendarDay(date: day, state: .logged)
                VESSCalendarDay(date: day, state: .estimated)
                VESSCalendarDay(date: day, isToday: true)
                VESSCalendarDay(date: day, state: .logged, isToday: true)
            }
            VESSScoreRing(value: "14", label: "Cycle day", sublabel: Text(verbatim: "Next period in about 13 days"), progress: 14 / 29, metric: .cycle)
                .frame(maxWidth: .infinity)
        }
    }

    /// HabitRow: done and not done, auto-tracked and manual, every dot state.
    private var habitRows: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xs) {
            VESSSectionHeader(title: "Habit row")
            VESSRowGroup {
                VESSHabitRow(title: Text(verbatim: "Protein at breakfast"), subtitle: Text(verbatim: "Daily · from your log"), isDone: true,
                             dots: [.done, .done, .notDone, .done, .future, .future, .future], hue: VESSColor.protein)
                VESSHabitRow(title: Text(verbatim: "Walk after lunch"), subtitle: Text(verbatim: "Weekdays · 15\u{00A0}min"), isDone: true,
                             dots: [.notDone, .done, .done, .done, .future, .future, .future], hue: VESSColor.activity, onToggle: {})
                VESSHabitRow(title: Text(verbatim: "Water 2.2\u{00A0}L"), subtitle: Text(verbatim: "1.6 of 2.2\u{00A0}L · from your log"), isDone: false,
                             dots: [.done, .notDone, .done, .open, .future, .future, .future], hue: VESSColor.water)
                VESSHabitRow(title: Text(verbatim: "Screens off by 23:00"), subtitle: Text(verbatim: "Daily · evening"), isDone: false,
                             dots: [.done, .done, .notDone, .open, .future, .future, .future], onToggle: {})
            }
            .vessHairlineBottom()
        }
    }

    /// PickTile: four across, one selected (Add › Drink, Add › Workout).
    private var pickTiles: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.md) {
            VESSSectionHeader(title: "Pick tile")
            LazyVGrid(columns: VESSPickTile.columns(for: .large), spacing: VESSSpacing.xs) {
                VESSPickTile(title: Text(verbatim: "Water"), systemImage: "drop", isSelected: true) {}
                VESSPickTile(title: Text(verbatim: "Sparkling"), systemImage: "humidity", isSelected: false) {}
                VESSPickTile(title: Text(verbatim: "Espresso"), systemImage: "cup.and.heat.waves", isSelected: false) {}
                VESSPickTile(title: Text(verbatim: "More"), systemImage: "ellipsis", isSelected: false) {}
            }
        }
    }

    /// StatCard: You's My statistics. Two tiles, a wide card with bars, one
    /// with a line, and an empty state with its one action.
    private var statCards: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.md) {
            VESSSectionHeader(title: "Stat card")
            HStack(alignment: .top, spacing: VESSSpacing.sm) {
                VESSStatCard(systemImage: "bed.double.fill", title: "Sleep", tint: VESSColor.sleep, layout: .tile,
                             content: .value(VESSStatValue(text: "7\u{00A0}h 12\u{00A0}min", numbers: ["7", "12"]),
                                             detail: Text(verbatim: "11:04 PM – 6:58 AM")),
                             accessibilityLabel: Text(verbatim: "Sleep, 7 hours, 12 minutes last night"), action: {}) {
                    VESSMiniBars(values: [2, 4, 3, 5, 3, 4, 2], tint: VESSColor.sleep, highlightsAll: true)
                }
                VESSStatCard(systemImage: "heart.fill", title: "Heart", tint: VESSColor.heart, layout: .tile,
                             content: .value(VESSStatValue(text: "58\u{00A0}bpm", numbers: ["58"]), detail: Text(verbatim: "52–112 today's range")),
                             accessibilityLabel: Text(verbatim: "Heart, resting heart rate 58 beats per minute"), action: {}) {
                    VESSMiniBars(values: [64, 58, 72, 90, 84, 77, 70], tint: VESSColor.heart, highlightsAll: true)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            VESSStatCard(systemImage: "figure.walk", title: "Steps", tint: VESSColor.activity,
                         content: .value(VESSStatValue(text: "6\u{202F}420 steps", numbers: ["6\u{202F}420"]), detail: Text(verbatim: "Goal 8\u{202F}000 steps")),
                         accessibilityLabel: Text(verbatim: "Steps, 6 420 today, goal 8 000"), action: {}) {
                VESSMiniBars(values: [7200, 9100, nil, 8400, 10200, 5100, 6420], tint: VESSColor.activity)
            }
            VESSStatCard(systemImage: "fork.knife", title: "Nutrition", tint: VESSColor.calories,
                         content: .value(VESSStatValue(text: "1\u{202F}840\u{00A0}kcal", numbers: ["1\u{202F}840"]),
                                         detail: Text(verbatim: "of 2\u{202F}400 kcal · 108 g protein")),
                         accessibilityLabel: Text(verbatim: "Nutrition, 1 840 of 2 400 kilocalories today"), action: {}) {
                VESSMiniLine(values: [2210, 2380, nil, 2150, 2460, 2290, 1840], tint: VESSColor.calories)
            }
            VESSStatCard(systemImage: "drop.fill", title: "Water", tint: VESSColor.water,
                         content: .empty(message: Text(verbatim: "No drinks logged yet today"), action: Text(verbatim: "Log water")),
                         accessibilityLabel: Text(verbatim: "Water, no drinks logged yet today, log water"), action: {}) {
                EmptyView()
            }
        }
    }

    /// Overhaul (opt-in, no screen uses them yet): stat card sizes small,
    /// medium and large.
    private var statCardSizes: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.md) {
            VESSSectionHeader(title: "Stat card · S / M / L")
            HStack(alignment: .top, spacing: VESSSpacing.sm) {
                VESSStatCard(systemImage: "bed.double.fill", title: "Sleep", tint: VESSColor.sleep, layout: .small,
                             content: .value(VESSStatValue(text: "7\u{00A0}h 12\u{00A0}min", numbers: ["7", "12"]),
                                             detail: Text(verbatim: "11:04 PM – 6:58 AM")),
                             accessibilityLabel: Text(verbatim: "Sleep, 7 hours, 12 minutes last night"), action: {}) {
                    VESSMiniBars(values: [2, 4, 3, 5, 3, 4, 2], tint: VESSColor.sleep, highlightsAll: true)
                }
                VESSStatCard(systemImage: "heart.fill", title: "Heart", tint: VESSColor.heart, layout: .small,
                             content: .empty(message: Text(verbatim: "Heart rate comes from Apple Health."), action: Text(verbatim: "Connect")),
                             accessibilityLabel: Text(verbatim: "Heart, connect Apple Health"), action: {}) {
                    EmptyView()
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            VESSStatCard(systemImage: "figure.walk", title: "Steps", tint: VESSColor.activity, layout: .medium,
                         content: .value(VESSStatValue(text: "6\u{202F}420 steps", numbers: ["6\u{202F}420"]), detail: Text(verbatim: "Goal 8\u{202F}000 steps")),
                         accessibilityLabel: Text(verbatim: "Steps, 6 420 today, goal 8 000"), action: {}) {
                VESSMiniBars(values: [7200, 9100, nil, 8400, 10200, 5100, 6420], tint: VESSColor.activity)
            }
            VESSStatCard(systemImage: "fork.knife", title: "Nutrition", tint: VESSColor.calories, layout: .large,
                         content: .value(VESSStatValue(text: "1\u{202F}840\u{00A0}kcal", numbers: ["1\u{202F}840"]),
                                         detail: Text(verbatim: "of 2\u{202F}400 kcal · 108 g protein")),
                         accessibilityLabel: Text(verbatim: "Nutrition, 1 840 of 2 400 kilocalories today"), action: {}) {
                VESSMiniLine(values: [2210, 2380, nil, 2150, 2460, 2290, 1840], tint: VESSColor.calories)
            }
        }
    }

    /// Overhaul: VESSMiniChart's four styles.
    private var miniCharts: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.md) {
            VESSSectionHeader(title: "Mini chart")
            VESSMiniChart(style: .bars([7200, 9100, nil, 8400, 10200, 5100, 6420]), hue: VESSColor.activity, reference: 8000,
                          summary: Text(verbatim: "Steps, last 7 days, 6 420 today"))
                .frame(height: 48)
            VESSMiniChart(style: .line([2210, 2380, nil, 2150, 2460, 2290, 1840]), hue: VESSColor.calories, reference: 2400,
                          summary: Text(verbatim: "Calories, last 7 days, 1 840 today"))
                .frame(height: 48)
            HStack(spacing: VESSSpacing.xl) {
                VESSMiniChart(style: .tickRing(progress: 0.65), hue: VESSColor.activity,
                              summary: Text(verbatim: "Rest, 65 percent done"))
                    .frame(width: 88, height: 88)
                VESSMiniChart(style: .hypnogram([
                    .init(stage: .awake, start: 0, end: 10), .init(stage: .core, start: 10, end: 80),
                    .init(stage: .deep, start: 80, end: 130), .init(stage: .rem, start: 130, end: 170),
                    .init(stage: .core, start: 170, end: 300), .init(stage: .rem, start: 300, end: 340),
                ]), hue: VESSColor.sleep, summary: Text(verbatim: "Last night, 5 hours 40 minutes"))
                    .frame(height: 48)
            }
        }
    }

    /// Overhaul: VESSChipRow, one line that wraps at accessibility sizes.
    private var chipRow: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.md) {
            VESSSectionHeader(title: "Chip row")
            VESSChipRow(selection: $mealFilter, options: [
                ("all", "All"), ("breakfast", "Breakfast"), ("lunch", "Lunch"),
                ("dinner", "Dinner"), ("snacks", "Snacks"),
            ])
        }
    }

    /// Overhaul: VESSIconButton's glass variant, for floating over content.
    private var iconButtons: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.md) {
            VESSSectionHeader(title: "Icon button")
            HStack(spacing: VESSSpacing.sm) {
                VESSIconButton(systemImage: "plus", label: "Add") {}
                VESSIconButton(systemImage: "checkmark", label: "Added", isFilled: true) {}
                VESSIconButton(systemImage: "xmark", label: "Close", variant: .glass) {}
            }
        }
    }

    private func time(_ hour: Int, _ minute: Int) -> Date {
        calendar.date(bySettingHour: hour, minute: minute, second: 0, of: AppClock.now) ?? AppClock.now
    }
}

#Preview("Dark") {
    DesignSystemGallery()
        .preferredColorScheme(.dark)
}

#Preview("Dark · 2") {
    DesignSystemGallery(page: 1)
        .preferredColorScheme(.dark)
}

#Preview("Dark · 3") {
    DesignSystemGallery(page: 2)
        .preferredColorScheme(.dark)
}

#Preview("Dark · 4") {
    DesignSystemGallery(page: 3)
        .preferredColorScheme(.dark)
}

#Preview("Light") {
    DesignSystemGallery()
        .preferredColorScheme(.light)
}

#Preview("Light · 2") {
    DesignSystemGallery(page: 1)
        .preferredColorScheme(.light)
}

#Preview("AX5") {
    DesignSystemGallery(page: 0)
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}

#Preview("AX5 · 3") {
    DesignSystemGallery(page: 2)
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}

#Preview("Dark · 5 (cycle, habits)") {
    DesignSystemGallery(page: 4)
        .preferredColorScheme(.dark)
}

#Preview("Light · 5 (cycle, habits)") {
    DesignSystemGallery(page: 4)
        .preferredColorScheme(.light)
}

#Preview("AX5 · 5 (cycle, habits)") {
    DesignSystemGallery(page: 4)
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}

#Preview("Dark · 6 (overhaul)") {
    DesignSystemGallery(page: 5)
        .preferredColorScheme(.dark)
}

#Preview("Light · 6 (overhaul)") {
    DesignSystemGallery(page: 5)
        .preferredColorScheme(.light)
}

#Preview("AX5 · 6 (overhaul)") {
    DesignSystemGallery(page: 5)
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}
#endif

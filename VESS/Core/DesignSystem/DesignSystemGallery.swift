#if DEBUG
import SwiftUI

/// Every design system token and component on one screen, for checking Dark,
/// Light and Dynamic Type in Xcode Previews against
/// `Redesign/Design/components/*.png`. Values follow `Redesign/docs/DATA.md`.
/// Not shipped.
///
/// On the simulator (DEBUG only): launch with `-captureGallery`, and
/// `-galleryPage N` (1…`pageCount`) for one page. Pages 7-13 show the
/// overhaul components, today's look ("Current") above the opt-in
/// proposal ("Proposed"). Page 14: hairline rows, then card rows.
struct DesignSystemGallery: View {
    /// Which slice to show, from 0; `nil` shows everything. Previews can't
    /// scroll, so each page fits roughly one screen.
    var page: Int?

    static let pageCount = 14

    @State private var range = 0
    @State private var collection = 0
    @State private var weight = "78.4"
    @State private var age = "29"
    @State private var code = "482"
    @State private var email = ""
    @State private var searchQuery = "Skyr"
    @State private var calories = ""
    @State private var note = "Slept badly, more cravings in the afternoon."
    @State private var allergies: Set<Allergen> = [.nuts]
    @State private var goal: WellnessGoal? = .maintainWeight
    @State private var showsConfirm = false
    @State private var mealFilter = "all"
    @State private var currentRange = 1
    @State private var proposedRange = 1
    @State private var rowToggle = true
    @State private var rowChoice = 0
    @State private var swipeRows = ["Vitamin D3", "Omega-3"]
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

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
                        actionTiles
                        statCards
                    }
                    if shows(5) {
                        statCardSizes
                        miniCharts
                        chipRow
                        iconButtons
                    }
                    if shows(6) {
                        segmentedStates
                        chipStates
                    }
                    if shows(7) {
                        buttonStates(isBordered: true)
                    }
                    if shows(8) {
                        buttonStates(isBordered: false)
                    }
                    if shows(9) {
                        sheetHeaderStates
                    }
                    if shows(10) {
                        cardGroupStates
                    }
                    if shows(11) {
                        statTileStates
                        dockedBar
                    }
                    if shows(12) {
                        confirmSheets
                    }
                    if shows(13) {
                        rowStyles(.hairline)
                        rowStyles(.cards)
                        rowsOnCardSurface
                    }
                }
                .padding(.horizontal, VESSSpacing.screenInset)
                .padding(.bottom, 140)
            }
            .vessScreenBackground(.fuel)
            .vessDetailTitle("Design system", subtitle: page.map { Text(verbatim: "Page \($0 + 1) of \(Self.pageCount)") }
                ?? Text("Tokens and components"))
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
                VESSMealRow(time: time(7, 45), title: Text(verbatim: "Breakfast"), detail: Text(verbatim: "Greek yogurt, oats, blueberries"), calories: "520", systemImage: "sunrise")
                VESSMealRow(time: time(16, 10), title: Text(verbatim: "Snack"), detail: Text(verbatim: "Skyr, pumpkin seeds, apple"), calories: "210", systemImage: "leaf")
                VESSMealRow(time: time(19, 30), title: Text(verbatim: "Dinner · planned"), detail: Text(verbatim: "Miso-glazed cod, bok choy, rice"), calories: "620", systemImage: "moon", isPlanned: true)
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
        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            HStack(spacing: VESSSpacing.xs) {
                VESSTag(text: Text("Recorded"), tone: .positive)
                VESSTag(text: Text("Entered"))
                VESSTag(text: Text("Missing"), tone: .warning)
                VESSTag(text: Text("Use by Thu"), tone: .accent)
            }
            // Flags: a white-heavy one shows the border; QO has none (placeholder).
            HStack(spacing: VESSSpacing.xs) {
                VESSFlag(code: "CZ")
                VESSFlag(code: "JP")
                VESSFlag(code: "QO")
            }
        }
    }

    private var inputs: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.md) {
            // Inputs are the composer's glass capsule (wave 6).
            VESSSearchField(prompt: "Search foods or brands", text: $searchQuery) {
                VESSInputButton(systemImage: "barcode", label: "Scan a barcode") {}
            }
            VESSTextField("Weight", text: $weight, unit: "kg")
                .keyboardType(.decimalPad)
            VESSTextField("Calories", text: $calories, unit: "kcal", error: Text("Add calories to save."))
                .keyboardType(.numberPad)
            // A multiline note: a large rounded rectangle, same material.
            TextField("Note", text: $note, axis: .vertical)
                .lineLimit(3...6)
                .vessTextStyle(.bodyM)
                .foregroundStyle(VESSColor.text)
                .padding(VESSSpacing.md)
                .vessInputSurface(in: RoundedRectangle(cornerRadius: VESSInput.multilineRadius, style: .continuous))
            VESSNumberField("Age", text: $age, unit: "years", spokenValue: "\(age) years")
                .keyboardType(.numberPad)
            VESSTextField("Email", text: $email, surface: .capsule)
            VESSCodeField("Verification code", code: $code, length: 6, focusesOnAppear: false)
            VESSChipFlow {
                ForEach(Allergen.allCases, id: \.self) { allergen in
                    VESSChip(title: allergen.title, isSelected: allergies.contains(allergen)) {
                        allergies.formSymmetricDifference([allergen])
                    }
                }
            }
            VESSOptionRow(title: "Maintain weight", isSelected: goal == .maintainWeight) { goal = .maintainWeight }
            VESSOptionRow(title: "Eat healthier", detail: "More whole foods", isSelected: goal == .eatHealthier) { goal = .eatHealthier }
            // Option cards (R05): leading radio, outline when selected.
            VESSRowGroup {
                VESSOptionRow(title: "Maintain weight", isSelected: goal == .maintainWeight) { goal = .maintainWeight }
                VESSOptionRow(title: "Eat healthier", detail: "More whole foods", isSelected: goal == .eatHealthier) { goal = .eatHealthier }
            }
            .vessRowStyle(.cards)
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

    /// ActionTile: Pantry's Scan barcode and Scan receipt.
    private var actionTiles: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.md) {
            VESSSectionHeader(title: "Action tile")
            VESSActionTileGroup {
                VESSActionTile(title: Text(verbatim: "Scan barcode"), subtitle: Text(verbatim: "One item at a time"), systemImage: "barcode.viewfinder") {}
                VESSActionTile(title: Text(verbatim: "Scan receipt"), subtitle: Text(verbatim: "Several items from one photo"), systemImage: "doc.viewfinder.fill") {}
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
            // Two S cards side by side; stacked at accessibility sizes.
            (dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: VESSSpacing.sm))
                : AnyLayout(HStackLayout(alignment: .top, spacing: VESSSpacing.sm))) {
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
            // The text capsule on the same surface: header actions and row "Add".
            HStack(spacing: VESSSpacing.sm) {
                VESSCapsuleButton(title: "Restore") {}
                VESSCapsuleButton(title: "Share", variant: .glass) {}
                VESSCapsuleButton(title: "Add", size: .small) {}
                VESSCapsuleButton(title: "Add", size: .small) {}.disabled(true)
            }
        }
    }

    // MARK: Overhaul: current and proposed

    /// A small caps caption over a sample ("Current · …", "Proposed · …").
    private func caption(_ text: String) -> some View {
        Text(verbatim: text)
            .vessTextStyle(.labelCaps)
            .foregroundStyle(VESSColor.secondaryText)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// VESSSegmented: today's `selection` animation, then the `fade` proposal.
    private var segmentedStates: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            caption("Segmented · current · selection")
            VESSSegmented(selection: $currentRange, options: [(0, "Day"), (1, "Week"), (2, "Month")])
            caption("Segmented · proposed · fade")
            VESSSegmented(selection: $proposedRange, options: [(0, "Day"), (1, "Week"), (2, "Month")],
                          animation: VESSMotion.fade)
        }
    }

    /// VESSChip: unselected, selected and disabled, with and without the hairline.
    private var chipStates: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            ForEach([true, false], id: \.self) { bordered in
                caption(bordered ? "Chip · current · hairline" : "Chip · proposed · borderless")
                VESSChipFlow {
                    VESSChip(title: "Recent", isSelected: false, isBordered: bordered) {}
                    VESSChip(title: "Favourites", isSelected: true, isBordered: bordered) {}
                    VESSChip(title: "Saved meals", isSelected: false, isBordered: bordered) {}
                        .disabled(true)
                }
                Text(verbatim: "Unselected · selected · disabled")
                    .vessTextStyle(.caption)
                    .foregroundStyle(VESSColor.tertiaryText)
            }
        }
    }

    /// Every button variant, enabled and disabled. Pressed: press and hold.
    private func buttonStates(isBordered: Bool) -> some View {
        VStack(spacing: VESSSpacing.sm) {
            caption(isBordered ? "Buttons · current · hairline" : "Buttons · proposed · borderless")
            Button("Add to dinner · 312\u{00A0}kcal") {}
                .buttonStyle(VESSButtonStyle(variant: .primary, isBordered: isBordered))
            Button("Disabled") {}
                .buttonStyle(VESSButtonStyle(variant: .primary, isBordered: isBordered))
                .disabled(true)
            Button("Log a workout") {}
                .buttonStyle(VESSButtonStyle(variant: .secondary, isBordered: isBordered))
            Button("Disabled") {}
                .buttonStyle(VESSButtonStyle(variant: .secondary, isBordered: isBordered))
                .disabled(true)
            Button("Discard") {}
                .buttonStyle(VESSButtonStyle(variant: .destructive, isBordered: isBordered))
            Button("Discard") {}
                .buttonStyle(VESSButtonStyle(variant: .destructive, isBordered: isBordered))
                .disabled(true)
            HStack {
                Button("+250\u{00A0}ml") {}
                    .buttonStyle(VESSButtonStyle(variant: .quick, isBordered: isBordered))
                Button("+250\u{00A0}ml") {}
                    .buttonStyle(VESSButtonStyle(variant: .quick, isBordered: isBordered))
                    .disabled(true)
                Spacer()
                Button("Add to dinner") {}
                    .buttonStyle(VESSButtonStyle(variant: .quiet, isBordered: isBordered))
            }
            Text(verbatim: "Primary, secondary, destructive: enabled then disabled · quick: enabled, disabled · quiet. Pressed: press and hold.")
                .vessTextStyle(.caption)
                .foregroundStyle(VESSColor.tertiaryText)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// VESSSheetHeader: ✕ at rest, ‹ scrolled with a Save action, a leading
    /// action with Save disabled, and no leading button; caps title, then
    /// the Title-style proposal. Set on the page's full width.
    private var sheetHeaderStates: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            ForEach([VESSTextStyle.labelCaps, .titleL], id: \.self) { style in
                caption(style == .labelCaps ? "Sheet header · current · caps" : "Sheet header · proposed · Title")
                VStack(spacing: VESSSpacing.xxs) {
                    VESSSheetHeader(title: "Add", leading: .close {}, titleStyle: style)
                    VESSSheetHeader(title: "Strength", leading: .back {}, isScrolled: true,
                                    trailing: AnyView(VESSSheetHeaderAction(title: "Save") {}), titleStyle: style)
                    VESSSheetHeader(title: "Strength",
                                    leading: .action(AnyView(VESSIconButton(systemImage: "trash", label: "Delete") {})),
                                    trailing: AnyView(VESSSheetHeaderAction(title: "Save", isDisabled: true) {}), titleStyle: style)
                    VESSSheetHeader(title: "Add", titleStyle: style)
                }
                .background(VESSColor.card)
                .padding(.horizontal, -VESSSpacing.screenInset)
            }
            Text(verbatim: "Close at rest · back, scrolled, Save · leading action, Save disabled · no leading button")
                .vessTextStyle(.caption)
                .foregroundStyle(VESSColor.tertiaryText)
        }
    }

    /// VESSCardGroup with VESSListRow: value and chevron, subtitle, no
    /// chevron. Hairline card, then the borderless proposal.
    private var cardGroupStates: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            ForEach([true, false], id: \.self) { bordered in
                caption(bordered ? "Settings rows · current · hairline card" : "Settings rows · proposed · borderless card")
                VESSCardGroup(isBordered: bordered) {
                    VESSListRow(systemImage: "flame", title: Text(verbatim: "Energy"), value: Text(verbatim: "2\u{202F}350\u{00A0}kcal"))
                    VESSListRow(systemImage: "fork.knife", title: Text(verbatim: "Diet"),
                                subtitle: Text(verbatim: "Pescatarian · nut-free"), value: Text(verbatim: "Pescatarian"))
                    VESSListRow(systemImage: "info.circle", title: Text(verbatim: "Version"),
                                value: Text(verbatim: "1.0 (12)"), showsChevron: false)
                }
                .padding(.bottom, VESSSpacing.md)
            }
        }
    }

    /// VESSRowGroup in both row styles (`settings-rows.png` for cards): one
    /// line, value, subtitle, toggle, selection and a swipe-able row.
    private func rowStyles(_ style: VESSRowStyle) -> some View {
        VStack(alignment: .leading, spacing: style == .cards ? VESSRowCard.headerBelow : VESSSpacing.xs) {
            caption(style == .cards ? "Rows · proposed · cards" : "Rows · current · hairline")
            VESSSectionHeader(title: "Appearance")
            VESSRowGroup {
                VESSListRow(systemImage: "bell", title: Text(verbatim: "Notifications"))
                VESSListRow(systemImage: "circle.lefthalf.filled", title: Text(verbatim: "Appearance"), value: Text(verbatim: "System"))
                VESSListRow(systemImage: "heart", title: Text(verbatim: "Health"), subtitle: Text(verbatim: "Sleep, heart, stress and body"))
                ProfileToggleRow(systemImage: "calendar", title: Text(verbatim: "Cycle tracking"),
                                 subtitle: Text(verbatim: "Stays on this iPhone"), isOn: $rowToggle)
                ForEach(0..<2, id: \.self) { index in
                    ProfileCheckRow(title: Text(verbatim: index == 0 ? "Dark" : "Light"), isSelected: rowChoice == index) { rowChoice = index }
                }
                ForEach(swipeRows, id: \.self) { name in
                    VESSSwipeActions(actions: [.delete { swipeRows.removeAll { $0 == name } }]) {
                        VESSListRow(systemImage: "pills", title: Text(verbatim: name), subtitle: Text(verbatim: "Swipe left · 1 capsule"), showsChevron: false)
                    }
                }
            }
            .vessHairlineBottom()
            .padding(.bottom, VESSSpacing.md)
        }
        .vessRowStyle(style)
    }

    /// Card rows on a sheet's `card` surface: filled with `fill`.
    private var rowsOnCardSurface: some View {
        VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
            caption("Rows · proposed · cards in a sheet")
            VESSRowGroup {
                VESSListRow(systemImage: "eye", title: Text(verbatim: "What Coach sees"), subtitle: Text(verbatim: "The summary sent with each question"))
                ProfileToggleRow(title: Text(verbatim: "Share cycle with Coach"), isOn: $rowToggle)
            }
            .padding(VESSSpacing.md)
            .background(VESSColor.card, in: RoundedRectangle(cornerRadius: VESSRadius.sheet, style: .continuous))
        }
        .vessRowStyle(.cards, onCardSurface: true)
    }

    /// VESSStatTile (W01): today's flat value, then number with unit.
    private var statTileStates: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            caption("Stat tile · current · flat value")
            tileRow {
                VESSStatTile(title: "Volume", value: Text(verbatim: "2\u{202F}016\u{00A0}kg"))
                VESSStatTile(title: "Sets", value: Text(verbatim: "3 of 5"))
                VESSStatTile(title: "Volume", value: Text(verbatim: "—"), caption: Text("Bodyweight"))
            }
            caption("Stat tile · proposed · number with unit")
            tileRow {
                VESSStatTile(title: "Volume", phrase: "2\u{202F}016\u{00A0}kg", numbers: ["2\u{202F}016"])
                VESSStatTile(title: "Sets", phrase: "3 of 5", numbers: ["3", "5"], spokenValue: Text(verbatim: "3 of 5 sets"))
                VESSStatTile(title: "Volume", value: Text(verbatim: "—"), caption: Text("Bodyweight"))
            }
            Text(verbatim: "Value · value · empty (bodyweight only)")
                .vessTextStyle(.caption)
                .foregroundStyle(VESSColor.tertiaryText)
        }
    }

    /// Three tiles in a row, stacked at accessibility sizes (as W01).
    private func tileRow<Tiles: View>(@ViewBuilder _ tiles: () -> Tiles) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: VESSSpacing.xs))
            : AnyLayout(HStackLayout(alignment: .top, spacing: VESSSpacing.xs))
        return layout { tiles() }.fixedSize(horizontal: false, vertical: true)
    }

    /// VESSDockedBar: the workout clock, filling the width, and the rest
    /// hugging its content. Unchanged; glass on iOS 26.
    private var dockedBar: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            caption("Docked bar · current")
            VESSDockedBar {
                HStack {
                    Text(verbatim: "32:15")
                        .vessTextStyle(.timerBar)
                        .foregroundStyle(VESSColor.text)
                    Spacer()
                    Button("Add exercise") {}
                        .buttonStyle(.vessSecondary)
                        .fixedSize()
                }
            }
            .padding(.horizontal, -VESSSpacing.screenInset)
            VESSDockedBar(fillsWidth: false) {
                Text(verbatim: "1:43")
                    .vessTextStyle(.timerBar)
                    .foregroundStyle(VESSColor.text)
            }
            .padding(.horizontal, -VESSSpacing.screenInset)
        }
    }

    /// VESSConfirmSheet, standard and destructive, drawn in place at their
    /// sheet's size (no proposal: nothing in it differs from the language).
    private var confirmSheets: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            caption("Confirm sheet · current · standard")
            confirmSheet(VESSConfirmSheet(systemImage: "flag.checkered", title: "Finish workout?",
                                          message: "Sets you haven't checked aren't saved.", confirmTitle: "Finish",
                                          onConfirm: {}, onCancel: {}))
            caption("Confirm sheet · current · destructive")
            confirmSheet(VESSConfirmSheet(systemImage: "trash", title: "Discard this workout?",
                                          message: "No set is checked yet, so there is nothing to save.", confirmTitle: "Discard",
                                          role: .destructive, onConfirm: {}, onCancel: {}))
        }
    }

    private func confirmSheet(_ sheet: VESSConfirmSheet) -> some View {
        sheet
            .frame(height: 340)
            .background {
                Rectangle()
                    .fill(.thinMaterial)
                    .overlay(VESSColor.surfaceGlass)
            }
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: VESSRadius.sheet, topTrailingRadius: VESSRadius.sheet,
                                              style: .continuous))
            .padding(.horizontal, -VESSSpacing.screenInset)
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
#Preview("Dark · 7 (segmented, chips)") {
    DesignSystemGallery(page: 6)
        .preferredColorScheme(.dark)
}

#Preview("Light · 8 (buttons current)") {
    DesignSystemGallery(page: 7)
        .preferredColorScheme(.light)
}

#Preview("Light · 11 (settings rows)") {
    DesignSystemGallery(page: 10)
        .preferredColorScheme(.light)
}

#Preview("AX5 · 12 (stat tiles, dock)") {
    DesignSystemGallery(page: 11)
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}
#endif

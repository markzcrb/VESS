import SwiftUI

/// 14: habits. This week as small rings, today's share as a neutral ring,
/// one editorial line, today's list with each habit's week, the last four
/// weeks in greyscale, and Add a habit. No streaks, scores or penalties.
struct HabitsView: View {
    @Environment(LocalStore.self) private var store
    @Environment(HealthDataStore.self) private var health
    @Environment(\.vessOpenAdd) private var openAdd

    @State private var editing: HabitSheetRequest?
    @State private var showEdit = false
    @State private var showError = false

    private let calendar = Calendar.current

    var body: some View {
        let now = AppClock.now
        let habits = store.habits
        let log = HabitLogLoader.log(
            store: store,
            health: health.state.snapshot,
            from: calendar.date(byAdding: .day, value: -35, to: now) ?? now,
            through: now,
            calendar: calendar
        )
        let today = HabitRules.status(habits, on: now, today: now, log: log, calendar: calendar)

        ScrollView {
            VStack(alignment: .leading, spacing: VESSSpacing.section) {
                if habits.isEmpty {
                    emptyState
                        .vessOnBand()
                } else {
                    // One section, so Undo of the last habit opens it as a row.
                    VStack(alignment: .leading, spacing: VESSSpacing.section) {
                        // The strip, ring and editorial sit on the band's strong part.
                        HabitWeekStrip(habits: habits, today: now, log: log, calendar: calendar)
                            .vessOnBand()
                        VStack(alignment: .leading, spacing: VESSSpacing.xl) {
                            ring(today, now: now)
                            editorial(HabitRules.recent(habits, today: now, log: log, calendar: calendar))
                        }
                        .vessOnBand()
                        todayList(habits, now: now, log: log)
                        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
                            VESSSectionHeader(title: "Last 4 weeks")
                            HabitGrid(levels: HabitRules.grid(habits, today: now, log: log, calendar: calendar))
                            ActivityFootnote(text: Text(HabitCopy.gridNote))
                        }
                        #if DEBUG
                        if ProcessInfo.processInfo.arguments.contains("-habitsDemo") {
                            // DEBUG demo only, until the Insights method is decided.
                            VESSInsightCard(
                                kicker: Text("Pattern"),
                                text: Text(verbatim: "Water tends to reach your target on days you walk after lunch. A pattern, not a cause."),
                                linkTitle: "See insights"
                            )
                        }
                        #endif
                    }
                    .vessSwipeListTransition()
                }
                VStack(alignment: .leading, spacing: VESSSpacing.md) {
                    Button("Add a habit") { editing = HabitSheetRequest(habit: nil) }
                        .buttonStyle(habits.isEmpty ? .vessPrimary : .vessSecondary)
                        .accessibilityIdentifier("habits.add")
                    ActivityFootnote(text: Text(HabitCopy.noStreaks))
                        // With no habits it sits high, on the band.
                        .vessOnBand(habits.isEmpty)
                }
            }
            .padding(.horizontal, VESSSpacing.screenInset)
            .padding(.top, VESSSpacing.xs)
            .padding(.bottom, VESSSpacing.huge)
            // Every header in sentence case, with the card rows of today's list.
            .vessSentenceCaseHeaders()
        }
        .vessSwipeActionsGroup()
        .vessScreenBackground()
        .vessDetailTitle("Habits")
        .vessHidesTabBar()
        .toolbar {
            // S01: something to stop rather than start.
            ToolbarItem(placement: .topBarLeading) {
                // The text capsule in glass, like the bar's own buttons; the
                // item's shared glass is hidden so it isn't drawn twice.
                NavigationLink { SoberView() } label: {
                    VESSCapsuleLabel(title: "Sober", variant: .glass)
                        // The bar sets this item flush against the back
                        // button; the gap keeps the two glass shapes apart.
                        .padding(.leading, VESSSpacing.xs)
                }
                .buttonStyle(.plain)
                .accessibilityShowsLargeContentViewer { Text("Sober") }
                .accessibilityIdentifier("habits.sober")
            }
            .vessSharedBackgroundHidden()
            ToolbarItem(placement: .topBarTrailing) {
                // The Add sheet, on Habits (21).
                Button { openAdd(.habits) } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Add")
                .accessibilityIdentifier("habits.plus")
            }
        }
        .sheet(item: $editing) { request in
            AddHabitSheet(editing: request.habit)
        }
        .navigationDestination(isPresented: $showEdit) {
            HabitEditList { editing = HabitSheetRequest(habit: $0) }
        }
        .vessErrorAlert(isPresented: $showError)
    }

    // MARK: Sections

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            Text("Small things, most days.")
                .vessTextStyle(.editorialL)
                .foregroundStyle(VESSColor.text)
                .accessibilityAddTraits(.isHeader)
            Text("Add a habit or two. Some track themselves from what you already log.")
                .vessTextStyle(.bodyS)
                .foregroundStyle(VESSColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// "4/6 · HABITS TODAY · 2 left this evening".
    private func ring(_ status: HabitRules.DayStatus, now: Date) -> some View {
        let sublabel = HabitCopy.remaining(status, now: now, calendar: calendar)
        return VESSScoreRing(
            value: status.done.formatted(),
            unit: "/\(status.listed)",
            label: "Habits today",
            sublabel: sublabel,
            progress: status.share ?? 0,
            metric: .fuel
        )
        .frame(maxWidth: .infinity)
        // "4 of 6", not "4 slash 6".
        .accessibilityValue(Text("\(status.done) of \(status.listed), \(sublabel)"))
        .accessibilityIdentifier("habits.ring")
    }

    /// Calm words for the last seven days; never a judgement.
    private func editorial(_ recent: HabitRules.Recent) -> some View {
        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            Group {
                if recent.days == 0 {
                    Text("A fresh list.")
                } else if recent.mostDone * 2 > recent.days {
                    Text("Most days, most of the list.")
                } else if recent.mostDone > 0 {
                    Text("Some days, most of the list.")
                } else {
                    Text("Any day is a good day to pick it up.")
                }
            }
            .vessTextStyle(.editorialL)
            .foregroundStyle(VESSColor.text)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            Group {
                if recent.days == 0 {
                    Text("Your week fills in as you go.")
                } else {
                    Text("You finished most of your list on \(recent.mostDone) of the last ^[\(recent.days) day](inflect: true).")
                }
            }
            .vessTextStyle(.bodyS)
            .foregroundStyle(VESSColor.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func todayList(_ habits: [Habit], now: Date, log: HabitRules.Log) -> some View {
        HabitTodayList(habits: habits, now: now, log: log, onEdit: { showEdit = true }, swipesToDelete: true)
            // Each habit its own card; the Add sheet's list stays hairline.
            .vessRowStyle(.cards)
    }
}

/// Today's habits with their ticks and week (14), also in the Add sheet (21).
struct HabitTodayList: View {
    @Environment(LocalStore.self) private var store
    @Environment(ReminderService.self) private var reminders
    @Environment(FoodLogUndo.self) private var undo
    @Environment(\.vessHaptics) private var haptics

    let habits: [Habit]
    let now: Date
    let log: HabitRules.Log
    var onEdit: (() -> Void)?
    /// Rows swipe to delete (Habits). Off in the Add sheet, where a
    /// sideways swipe changes the type.
    var swipesToDelete = false

    @Environment(\.vessRowStyle) private var rowStyle
    @State private var showError = false

    private let calendar = Calendar.current

    var body: some View {
        let listed = habits.filter { HabitRules.isListed($0, on: now, today: now, log: log, calendar: calendar) }
        return VStack(alignment: .leading, spacing: rowStyle == .cards ? VESSRowCard.headerBelow : VESSSpacing.xxs) {
            if let onEdit {
                VESSSectionHeader(title: "Today", actionTitle: "Edit", action: onEdit)
            } else {
                VESSSectionHeader(title: "Today")
            }
            if listed.isEmpty {
                Text("Nothing on today's list.")
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
            } else {
                VESSRowGroup {
                    ForEach(listed) { habit in
                        row(habit, now: now, log: log)
                    }
                }
                .vessListChanges(listed.map(\.id))
                .vessHairlineBottom()
                .vessSwipeListTransition()
            }
        }
        .vessErrorAlert(isPresented: $showError)
    }

    @ViewBuilder
    private func row(_ habit: Habit, now: Date, log: HabitRules.Log) -> some View {
        if swipesToDelete {
            // One element for VoiceOver: double-tap ticks, as the toggle did.
            VESSSwipeActions(actions: [.delete { delete(habit) }],
                             accessibilityActivate: habit.auto == nil ? { tick(habit, log: log, now: now) } : nil) {
                habitRow(habit, now: now, log: log)
            }
                .accessibilityIdentifier("habits.row.\(habit.name)")
        } else {
            habitRow(habit, now: now, log: log)
                .accessibilityIdentifier("habits.row.\(habit.name)")
        }
    }

    /// What Edit habit's Delete does, without its confirmation: Undo (4 s)
    /// puts the habit back with every tick and its place in the list.
    private func delete(_ habit: Habit) {
        let checks = store.habitChecks(for: habit.id)
        do {
            try store.deleteHabit(id: habit.id)
            haptics.play(.warning)
            Task { await reminders.sync(store: store) }
            let reminders = reminders
            undo.showDeleted(Text("Deleted \(habit.name)")) { store in
                try store.restore(habit, checks: checks)
                Task { await reminders.sync(store: store) }
            }
        } catch {
            showError = true
        }
    }

    private func habitRow(_ habit: Habit, now: Date, log: HabitRules.Log) -> some View {
        let isDone = HabitRules.isComplete(habit, on: now, log: log, calendar: calendar)
        return VESSHabitRow(
            title: Text(verbatim: habit.name),
            subtitle: subtitle(habit, now: now, log: log),
            isDone: isDone,
            dots: HabitRules.marks(habit, today: now, log: log, calendar: calendar).map(\.dot),
            hue: habit.hue,
            onToggle: habit.auto == nil ? { tick(habit, log: log, now: now) } : nil,
            spokenWeek: {
                guard case .timesPerWeek(let times) = habit.schedule else { return nil }
                return Text("\(HabitRules.weekCount(habit, through: now, log: log, calendar: calendar)) of \(times) this week")
            }()
        )
    }

    /// "Daily · 08:00", "1 of 2 this week", "1.6 of 2.2 L · from your log".
    private func subtitle(_ habit: Habit, now: Date, log: HabitRules.Log) -> Text {
        let data = log.data[calendar.startOfDay(for: now)]
        switch habit.auto {
        case .waterTarget:
            let consumed = VESSFormat.liters(fromMilliliters: data?.hydrationMilliliters ?? 0)
            let target = VESSFormat.liters(fromMilliliters: data?.waterTargetMilliliters ?? 0)
            return Text("\(consumed) of \(target)\u{00A0}L · from your log")
        case .proteinAtBreakfast:
            return Text("Daily · from your log")
        case .steps(let target):
            guard let steps = data?.steps else { return Text("From Apple Health, when connected") }
            return Text("\(VESSFormat.steps(Double(steps))) of \(VESSFormat.steps(Double(target))) · from Apple Health")
        case .sleep(let minutes):
            guard let asleep = data?.sleepMinutes else { return Text("From Apple Health, when connected") }
            return Text("\(HealthFormat.duration(minutes: asleep)) of \(HealthFormat.duration(minutes: Double(minutes))) · from Apple Health")
        case .mindfulMinutes(let minutes):
            return Text("\(HealthFormat.whole(data?.mindfulMinutes ?? 0)) of \(minutes)\u{00A0}min · from Apple Health")
        case .noCaffeineAfter(let hour):
            return Text("After \(hour):00 · from your drinks")
        case .fiber(let grams):
            return Text("\(VESSFormat.grams(data?.fiberGrams ?? 0)) of \(grams)\u{00A0}g · from your log")
        case .supplementsTaken:
            return Text("\(data?.supplementsTaken ?? 0) of \(data?.supplementsDue ?? 0) · from Supplements")
        case nil:
            break
        }
        if let target = habit.timesPerDay, target > 1 {
            return Text("\(HabitRules.checkCount(habit, on: now, log: log, calendar: calendar)) of \(target) today")
        }
        if case .timesPerWeek(let times) = habit.schedule {
            return Text("\(HabitRules.weekCount(habit, through: now, log: log, calendar: calendar)) of \(times) this week")
        }
        let schedule = habit.schedule.title(calendar: calendar)
        guard let time = habit.reminder, let date = calendar.date(from: DateComponents(year: 2000, month: 1, day: 1, hour: time.hour, minute: time.minute)) else {
            return schedule
        }
        return Text("\(schedule) · \(VESSFormat.time(date))")
    }

    /// One tap is one tick; "2× a day" counts up to its target, and a tap
    /// once it's reached clears the day.
    private func tick(_ habit: Habit, log: HabitRules.Log, now: Date) {
        let target = max(habit.timesPerDay ?? 1, 1)
        let count = HabitRules.checkCount(habit, on: now, log: log, calendar: calendar)
        do {
            if count >= target {
                try store.setHabit(habit.id, done: false, on: now, calendar: calendar)
            } else if count == 0 {
                try store.setHabit(habit.id, done: true, on: now, calendar: calendar)
            } else {
                try store.addHabitCheck(habit.id, on: now, calendar: calendar)
            }
            Task { await reminders.sync(store: store) }
        } catch {
            showError = true
        }
    }
}

struct HabitSheetRequest: Identifiable {
    let id = UUID()
    let habit: Habit?
}

// MARK: - Week strip

/// This week, one small neutral ring per day with its share of the list.
private struct HabitWeekStrip: View {
    let habits: [Habit]
    let today: Date
    let log: HabitRules.Log
    let calendar: Calendar

    @ScaledMetric(relativeTo: .body) private var scaledDiameter: CGFloat = 46

    private var diameter: CGFloat { min(scaledDiameter, 48) }

    var body: some View {
        let todayStart = calendar.startOfDay(for: today)
        HStack(spacing: 0) {
            let week = HabitRules.week(containing: today, calendar: calendar)
            ForEach(week, id: \.self) { day in
                let status = HabitRules.status(habits, on: day, today: today, log: log, calendar: calendar)
                let isFuture = day > todayStart
                VStack(spacing: VESSSpacing.xs) {
                    ZStack {
                        // Leading day first, `VESSMotion.ringStagger` apart.
                        VESSSweepRing(id: "habits.week.\(day.timeIntervalSinceReferenceDate)", progress: status.share ?? 0,
                                      tint: VESSColor.text,
                                      lineWidth: VESSRing.lineWidth(diameter: diameter, innerRadiusRatio: 0.88),
                                      delay: Double(week.firstIndex(of: day) ?? 0) * VESSMotion.ringStagger)
                        Text(day, format: .dateTime.day())
                            .vessTextStyle(.numberS)
                            .monospacedDigit()
                            .foregroundStyle(isFuture ? VESSColor.tertiaryText : VESSColor.text)
                    }
                    .frame(width: diameter, height: diameter)
                    Text(day, format: .dateTime.weekday(.narrow))
                        .vessTextStyle(.caption)
                        .foregroundStyle(VESSColor.tertiaryText)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(day, format: .dateTime.weekday(.wide).day().month(.wide)))
                .accessibilityValue(isFuture ? Text("Later this week") : Text("\(status.done) of \(status.listed) done"))
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

// MARK: - Grid

/// Four weeks of squares in four greyscale levels; later days are outlines.
private struct HabitGrid: View {
    let levels: [[Int?]]

    var body: some View {
        VStack(spacing: VESSSpacing.xs) {
            ForEach(Array(levels.enumerated()), id: \.offset) { _, week in
                HStack(spacing: VESSSpacing.xs) {
                    ForEach(Array(week.enumerated()), id: \.offset) { _, level in
                        let shape = RoundedRectangle(cornerRadius: VESSRadius.small, style: .continuous)
                        Group {
                            if let level {
                                shape.fill(Self.fill(level))
                            } else {
                                shape.strokeBorder(VESSColor.divider)
                            }
                        }
                        // Square, seven across the full width (reference 14).
                        .aspectRatio(1, contentMode: .fit)
                        .frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Last 4 weeks")
        .accessibilityValue(Text("\(levels.joined().filter { ($0 ?? 0) == 3 }.count) days with most of the list done"))
    }

    /// Stronger means more of the list was done.
    static func fill(_ level: Int) -> Color {
        switch level {
        case 1: VESSColor.borderStrong
        case 2: VESSColor.decorative
        case 3: VESSColor.secondaryText
        default: VESSColor.chartTrack
        }
    }
}

// MARK: - Edit list

/// Every habit; tap one to edit or delete it.
struct HabitEditList: View {
    @Environment(LocalStore.self) private var store
    let onSelect: (Habit) -> Void

    private let calendar = Calendar.current

    var body: some View {
        ProfilePage(title: "Edit habits", rowStyle: .cards) {
            VESSRowGroup {
                ForEach(store.habits) { habit in
                    Button { onSelect(habit) } label: {
                        VESSListRow(
                            title: Text(verbatim: habit.name),
                            subtitle: Text("\(habit.schedule.title(calendar: calendar)) · \(Text(habit.category.title))")
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .vessHairlineBottom()
        }
    }
}

// MARK: - Today row

/// "Habits · 4 of 6 today", shown on Today once there's a habit.
struct TodayHabitsRow: View {
    @Environment(LocalStore.self) private var store
    @Environment(HealthDataStore.self) private var health
    let now: Date
    let action: () -> Void

    var body: some View {
        let calendar = Calendar.current
        let habits = store.habits
        let log = HabitLogLoader.log(store: store, health: health.state.snapshot,
                                     from: HabitRules.week(containing: now, calendar: calendar).first ?? now, through: now, calendar: calendar)
        let status = HabitRules.status(habits, on: now, today: now, log: log, calendar: calendar)
        VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
            VESSSectionHeader(title: "Habits")
            // One card, as Today's metric rows; the header stays caps.
            VESSRowGroup {
                Button {
                    action()
                } label: {
                    VESSListRow(title: Text("\(status.done) of \(status.listed) today"), subtitle: HabitCopy.remaining(status, now: now, calendar: calendar))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("today.habits")
            }
            .vessRowStyle(.cards)
        }
    }
}

#if DEBUG
#Preview("Habits · Dark") {
    let store = LocalStore.preview()
    try? MockData.seedHabits(into: store, now: AppClock.now, calendar: .current)
    return NavigationStack { HabitsView() }
        .previewEnvironment(store)
        .preferredColorScheme(.dark)
}
#endif

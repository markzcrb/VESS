import LocalAuthentication
import SwiftUI

extension SoberKind {
    var title: LocalizedStringResource {
        switch self {
        case .alcohol: "Alcohol"
        case .smoking: "Smoking"
        case .vaping: "Vaping"
        case .cannabis: "Cannabis"
        case .caffeine: "Caffeine"
        case .sugar: "Sugar"
        case .gambling: "Gambling"
        case .other: "Other"
        }
    }

    /// SF Symbols, for the kinds without their own art (`icon`).
    var symbol: String {
        switch self {
        case .alcohol: "wineglass"
        case .smoking: "smoke"
        case .vaping: "aqi.medium"
        case .cannabis: "leaf"
        case .caffeine: "cup.and.saucer"
        case .sugar: "birthday.cake"
        case .gambling: "dice"
        case .other: "ellipsis"
        }
    }

    /// Smoking, vaping, sugar and gambling have their own template icons
    /// (Redesign/Brand/icons); the rest use the symbol.
    var icon: Image? {
        switch self {
        case .smoking: Image("sober-smoking")
        case .vaping: Image("sober-vaping")
        case .sugar: Image("sober-sugar")
        case .gambling: Image("sober-gambling")
        case .alcohol, .cannabis, .caffeine, .other: nil
        }
    }

    /// What one unit is, for money kept ("a pack").
    var defaultUnit: String {
        switch self {
        case .alcohol: String(localized: "a drink")
        case .smoking: String(localized: "a pack")
        case .vaping: String(localized: "a pod")
        case .cannabis: String(localized: "a gram")
        case .caffeine: String(localized: "a cup")
        case .sugar: String(localized: "a treat")
        case .gambling: String(localized: "a bet")
        case .other: String(localized: "a time")
        }
    }
}

extension SoberTracker {
    var name: String { kind == .other ? (customName ?? String(localized: SoberKind.other.title)) : String(localized: kind.title) }
}

/// S01 Sober: a streak for something the user wants to stop, with
/// milestones, a daily check-in, the calendar and what's been kept. Local
/// only; Coach sees it only with its own consent. Reached from You › Sober,
/// Habits and A01. With no tracker it opens S02.
struct SoberView: View {
    /// A01's streak row: S02 opens with this kind.
    var startKind: SoberKind?

    @Environment(LocalStore.self) private var store
    @Environment(HealthDataStore.self) private var health
    @Environment(ReminderService.self) private var reminders
    @Environment(\.vessHaptics) private var haptics
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @AppStorage(SoberSettings.lockKey) private var locks = false
    @Environment(\.scenePhase) private var scenePhase
    @State private var unlocked = false
    @State private var selectedID: UUID?
    @State private var newTracker: SoberKind??
    @State private var editing: SoberTracker?
    @State private var deleting: SoberTracker?
    @State private var logsCraving = false
    @State private var confirmSlip = false
    @State private var showSupport = false
    @State private var showError = false

    private let calendar = Calendar.current

    var body: some View {
        Group {
            if locks && !unlocked {
                SoberLockView { unlocked = true }
            } else {
                content
            }
        }
        // Locked again as soon as the app leaves the foreground, so the app
        // switcher's snapshot and the return from background show the lock.
        .onChange(of: scenePhase) { _, phase in
            guard phase != .active else { return }
            unlocked = false
            // No Sober sheet or dialog stays over the lock or in the app
            // switcher.
            if locks {
                newTracker = nil
                editing = nil
                deleting = nil
                logsCraving = false
                confirmSlip = false
                showSupport = false
            }
        }
        .vessScreenBackground(.sober)
        .vessDetailTitle("Sober")
        .vessHidesTabBar()
        .sheet(item: Binding(get: { newTracker.map { SheetKind(kind: $0) } }, set: { if $0 == nil { newTracker = nil } })) { sheet in
            NewTrackerSheet(tracker: nil, kind: sheet.kind) { selectedID = $0.id }
        }
        .sheet(item: $editing) { tracker in NewTrackerSheet(tracker: tracker, kind: tracker.kind) { _ in } }
        .sheet(isPresented: $showSupport) { SoberSupportSheet() }
        .vessErrorAlert(isPresented: $showError)
        .onAppear {
            if store.soberTrackers.isEmpty || startKind != nil { newTracker = .some(startKind) }
        }
    }

    private struct SheetKind: Identifiable {
        let kind: SoberKind?
        var id: String { kind?.rawValue ?? "none" }
    }

    @ViewBuilder
    private var content: some View {
        let trackers = store.soberTrackers
        let events = store.soberEvents
        let now = AppClock.now
        if let tracker = trackers.first(where: { $0.id == selectedID }) ?? trackers.first {
            ScrollView {
                VStack(alignment: .leading, spacing: VESSSpacing.section) {
                    chips(trackers, selected: tracker)
                    header(tracker, events: events, now: now)
                    milestones(tracker, events: events, now: now)
                    today(tracker, events: events, now: now)
                    month(tracker, events: events, now: now)
                    since(tracker, events: events, now: now)
                    recovery(tracker, now: now)
                    if let pattern = SoberRules.hardWeekday(tracker, events: events, calendar: calendar) {
                        VESSInsightCard(kicker: Text("Pattern"), text: Text(Self.patternText(pattern)), linkTitle: nil)
                    }
                    VESSInsightCard(
                        kicker: Text("Support"),
                        text: Text("Stopping some things suddenly, like alcohol after heavy daily drinking or certain medicines, can be risky. Talk to a doctor, and reach out any time you'd like support."),
                        linkTitle: "Find support near you",
                        action: { showSupport = true }
                    )
                    slip(tracker)
                    ActivityFootnote(text: Text("Your trackers stay on this iPhone. Coach sees them only if you allow it in You › Privacy. UMEVA isn't a treatment programme."))
                }
                .padding(.horizontal, VESSSpacing.screenInset)
                .padding(.bottom, VESSSpacing.huge)
                // Section headers in sentence case; the figures stay hairline.
                .vessSentenceCaseHeaders()
            }
            .sheet(isPresented: $logsCraving) { CravingSheet(tracker: tracker) }
            .confirmationDialog("Log a slip?", isPresented: $confirmSlip, titleVisibility: .visible) {
                Button("Log a slip") { logSlip(tracker) }
            } message: {
                Text("No judgement. The streak starts again, and your \(SoberRules.streakDays(tracker, events: events, now: now, calendar: calendar)) days stay in your history.")
            }
            .confirmationDialog(Text("Delete \(deleting?.name ?? "")?"), isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible) {
                Button("Delete tracker", role: .destructive) { if let deleting { delete(deleting) } }
            } message: {
                Text("The tracker and its days are removed from this iPhone. This can't be undone.")
            }
        } else {
            VStack(spacing: VESSSpacing.lg) {
                Text("Track something you'd like to stop, one day at a time.")
                    .vessTextStyle(.editorialL)
                    .foregroundStyle(VESSColor.text)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Start a tracker") { newTracker = .some(nil) }
                    .buttonStyle(.vessPrimary)
                    .accessibilityIdentifier("sober.start")
            }
            .padding(.horizontal, VESSSpacing.screenInset)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    // MARK: Sections

    private func chips(_ trackers: [SoberTracker], selected: SoberTracker) -> some View {
        VESSBleedingRow {
            HStack(spacing: VESSSpacing.xs) {
                ForEach(trackers) { tracker in
                    VESSChip(title: "\(tracker.name)", isSelected: tracker.id == selected.id) { selectedID = tracker.id }
                        .contextMenu {
                            Button("Edit", systemImage: "pencil") { editing = tracker }
                            Button(tracker.isPaused ? "Resume" : "Pause", systemImage: tracker.isPaused ? "play" : "pause") { togglePause(tracker) }
                            Button("Delete", systemImage: "trash", role: .destructive) { deleting = tracker }
                        }
                        .accessibilityIdentifier("sober.chip.\(tracker.kind.rawValue)")
                }
                VESSChip(title: "+ Add", isSelected: false) { newTracker = .some(nil) }
                    .accessibilityIdentifier("sober.add")
            }
        }
    }

    private func header(_ tracker: SoberTracker, events: [SoberEvent], now: Date) -> some View {
        let days = SoberRules.streakDays(tracker, events: events, now: now, calendar: calendar)
        let start = SoberRules.streakStart(tracker, events: events, calendar: calendar)
        let since = start.formatted(.dateTime.day().month(.wide))
        let sublabel = Text("since \(since)")
        let goal = tracker.goalDays.map { Text("goal ^[\($0) day](inflect: true)") }
        return VStack(spacing: VESSSpacing.xl) {
            VESSScoreRing(
                value: "\(days)",
                unit: days == 1 ? String(localized: "day") : String(localized: "days"),
                label: "Sober · \(tracker.name)",
                sublabel: sublabel,
                progress: tracker.goalDays.map { min(Double(days) / Double($0), 1) } ?? 1,
                metric: .sober,
                sublabelDetail: goal,
                layout: .centered
            )
            .accessibilityIdentifier("sober.ring")
            Text(Self.headline(tracker, days: days, next: SoberRules.nextMilestone(tracker, events: events, now: now, calendar: calendar)))
                .vessTextStyle(.editorialL)
                .foregroundStyle(VESSColor.text)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if tracker.isPaused {
                Text("Paused. No reminders until you resume it.")
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// Facts only: the days, and the goal or the next milestone.
    static func headline(_ tracker: SoberTracker, days: Int, next: (days: Int, inDays: Int)?) -> LocalizedStringResource {
        if days == 0 { return "Day one starts tomorrow. One day at a time." }
        if let goal = tracker.goalDays, days < goal {
            return "^[\(days) day](inflect: true). ^[\(goal - days) more day](inflect: true) to your \(goal)-day goal."
        }
        if let goal = tracker.goalDays, days >= goal {
            return "^[\(days) day](inflect: true). Your \(goal)-day goal is reached."
        }
        if let next { return "^[\(days) day](inflect: true). The next milestone is \(next.days) days." }
        return "^[\(days) day](inflect: true)."
    }

    private func milestones(_ tracker: SoberTracker, events: [SoberEvent], now: Date) -> some View {
        let all = SoberRules.milestones(tracker, events: events, now: now, calendar: calendar)
        let next = all.first { !$0.isReached }
        let shown = all.filter(\.isReached).suffix(3) + (next.map { [$0] } ?? [])
        return VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            VESSSectionHeader(title: "Milestones", actionTitle: "Change goal", action: { editing = tracker })
            LazyVGrid(columns: VESSPickTile.columns(for: dynamicTypeSize), spacing: VESSSpacing.xs) {
                ForEach(Array(shown), id: \.days) { milestone in
                    let left = milestone.days - SoberRules.streakDays(tracker, events: events, now: now, calendar: calendar)
                    VESSPickTile(
                        title: Text(milestone.isReached
                                    ? "\(milestone.days) · \(milestone.date.formatted(.dateTime.day().month(.abbreviated)))"
                                    : "\(milestone.days) · in \(left)"),
                        systemImage: milestone.isReached ? "checkmark" : "calendar",
                        // Highlights the next one; it isn't a choice.
                        isSelected: !milestone.isReached
                    ) {}
                    .allowsHitTesting(false)
                    // Facts, not controls: VoiceOver reads plain text, with
                    // no Button or Selected trait from the tile.
                    .accessibilityRepresentation {
                        milestone.isReached
                            ? Text("^[\(milestone.days) day](inflect: true), reached on \(milestone.date.formatted(.dateTime.day().month(.wide)))")
                            : Text("^[\(milestone.days) day](inflect: true), next milestone, in ^[\(left) day](inflect: true)")
                    }
                }
            }
        }
    }

    private func today(_ tracker: SoberTracker, events: [SoberEvent], now: Date) -> some View {
        let current = SoberRules.checkIn(on: now, tracker: tracker, events: events, calendar: calendar)
        let cravings = SoberRules.cravingsThisWeek(tracker, events: events, now: now, calendar: calendar)
        return VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            VESSSectionHeader(title: "How's today?")
            HStack(spacing: VESSSpacing.xs) {
                ForEach(SoberEvent.Mood.allCases, id: \.self) { mood in
                    VESSChip(title: Self.title(mood), isSelected: current?.mood == mood) { checkIn(mood, tracker: tracker, existing: current) }
                        .accessibilityIdentifier("sober.mood.\(mood.rawValue)")
                }
            }
            VESSRowGroup {
                Button { logsCraving = true } label: {
                    VESSListRow(systemImage: "bolt", title: Text("Log a craving"), value: Text("\(cravings) this week"))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("sober.craving")
            }
            .vessRowStyle(.cards)
        }
    }

    static func title(_ mood: SoberEvent.Mood) -> LocalizedStringResource {
        switch mood {
        case .easy: "Easy"
        case .okay: "Okay"
        case .hard: "Hard"
        }
    }

    private func month(_ tracker: SoberTracker, events: [SoberEvent], now: Date) -> some View {
        let interval = calendar.dateInterval(of: .month, for: now)
        let first = interval?.start ?? now
        let count = calendar.range(of: .day, in: .month, for: now)?.count ?? 30
        let offset = (calendar.component(.weekday, from: first) - calendar.firstWeekday + 7) % 7
        let columns = Array(repeating: GridItem(.flexible(), spacing: VESSSpacing.xxs), count: 7)
        return VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            VESSSectionHeader(title: "\(now.formatted(.dateTime.month(.wide)))")
            LazyVGrid(columns: columns, spacing: VESSSpacing.xs) {
                ForEach(0..<offset, id: \.self) { _ in Color.clear.frame(height: 1) }
                ForEach(0..<count, id: \.self) { index in
                    let day = calendar.date(byAdding: .day, value: index, to: first) ?? first
                    SoberDayCell(day: day, state: SoberRules.state(of: day, tracker: tracker, events: events, now: now, calendar: calendar))
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
    }

    @ViewBuilder
    private func since(_ tracker: SoberTracker, events: [SoberEvent], now: Date) -> some View {
        let start = SoberRules.streakStart(tracker, events: events, calendar: calendar)
        let drinks = tracker.kind == .alcohol ? store.hydrationLogs(from: calendar.date(byAdding: .day, value: -SoberRules.baselineDays, to: start) ?? start, to: start) : []
        let baseline = SoberRules.baselinePerWeek(tracker, drinks: drinks, calendar: calendar)
        let units = SoberRules.unitsNotUsed(tracker, baselinePerWeek: baseline, events: events, now: now, calendar: calendar)
        let money = SoberRules.moneyKept(tracker, baselinePerWeek: baseline, events: events, now: now, calendar: calendar)
        // With no baseline there's nothing to estimate: the block is hidden.
        if let units, let baseline {
            VStack(alignment: .leading, spacing: VESSSpacing.xs) {
                VESSSectionHeader(title: "Since \(start.formatted(.dateTime.day().month(.wide)))")
                VESSRowGroup {
                    VESSListRow(title: Text("Not used"), value: Text("about \(VESSFormat.quantity(units.rounded())) × \(tracker.unitName ?? tracker.kind.defaultUnit)"), showsChevron: false)
                    if let money {
                        VESSListRow(title: Text("Money kept"), value: Text("about \(money.rounded().formatted(.currency(code: Locale.current.currency?.identifier ?? "EUR").precision(.fractionLength(0))))"), showsChevron: false)
                    }
                }
                ActivityFootnote(text: Text("Estimated from \(VESSFormat.number(baseline, fractionLength: 0...1)) a week before \(start.formatted(.dateTime.day().month(.wide))). You can change it in the tracker."))
            }
            .vessRowStyle(.cards)
        }
    }

    /// Sleep, overnight HRV and resting heart rate against the 4 weeks before
    /// the start, only with 14 days of Health data on each side.
    @ViewBuilder
    private func recovery(_ tracker: SoberTracker, now: Date) -> some View {
        let snapshot = health.state.snapshot
        let sleep = Dictionary(grouping: (snapshot?.sleep ?? []).filter { $0.stage.isAsleep }) { calendar.startOfDay(for: $0.end) }
            .map { (day: $0.key, value: $0.value.reduce(0) { $0 + $1.end.timeIntervalSince($1.start) / 60 }) }
        let hrv = (snapshot?.heartRateVariability ?? []).map { (day: calendar.startOfDay(for: $0.date), value: $0.value) }
        let resting = (snapshot?.restingHeartRate ?? []).map { (day: $0.day, value: $0.value) }
        let rows: [(LocalizedStringResource, SoberRules.Comparison?, (Double) -> String)] = [
            ("Sleep, average", SoberRules.recovery(tracker, daily: sleep, now: now, calendar: calendar), { HealthFormat.duration(minutes: $0) }),
            ("Overnight HRV", SoberRules.recovery(tracker, daily: hrv, now: now, calendar: calendar), { "\(VESSFormat.grams($0))\u{00A0}ms" }),
            ("Resting heart rate", SoberRules.recovery(tracker, daily: resting, now: now, calendar: calendar), { "\(VESSFormat.grams($0))\u{00A0}bpm" }),
        ]
        let shown = rows.filter { $0.1 != nil }
        if !shown.isEmpty {
            VStack(alignment: .leading, spacing: VESSSpacing.xs) {
                VESSSectionHeader(title: "Sleep and recovery")
                VESSRowGroup {
                    ForEach(Array(shown.enumerated()), id: \.offset) { _, row in
                        if let comparison = row.1 {
                            VESSListRow(title: Text(row.0), subtitle: Text("Before: \(row.2(comparison.before))"), value: Text(row.2(comparison.after)), showsChevron: false)
                        }
                    }
                }
                ActivityFootnote(text: Text("Patterns, not causes. Compared with the 4 weeks before you started."))
            }
            .vessRowStyle(.cards)
        }
    }

    /// "You marked 3 of 4 Fridays as hard."
    /// One whole sentence per weekday, with the plural inflected, so no
    /// name is built from a fragment ("Monday" + "s").
    static func patternText(_ pattern: (weekday: Int, hard: Int, of: Int)) -> String {
        let hard = pattern.hard, of = pattern.of
        let text: AttributedString = switch (pattern.weekday - 1) % 7 + 1 {
        case 1: AttributedString(localized: "You marked \(hard) of ^[\(of) Sunday](inflect: true) as hard. From your own check-ins: a pattern, not a cause.")
        case 2: AttributedString(localized: "You marked \(hard) of ^[\(of) Monday](inflect: true) as hard. From your own check-ins: a pattern, not a cause.")
        case 3: AttributedString(localized: "You marked \(hard) of ^[\(of) Tuesday](inflect: true) as hard. From your own check-ins: a pattern, not a cause.")
        case 4: AttributedString(localized: "You marked \(hard) of ^[\(of) Wednesday](inflect: true) as hard. From your own check-ins: a pattern, not a cause.")
        case 5: AttributedString(localized: "You marked \(hard) of ^[\(of) Thursday](inflect: true) as hard. From your own check-ins: a pattern, not a cause.")
        case 6: AttributedString(localized: "You marked \(hard) of ^[\(of) Friday](inflect: true) as hard. From your own check-ins: a pattern, not a cause.")
        default: AttributedString(localized: "You marked \(hard) of ^[\(of) Saturday](inflect: true) as hard. From your own check-ins: a pattern, not a cause.")
        }
        return String(text.characters)
    }

    private func slip(_ tracker: SoberTracker) -> some View {
        VStack(spacing: VESSSpacing.xs) {
            Button("Log a slip") { confirmSlip = true }
                .buttonStyle(.vessQuiet)
                .accessibilityIdentifier("sober.slip")
            Text("No judgement. The streak starts again, and your days stay in your history.")
                .vessTextStyle(.caption)
                .foregroundStyle(VESSColor.tertiaryText)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Actions

    private func checkIn(_ mood: SoberEvent.Mood, tracker: SoberTracker, existing: SoberEvent?) {
        var event = existing ?? SoberEvent(id: UUID(), trackerID: tracker.id, date: AppClock.now, kind: .checkIn(mood))
        event.kind = .checkIn(mood)
        do { try store.save(event) } catch { showError = true }
    }

    private func logSlip(_ tracker: SoberTracker) {
        do {
            try store.save(SoberEvent(id: UUID(), trackerID: tracker.id, date: AppClock.now, kind: .slip(note: nil)))
        } catch {
            showError = true
        }
    }

    private func togglePause(_ tracker: SoberTracker) {
        var updated = tracker
        updated.isPaused.toggle()
        do {
            try store.save(updated)
            Task { await reminders.sync(store: store) }
        } catch {
            showError = true
        }
    }

    private func delete(_ tracker: SoberTracker) {
        do {
            try store.deleteSoberTracker(id: tracker.id)
            haptics.play(.warning)
            Task { await reminders.sync(store: store) }
        } catch {
            showError = true
        }
    }
}

/// A day in S01's month: filled in status/optimal for a sober day, an
/// outline for a slip, quiet before the start and in the future.
private struct SoberDayCell: View {
    let day: Date
    let state: SoberRules.DayState

    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 36

    var body: some View {
        let diameter = min(size, 44)
        ZStack {
            switch state {
            case .sober: Circle().fill(VESSColor.statusOptimal.opacity(0.3))
            case .today: Circle().fill(VESSColor.statusOptimal)
            case .slip: Circle().strokeBorder(VESSColor.secondaryText, lineWidth: 1)
            case .beforeStart, .future: Circle().strokeBorder(VESSColor.divider, lineWidth: 1)
            }
            Text(day, format: .dateTime.day())
                .vessTextStyle(.caption)
                .monospacedDigit()
                .foregroundStyle(state == .today ? VESSColor.background : (state == .future || state == .beforeStart ? VESSColor.tertiaryText : VESSColor.text))
        }
        .frame(width: diameter, height: diameter)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(day, format: .dateTime.day().month(.wide)))
        .accessibilityValue(Self.spoken(state))
    }

    static func spoken(_ state: SoberRules.DayState) -> Text {
        switch state {
        case .sober: Text("Sober")
        case .today: Text("Today")
        case .slip: Text("Slip")
        case .beforeStart: Text("Before the start")
        case .future: Text(verbatim: "")
        }
    }
}

/// "Log a craving", with an optional note that stays private.
private struct CravingSheet: View {
    let tracker: SoberTracker

    @Environment(LocalStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var note = ""
    @State private var showError = false

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: VESSSpacing.lg) {
                Text("Cravings pass. Noting one can help you see when they come.")
                    .vessTextStyle(.bodyM)
                    .foregroundStyle(VESSColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                VESSTextField("Note · optional", text: $note)
                Spacer()
            }
            .padding(.horizontal, VESSSpacing.screenInset)
            .vessContentTop(VESSSpacing.md)
            .vessBottomAction {
                Button("Log craving", action: save)
                    .buttonStyle(.vessPrimary)
                    .accessibilityIdentifier("sober.craving.save")
            }
            .vessSheetHeader("Log a craving", leading: .close { dismiss() })
            .vessErrorAlert(isPresented: $showError)
        }
        .presentationDetents([.medium])
    }

    private func save() {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            try store.save(SoberEvent(id: UUID(), trackerID: tracker.id, date: AppClock.now, kind: .craving(note: trimmed.isEmpty ? nil : trimmed)))
            dismiss()
        } catch {
            showError = true
        }
    }
}

/// "Find support near you": a doctor, the emergency number, and
/// findahelpline.com.
struct SoberSupportSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: VESSRowCard.gap) {
                    VESSRowGroup {
                        VESSRow(title: Text("Talk to a doctor"), subtitle: Text("Your doctor can help you stop safely and find support nearby."), subtitleLineLimit: 4) { EmptyView() }
                        VESSRow(title: Text("In an emergency"), subtitle: Text("Call your local emergency number."), subtitleLineLimit: 3) { EmptyView() }
                    }
                    if let url = URL(string: "https://findahelpline.com") {
                        Link(destination: url) {
                            VESSListRow(systemImage: "phone.bubble", title: Text("Find a helpline"), subtitle: Text("findahelpline.com: free, confidential helplines in your country"))
                        }
                        .buttonStyle(.plain)
                        .vessRowCardBackground()
                        .accessibilityIdentifier("sober.helpline")
                    }
                }
                // One card per row on the sheet's surface (settings-rows.png).
                .vessRowStyle(.cards, onCardSurface: true)
                .padding(.horizontal, VESSSpacing.screenInset)
                .vessContentTop(VESSSpacing.md)
            }
            .vessSheetHeader("Support", leading: .close { dismiss() })
        }
    }
}

/// "Lock Sober with Face ID": asks once each time S01 opens, with the
/// device passcode as the fallback.
private struct SoberLockView: View {
    let onUnlock: () -> Void
    @Environment(\.scenePhase) private var scenePhase
    /// Face ID is asked once per lock, and only while the app is in front
    /// (cancelling it must not ask again).
    @State private var asked = false

    var body: some View {
        VStack(spacing: VESSSpacing.lg) {
            Image(systemName: "lock")
                .font(.largeTitle)
                .foregroundStyle(VESSColor.secondaryText)
                .accessibilityHidden(true)
            Text("Sober is locked.")
                .vessTextStyle(.titleL)
                .foregroundStyle(VESSColor.text)
            Button("Unlock", action: unlock)
                .buttonStyle(.vessPrimary)
                .accessibilityIdentifier("sober.unlock")
        }
        .padding(.horizontal, VESSSpacing.screenInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: scenePhase) {
            guard scenePhase == .active, !asked else { return }
            asked = true
            unlock()
        }
    }

    private func unlock() {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else { onUnlock(); return }
        Task {
            if (try? await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: String(localized: "Unlock Sober"))) == true {
                onUnlock()
            }
        }
    }
}

/// S02 New tracker (or edit one): what to track, since when, a goal, what
/// it costs, how much before, why it matters, and a daily check-in.
struct NewTrackerSheet: View {
    let tracker: SoberTracker?
    let onSaved: (SoberTracker) -> Void

    @Environment(LocalStore.self) private var store
    @Environment(ReminderService.self) private var reminders
    @Environment(\.vessHaptics) private var haptics
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var kind: SoberKind?
    @State private var customName = ""
    @State private var start = AppClock.now
    @State private var goal: Int? = 30
    @State private var cost: Double?
    @State private var unitName = ""
    @State private var baseline: Double?
    @State private var reason = ""
    @State private var checkInOn = false
    @State private var checkInTime = Calendar.current.date(bySettingHour: 21, minute: 0, second: 0, of: AppClock.now) ?? AppClock.now
    @State private var editsCost = false
    @State private var editsBaseline = false
    @State private var editsReason = false
    /// Every S02 row is as tall as one with a subtitle, so the list is even.
    @ScaledMetric(relativeTo: .body) private var rowHeight: CGFloat = 68
    @State private var showError = false

    init(tracker: SoberTracker?, kind: SoberKind?, onSaved: @escaping (SoberTracker) -> Void) {
        self.tracker = tracker
        self.onSaved = onSaved
        _kind = State(initialValue: tracker?.kind ?? kind)
        _customName = State(initialValue: tracker?.customName ?? "")
        _start = State(initialValue: tracker?.startDate ?? AppClock.now)
        _goal = State(initialValue: tracker == nil ? 30 : tracker?.goalDays)
        _cost = State(initialValue: tracker?.costPerUnit)
        _unitName = State(initialValue: tracker?.unitName ?? "")
        _baseline = State(initialValue: tracker?.baselinePerWeek)
        _reason = State(initialValue: tracker?.reason ?? "")
        if let time = tracker?.checkInTime {
            _checkInOn = State(initialValue: true)
            _checkInTime = State(initialValue: Calendar.current.date(bySettingHour: time.hour ?? 21, minute: time.minute ?? 0, second: 0, of: AppClock.now) ?? AppClock.now)
        }
    }

    private var canStart: Bool {
        guard let kind else { return false }
        return kind != .other || !customName.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: VESSSpacing.xl) {
                    VStack(alignment: .leading, spacing: VESSSpacing.sm) {
                        // Sentence-case header, as over the sheet's card rows.
                        VESSSectionHeader(title: "What do you want to track?")
                            .vessSentenceCaseHeaders()
                        LazyVGrid(columns: VESSPickTile.columns(for: dynamicTypeSize), spacing: VESSSpacing.xs) {
                            ForEach(SoberKind.allCases, id: \.self) { option in
                                VESSPickTile(title: Text(option.title), systemImage: option.symbol, isSelected: kind == option, action: { kind = option }, image: option.icon)
                                    .accessibilityIdentifier("sober.kind.\(option.rawValue)")
                            }
                        }
                        if kind == .other {
                            VESSTextField("Name", text: $customName)
                                .accessibilityIdentifier("sober.customName")
                        }
                    }
                    // Every row is a list row (title, optional subtitle, value
                    // and chevron) at the same minimum height; the footnote
                    // sits 16 pt under the last one.
                    VStack(alignment: .leading, spacing: VESSSpacing.md) {
                        VESSRowGroup {
                            VESSDateRow(systemImage: "calendar.circle", title: Text("Sober since"), date: $start, components: .date,
                                        range: Date.distantPast ... AppClock.now, sheetTitle: "Sober since", minHeight: rowHeight)
                                .accessibilityIdentifier("tracker.since")
                            Menu {
                                Picker("Goal", selection: $goal) {
                                    Text("No goal").tag(Int?.none)
                                    ForEach(SoberRules.goalOptions, id: \.self) { days in
                                        Text("^[\(days) day](inflect: true)").tag(Int?.some(days))
                                    }
                                }
                            } label: {
                                VESSListRow(systemImage: "flag", title: Text("Goal"), value: goal.map { Text("^[\($0) day](inflect: true)") } ?? Text("No goal"))
                                    .frame(minHeight: rowHeight)
                            }
                            .buttonStyle(.plain)
                            row(id: "sober.cost", action: { editsCost = true }) {
                                VESSListRow(systemImage: "banknote", title: Text("What it costs you"), subtitle: Text("Optional · for money kept"),
                                            value: cost.map { Text("\($0.formatted(.currency(code: Locale.current.currency?.identifier ?? "EUR"))) \(unitName.isEmpty ? (kind ?? .other).defaultUnit : unitName)") } ?? Text("Add"))
                            }
                            row(id: "sober.baseline", action: { editsBaseline = true }) {
                                VESSListRow(systemImage: "chart.bar", title: Text("How much before, per week"), subtitle: Text(kind == .alcohol ? "Optional · or from your drinks log" : "Optional"),
                                            value: baseline.map { Text(VESSFormat.number($0, fractionLength: 0...1)) } ?? Text("Add"))
                            }
                            row(id: "sober.reason", action: { editsReason = true }) {
                                VESSListRow(systemImage: "heart.text.square", title: Text("Why it matters to you"), subtitle: Text("Only you see this"),
                                            value: SoberSheetText.preview(reason).map { Text(verbatim: $0) } ?? Text("Add"))
                            }
                            ProfileToggleRow(
                                title: Text("Daily check-in"),
                                subtitle: Text("A quiet reminder that never names the habit"),
                                isOn: $checkInOn
                            )
                            .frame(minHeight: rowHeight)
                            if checkInOn {
                                VESSDateRow(systemImage: "clock", title: Text("Time"), date: $checkInTime, components: .hourAndMinute,
                                            sheetTitle: "Check-in time", minHeight: rowHeight)
                                    .accessibilityIdentifier("sober.checkInTime")
                            }
                        }
                        // Card rows on the sheet's card surface.
                        .vessRowStyle(.cards, onCardSurface: true)
                        // Declined before: the check-in can't arrive until it's on in Settings.
                        if checkInOn && reminders.isDenied {
                            NotificationsDeniedNote {
                                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                            }
                        }
                        ActivityFootnote(text: Text("Stays on this iPhone. Coach sees it only if you allow it in You › Privacy. You can add more than one tracker."))
                    }
                }
                .padding(.horizontal, VESSSpacing.screenInset)
                .vessContentTop(VESSSpacing.md)
                .padding(.bottom, VESSSpacing.xl)
            }
            .vessBottomAction {
                Button(tracker == nil ? "Start tracking" : "Save", action: save)
                    .buttonStyle(.vessPrimary)
                    .disabled(!canStart)
                    .accessibilityIdentifier("sober.save")
            }
            .vessSheetHeader(tracker == nil ? "New tracker" : "Edit tracker", leading: .close { dismiss() })
            .sheet(isPresented: $editsCost) {
                NumberEditSheet(title: "Cost of \(unitName.isEmpty ? (kind ?? .other).defaultUnit : unitName)", unit: Locale.current.currencySymbol ?? "€",
                                value: cost ?? 5, range: 0...1000, step: 0.5, fractionDigits: 2) { cost = $0 }
            }
            .sheet(isPresented: $editsBaseline) {
                NumberEditSheet(title: "Per week before", unit: "", value: baseline ?? 7, range: 0...500, step: 1) { baseline = $0 }
            }
            .sheet(isPresented: $editsReason) {
                SoberReasonSheet(text: reason) { reason = $0 }
            }
            .vessErrorAlert(isPresented: $showError)
        }
    }

    /// A tappable list row at the sheet's row height.
    private func row<Label: View>(id: String, action: @escaping () -> Void, @ViewBuilder label: () -> Label) -> some View {
        Button(action: action) {
            label().frame(minHeight: rowHeight)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    private func save() {
        guard let kind else { return }
        let parts = Calendar.current.dateComponents([.hour, .minute], from: checkInTime)
        let trimmedReason = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        let value = SoberTracker(
            id: tracker?.id ?? UUID(),
            kind: kind,
            customName: kind == .other ? customName.trimmingCharacters(in: .whitespaces) : nil,
            startDate: min(start, AppClock.now),
            goalDays: goal,
            costPerUnit: cost,
            unitName: unitName.isEmpty ? nil : unitName,
            baselinePerWeek: baseline,
            reason: trimmedReason.isEmpty ? nil : trimmedReason,
            checkInTime: checkInOn ? DateComponents(hour: parts.hour, minute: parts.minute) : nil,
            isPaused: tracker?.isPaused ?? false,
            createdAt: tracker?.createdAt ?? AppClock.now
        )
        do {
            try store.save(value)
            haptics.play(.success)
            if checkInOn {
                Task {
                    _ = await reminders.requestPermissionIfNeeded()
                    await reminders.sync(store: store)
                }
            } else {
                Task { await reminders.sync(store: store) }
            }
            onSaved(value)
            dismiss()
        } catch {
            showError = true
        }
    }
}

/// What S02's rows show. Pure, for tests.
enum SoberSheetText {
    /// "Today", else "12 Oct 2026".
    static func day(_ date: Date, now: Date = AppClock.now, calendar: Calendar = .current) -> String {
        VESSDateSheet.text(date, components: .date, now: now, calendar: calendar)
    }

    /// The note's first three words ("more energy in…"), or `nil` when empty.
    static func preview(_ note: String, words: Int = 3) -> String? {
        let parts = note.split(whereSeparator: \.isWhitespace)
        guard !parts.isEmpty else { return nil }
        let head = parts.prefix(words).joined(separator: " ")
        return parts.count > words ? head + "…" : head
    }
}

/// A small sheet for S02's "Why it matters to you": a few lines of text,
/// private to this iPhone.
private struct SoberReasonSheet: View {
    let onSave: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var text: String
    @FocusState private var isFocused: Bool

    init(text: String, onSave: @escaping (String) -> Void) {
        self.onSave = onSave
        _text = State(initialValue: text)
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: VESSSpacing.md) {
                TextField("Why it matters to you", text: $text,
                          prompt: Text("For example: more energy in the mornings").foregroundStyle(VESSColor.tertiaryText),
                          axis: .vertical)
                    .lineLimit(3...6)
                    .font(.body)
                    .foregroundStyle(VESSColor.text)
                    .focused($isFocused)
                    .padding(VESSSpacing.md)
                    .background(VESSColor.fill, in: RoundedRectangle(cornerRadius: VESSRadius.control, style: .continuous))
                    .accessibilityIdentifier("sober.reasonField")
                Text("Only you see this. It stays on this iPhone and is never sent to Coach.")
                    .vessTextStyle(.caption)
                    .foregroundStyle(VESSColor.tertiaryText)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Save") {
                    onSave(text.trimmingCharacters(in: .whitespacesAndNewlines))
                    dismiss()
                }
                .buttonStyle(.vessPrimary)
                .accessibilityIdentifier("sober.reasonSave")
            }
            .padding(VESSSpacing.screenInset)
            .frame(maxHeight: .infinity, alignment: .top)
            .background(VESSColor.card)
            .vessSheetHeader("Why it matters to you", leading: .close { dismiss() })
            .onAppear { isFocused = true }
        }
        // Sized to its content; it rides above the keyboard.
        .presentationDetents([.height(340)])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(VESSRadius.sheet)
    }
}

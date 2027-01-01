import SwiftUI

/// The pushes the hydration screens share, by value on the stack's path.
enum HydrationRoute: Hashable {
    case hydration
    case history
    case caffeine(day: Date)
    case alcohol
}

extension View {
    /// Registers W01 and what it opens. On every stack that pushes it.
    func hydrationDestinations() -> some View {
        navigationDestination(for: HydrationRoute.self) { route in
            switch route {
            case .hydration: HydrationView()
            case .history: HydrationHistoryView()
            case .caffeine(let day): CaffeineView(day: day)
            case .alcohol: AlcoholView()
            }
        }
    }
}

/// W01 Hydration: today's water against the target, quick add, what counted
/// (from each drink's own share), caffeine, the drinks through the day, and
/// the last 7 days. Pushed from Today › Hydration and the water bar, and
/// from Nutrition › Drinks. The drink sheet stays the way to add any drink.
struct HydrationView: View {
    @Environment(LocalStore.self) private var store
    @Environment(FoodLogUndo.self) private var undo
    @Environment(\.vessHaptics) private var haptics
    @Environment(\.vessOpenAdd) private var openAdd
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var editing: HydrationLog?
    @State private var addsCustom = false
    @State private var showError = false

    private let calendar = Calendar.current

    /// The quick-add sizes: Glass, Bottle, Large bottle, with their own
    /// outline icons (Redesign/Brand/icons). The cup is only for caffeine.
    private static let quickSizes: [(milliliters: Double, title: LocalizedStringResource, icon: String)] = [
        (250, "Glass", "water-glass"),
        (330, "Bottle", "water-bottle"),
        (500, "Large bottle", "water-bottle-large"),
    ]

    var body: some View {
        let now = AppClock.now
        if let profile = store.profile {
            let logs = store.hydrationLogs(on: now, calendar: calendar).sorted { $0.loggedAt < $1.loggedAt }
            let progress = HydrationProgress(logs: logs, targetMilliliters: profile.waterTargetMilliliters, day: now, calendar: calendar)
            let week = HydrationBreakdown.dailyTotals(
                store.hydrationLogs(from: calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: now)) ?? now, to: now),
                days: 7, endingOn: now, calendar: calendar
            )

            ScrollView {
                VStack(alignment: .leading, spacing: VESSSpacing.section) {
                    header(progress: progress, lastDrink: logs.last?.loggedAt, now: now)
                    quickAdd(profile: profile)
                    // Undo of the day's last drink opens these as it does the row.
                    if !logs.isEmpty {
                        whatCounted(HydrationBreakdown(logs: logs))
                            .vessSwipeListTransition()
                    }
                    caffeineRow(logs: logs, now: now)
                    if !logs.isEmpty {
                        throughTheDay(logs: logs, now: now)
                            .vessSwipeListTransition()
                    }
                    lastSevenDays(week, target: profile.waterTargetMilliliters, now: now)
                    if !logs.isEmpty {
                        ActivityFootnote(text: Text(Self.footnote(HydrationBreakdown(logs: logs))))
                            .vessSwipeListTransition()
                    }
                    HowItsCalculatedLink(anchor: .hydration)
                }
                .padding(.horizontal, VESSSpacing.screenInset)
                .padding(.bottom, VESSSpacing.huge)
                // Every section header bold and in sentence case.
                .vessSentenceCaseHeaders()
            }
            #if DEBUG
            // The swipe clip (`-swipeDemo`) starts with today's drinks in view.
            // Only at first: no re-anchoring when a deleted row shrinks the page.
            .defaultScrollAnchor(SwipeDemo.isOn ? UnitPoint(x: 0.5, y: 0.62) : nil, for: .initialOffset)
            #endif
            .vessSwipeActionsGroup()
            .vessScreenBackground(.hydration)
            .vessDetailTitle("Hydration")
            .vessHidesTabBar()
            .sheet(item: $editing) { log in EditDrinkSheet(log: log, day: now) }
            .sheet(isPresented: $addsCustom) {
                NumberEditSheet(title: "Water", unit: "ml", value: 250, range: 50...2000, step: 50) { addWater($0, profile: profile) }
            }
            .vessErrorAlert(isPresented: $showError)
        }
    }

    // MARK: Sections

    /// The ring (water counted against the target, the last drink) and a
    /// calm line from the day's pace (`DaySummary`).
    private func header(progress: HydrationProgress, lastDrink: Date?, now: Date) -> some View {
        let target = VESSFormat.liters(fromMilliliters: progress.targetMilliliters)
        let sublabel = Text("of \(target)\u{00A0}L")
        let detail = lastDrink.map { Text("last \(VESSFormat.time($0))") }
        return VStack(spacing: VESSSpacing.xl) {
            VESSScoreRing(
                value: VESSFormat.liters(fromMilliliters: progress.consumedMilliliters),
                unit: "L",
                label: "Hydration",
                sublabel: sublabel,
                progress: progress.fractionComplete,
                metric: .water,
                sublabelDetail: detail,
                layout: .centered
            )
            .accessibilityIdentifier("hydration.ring")
            Text(Self.headline(progress: progress, now: now, calendar: calendar))
                .vessTextStyle(.editorialL)
                .foregroundStyle(VESSColor.text)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity)
        .vessOnBand()
    }

    /// Done, behind or on track, from the same pace rule Today uses.
    static func headline(progress: HydrationProgress, now: Date, calendar: Calendar) -> LocalizedStringResource {
        if progress.consumedMilliliters == 0 { return "No drinks logged yet today." }
        if progress.isTargetReached { return "Water target reached for today." }
        let pace = DaySummary.expectedPace(day: now, now: now, calendar: calendar)
        let behind = pace >= DaySummary.minimumPace && progress.fractionComplete < pace * DaySummary.behindThreshold
        return behind ? "A little behind for this time of day." : "On track for this time of day."
    }

    private func quickAdd(profile: UserProfile) -> some View {
        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            VESSSectionHeader(title: "Quick add · Water", actionTitle: "All drinks", action: { openAdd(.drink) })
            LazyVGrid(columns: VESSPickTile.columns(for: dynamicTypeSize), spacing: VESSSpacing.xs) {
                ForEach(Self.quickSizes, id: \.milliliters) { size in
                    VESSPickTile(title: Text("\(VESSFormat.milliliters(size.milliliters))\u{00A0}ml"), systemImage: "drop", isSelected: false, action: {
                        addWater(size.milliliters, profile: profile)
                    }, image: Image(size.icon))
                    .accessibilityLabel(Text("Add \(VESSFormat.milliliters(size.milliliters)) milliliters of water, \(Text(size.title))"))
                    .accessibilityIdentifier("hydration.add\(Int(size.milliliters))")
                }
                VESSPickTile(title: Text("Custom"), systemImage: "slider.horizontal.3", isSelected: false) { addsCustom = true }
                    .accessibilityLabel("Add a custom amount of water")
                    .accessibilityIdentifier("hydration.addCustom")
            }
        }
    }

    /// A stacked bar of what counted, then a row per drink group.
    private func whatCounted(_ breakdown: HydrationBreakdown) -> some View {
        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            VESSSectionHeader(title: "What counted · \(VESSFormat.liters(fromMilliliters: breakdown.countedMilliliters))\u{00A0}L")
            CountedBar(rows: breakdown.rows.filter { !$0.countsNothing }, total: breakdown.countedMilliliters)
            VESSRowGroup {
                ForEach(breakdown.rows, id: \.group) { row in
                    countedRow(row)
                }
                // Alcohol always has its row: it explains that it doesn't
                // count, and opens A01.
                if !breakdown.rows.contains(where: { $0.group == .alcohol }) {
                    countedRow(.init(group: .alcohol, volumeMilliliters: 0, countedMilliliters: 0))
                }
            }
            .vessListChanges(breakdown.rows.map(\.countedMilliliters))
        }
        // One card per drink group under the card-row header.
        .vessRowStyle(.cards)
        // A deleted drink counts the totals down.
        .vessNumericTransition()
    }

    @ViewBuilder
    private func countedRow(_ row: HydrationBreakdown.Row) -> some View {
        let value: Text = row.countsNothing
            ? Text("Doesn't count")
            : row.countedPercent >= 100
                ? Text("\(VESSFormat.liters(fromMilliliters: row.countedMilliliters))\u{00A0}L")
                : Text("\(VESSFormat.liters(fromMilliliters: row.countedMilliliters))\u{00A0}L · counts \(row.countedPercent)\u{00A0}%")
        if row.group == .alcohol {
            // Alcohol · Doesn't count › A01.
            NavigationLink(value: HydrationRoute.alcohol) {
                VESSListRow(title: Text(Self.title(row.group)), value: value)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("hydration.alcohol")
        } else {
            VESSListRow(title: Text(Self.title(row.group)), value: value, showsChevron: false)
        }
    }

    static func title(_ group: HydrationBreakdown.Group) -> LocalizedStringResource {
        switch group {
        case .water: "Water and sparkling"
        case .tea: "Tea"
        case .coffee: "Coffee"
        case .other: "Other drinks"
        case .alcohol: "Alcohol"
        }
    }

    /// "Caffeine today · Last at 15:40 · 95 / 400 mg", to the Caffeine screen.
    private func caffeineRow(logs: [HydrationLog], now: Date) -> some View {
        let total = CaffeineModel.total(logs, on: now, calendar: calendar)
        let last = logs.last { $0.caffeineMilligrams > 0 }
        // Its own card.
        return VESSRowGroup {
            NavigationLink(value: HydrationRoute.caffeine(day: now)) {
                VESSListRow(
                    systemImage: dynamicTypeSize.isAccessibilitySize ? nil : "cup.and.saucer",
                    title: Text("Caffeine today"),
                    subtitle: last.map { Text("Last at \(VESSFormat.time($0.loggedAt))") },
                    value: Text("\(VESSFormat.grams(total)) / \(VESSFormat.grams(CaffeineModel.dailyLimit(for: store.profile)))\u{00A0}mg")
                )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("hydration.caffeine")
        }
        .vessRowStyle(.cards)
    }

    /// The timeline, then today's drinks, newest first: tap to edit, swipe
    /// to delete (with Undo).
    private func throughTheDay(logs: [HydrationLog], now: Date) -> some View {
        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            VESSSectionHeader(title: "Today · ^[\(logs.count) drink](inflect: true)")
                .vessNumericTransition()
            HydrationTimeline(logs: logs, now: now, calendar: calendar)
            VESSRowGroup {
                ForEach(logs.sorted(by: HydrationLog.isNewerFirst)) { log in
                    VESSSwipeActions(onTap: { editing = log }, actions: [.delete { delete(log) }]) {
                        DrinkLogRow(log: log)
                    }
                    .accessibilityHint("Edit, or delete")
                    .accessibilityIdentifier("hydration.log")
                    .transition(.opacity)
                }
            }
            .vessListChanges(logs.map(\.id))
        }
        // One card per drink, swipe to delete as before.
        .vessRowStyle(.cards)
    }

    private func lastSevenDays(_ week: [HydrationBreakdown.DayTotal], target: Double, now: Date) -> some View {
        let average = HydrationBreakdown.weekAverage(week, today: now, calendar: calendar)
        return VStack(alignment: .leading, spacing: VESSSpacing.md) {
            Group {
                if let average {
                    VESSSectionHeader(title: "Last 7 days · avg \(VESSFormat.liters(fromMilliliters: average.milliliters))\u{00A0}L")
                } else {
                    VESSSectionHeader(title: "Last 7 days")
                }
            }
            .overlay(alignment: .trailing) {
                NavigationLink(value: HydrationRoute.history) {
                    HStack(spacing: 2) {
                        Text("History").vessTextStyle(.bodyS)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(VESSColor.tertiaryText)
                            .accessibilityHidden(true)
                    }
                    .foregroundStyle(VESSColor.secondaryText)
                    .frame(minWidth: VESSHitTarget.minimum, minHeight: VESSHitTarget.minimum, alignment: .trailing)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("hydration.history")
            }
            VESSWeekBars(
                bars: week.map { .init(day: $0.day, value: $0.countedMilliliters) },
                target: target,
                targetLabel: "\(VESSFormat.liters(fromMilliliters: target))\u{00A0}L",
                tint: VESSColor.water,
                highlightsReached: true
            )
            Group {
                if average == nil {
                    Text("An average needs three days with drinks logged, not counting today.")
                } else {
                    Text("Dashed line is your \(VESSFormat.liters(fromMilliliters: target))\u{00A0}L target. Today is still in progress.")
                }
            }
            .vessTextStyle(.bodyS)
            .foregroundStyle(VESSColor.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// From the same shares as What counted: "Water and sparkling count
    /// fully, tea at 90 %. Alcohol doesn't count. …"
    static func footnote(_ breakdown: HydrationBreakdown) -> String {
        let parts = breakdown.rows.filter { !$0.countsNothing }.map { row -> String in
            let name = String(localized: title(row.group))
            return row.countedPercent >= 100
                ? String(localized: "\(name) count fully")
                : String(localized: "\(name) at \(row.countedPercent)\u{00A0}%")
        }
        var text = parts.isEmpty ? "" : ListFormatter.localizedString(byJoining: parts) + ". "
        if breakdown.rows.contains(where: \.countsNothing) {
            text += breakdown.rows.contains { $0.group == .alcohol }
                ? String(localized: "Alcohol doesn't count. ")
                : String(localized: "Drinks set to 0\u{00A0}% don't count. ")
        }
        text += String(localized: "Shares are estimates you can change per drink; your target is in You › Goals.")
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    // MARK: Actions

    private func addWater(_ milliliters: Double, profile: UserProfile) {
        let preset = DrinkPreset.water
        let drink = preset.drink(name: String(localized: preset.title), hydrationContributionPercent: DrinkFacts.contributionPercent(preset, profile: profile))
        let log = drink.log(userID: profile.id, volumeMilliliters: milliliters, at: AppClock.now)
        do {
            try store.add(log)
            // The toast's Undo, and its success haptic (MOTION.md).
            undo.show(Text("Added \(VESSFormat.milliliters(milliliters))\u{00A0}ml of water")) { store in
                try store.deleteHydrationLog(id: log.id)
            }
        } catch {
            showError = true
        }
    }

    private func delete(_ log: HydrationLog) {
        do {
            try store.deleteHydrationLog(id: log.id)
            haptics.play(.warning)
            undo.showDeleted(Text("Deleted \(log.drinkName)")) { store in
                try store.restore(log)
            }
        } catch {
            showError = true
        }
    }
}

/// What counted as one bar: a segment per group in the water hue, fuller
/// to lighter, widths by what each group counted.
private struct CountedBar: View {
    let rows: [HydrationBreakdown.Row]
    let total: Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let opacities: [Double] = [1, 0.6, 0.4, 0.25]

    var body: some View {
        GeometryReader { proxy in
            HStack(spacing: 2) {
                ForEach(Array(rows.enumerated()), id: \.element.group) { index, row in
                    Capsule()
                        .fill(VESSColor.water.opacity(Self.opacities[min(index, Self.opacities.count - 1)]))
                        .frame(width: max(proxy.size.width * row.countedMilliliters / max(total, 1) - 2, 4))
                }
            }
        }
        .frame(height: VESSSpacing.xs)
        .animation(reduceMotion ? nil : VESSMotion.ringChange, value: rows.map(\.countedMilliliters))
        .accessibilityHidden(true)
    }
}

/// The last 30 days of water counted against the target, newest first.
struct HydrationHistoryView: View {
    @Environment(LocalStore.self) private var store

    private let calendar = Calendar.current
    private static let days = 30

    var body: some View {
        let now = AppClock.now
        let target = store.profile?.waterTargetMilliliters ?? 0
        let start = calendar.date(byAdding: .day, value: -(Self.days - 1), to: calendar.startOfDay(for: now)) ?? now
        let totals = HydrationBreakdown.dailyTotals(store.hydrationLogs(from: start, to: now), days: Self.days, endingOn: now, calendar: calendar)

        ScrollView {
            VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
                VESSSectionHeader(title: "Last \(Self.days) days")
                VESSRowGroup {
                    ForEach(totals.reversed(), id: \.day) { day in
                        VESSListRow(
                            title: Text(day.day, format: .dateTime.weekday(.abbreviated).day().month(.abbreviated)),
                            value: day.hasDrinks
                                ? Text("\(VESSFormat.liters(fromMilliliters: day.countedMilliliters)) of \(VESSFormat.liters(fromMilliliters: target))\u{00A0}L")
                                : Text("No drinks logged"),
                            showsChevron: false
                        )
                    }
                }
            }
            // One card per day.
            .vessRowStyle(.cards)
            .padding(.horizontal, VESSSpacing.screenInset)
            .padding(.bottom, VESSSpacing.huge)
        }
        .vessScreenBackground(.hydration)
        .vessDetailTitle("History")
        .vessHidesTabBar()
    }
}

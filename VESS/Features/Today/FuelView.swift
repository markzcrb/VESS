import SwiftUI

/// The pushes F01 makes, by value on the stack's path.
enum FuelRoute: Hashable {
    case fuel
    case history
    case energy
    case macros
    case insights
}

extension View {
    /// Registers F01 and what it opens. On every stack that pushes it.
    func fuelDestinations() -> some View {
        navigationDestination(for: FuelRoute.self) { route in
            switch route {
            case .fuel: FuelView()
            case .history: FuelHistoryView()
            case .energy: EnergyDetailView()
            case .macros: MacrosDetailView()
            case .insights: InsightsView()
            }
        }
    }
}

/// F01 Fuel: today's score and exactly what makes it (`FuelScore.parts`,
/// the code's own weights), today against the targets, how Fuel works in
/// words generated from the same rules, and the last 7 days. Pushed from
/// Today (the big ring and the line under it) and from Insights.
struct FuelView: View {
    @Environment(LocalStore.self) private var store
    @State private var showInfo = false

    private let calendar = Calendar.current

    var body: some View {
        let now = AppClock.now
        if let profile = store.profile {
            let start = calendar.startOfDay(for: now)
            let weekStart = calendar.date(byAdding: .day, value: -6, to: start) ?? start
            let historyStart = calendar.date(byAdding: .day, value: -MealRegularity.historyDays, to: weekStart) ?? weekStart
            let entries = store.foodEntries(from: historyStart, to: now)
            let drinks = store.hydrationLogs(from: weekStart, to: now)
            let fuel = Self.score(on: now, entries: entries, drinks: drinks, profile: profile, now: now, calendar: calendar)
            let todayEntries = entries.filter { calendar.isDate($0.loggedAt, inSameDayAs: now) }
            let summary = DaySummary(
                entries: todayEntries, hydrationLogs: drinks, targets: profile.nutritionTargets,
                waterTargetMilliliters: profile.waterTargetMilliliters, day: now, now: now, calendar: calendar
            )
            let week = (0..<7).reversed().compactMap { back -> (day: Date, value: Int?)? in
                guard let day = calendar.date(byAdding: .day, value: -back, to: start) else { return nil }
                return (day, Self.score(on: day, entries: entries, drinks: drinks, profile: profile, now: now, calendar: calendar)?.value)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: VESSSpacing.section) {
                    header(fuel: fuel, entries: todayEntries)
                        // The ring and its lines sit on the band's strong part.
                        .vessOnBand()
                    if let fuel {
                        whatMakes(fuel)
                    }
                    againstTargets(summary, fiberTarget: profile.dailyFiberTargetGrams)
                    VESSInsightCard(kicker: Text("How Fuel works"), text: Text(Self.howItWorks(fuel)), linkTitle: nil)
                    lastSevenDays(week, now: now)
                    ActivityFootnote(text: Text("Fuel is a daily summary of how today's logging lines up with your targets. It isn't a medical score."))
                    HowItsCalculatedLink(anchor: .energy)
                }
                .padding(.horizontal, VESSSpacing.screenInset)
                .padding(.bottom, VESSSpacing.huge)
            }
            .vessScreenBackground()
            .vessDetailTitle("Fuel")
            .vessHidesTabBar()
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    VESSToolbarInfoButton(label: "How Fuel is calculated") { showInfo = true }
                }
            }
            .sheet(isPresented: $showInfo) { FuelInfoSheet(fuel: fuel) }
        }
    }

    /// A day's score, built the way Today builds it.
    static func score(on day: Date, entries: [FoodLogEntry], drinks: [HydrationLog], profile: UserProfile, now: Date, calendar: Calendar) -> FuelScore? {
        FuelScore.day(day, entries: entries, drinks: drinks, targets: profile.nutritionTargets,
                      waterTargetMilliliters: profile.waterTargetMilliliters, now: now, calendar: calendar)
    }

    // MARK: Sections

    private func header(fuel: FuelScore?, entries: [FoodLogEntry]) -> some View {
        let logged = MealType.dayOrder.filter { !entries.entries(for: $0).isEmpty }.count
        return VStack(spacing: VESSSpacing.xl) {
            VESSScoreRing(
                value: fuel.map { "\($0.value)" } ?? "—",
                label: "Fuel",
                sublabel: Text("\(logged) of \(MealType.dayOrder.count) meals logged"),
                progress: Double(fuel?.value ?? 0) / 100,
                layout: .centered
            )
            .accessibilityIdentifier("fuel.ring")
            Text(Self.headline(fuel))
                .vessTextStyle(.editorialL)
                .foregroundStyle(VESSColor.text)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity)
    }

    /// Calm and factual, from the parts: the one furthest from full marks.
    static func headline(_ fuel: FuelScore?) -> LocalizedStringResource {
        guard let fuel else { return "Fuel starts once you log your first food today." }
        guard let weakest = fuel.parts.filter({ $0.score < 0.85 }).min(by: { $0.score < $1.score }) else {
            return "Every part of Fuel is on track today."
        }
        switch weakest.kind {
        case .energy: return "Energy is the one to watch so far."
        case .protein: return "Protein is the one to watch so far."
        case .hydration: return "Hydration is the one to watch so far."
        case .regularity: return "Meal timing is the one to watch so far."
        }
    }

    private func whatMakes(_ fuel: FuelScore) -> some View {
        VStack(spacing: VESSSpacing.sm + 2) {
            VESSSectionHeader(title: "What makes \(fuel.value)")
            VESSRowGroup(staggered: true) {
                ForEach(fuel.parts, id: \.kind) { part in
                    VESSStatusRow(
                        systemImage: Self.symbol(part.kind),
                        label: Self.title(part.kind),
                        value: "\(part.points) / \(part.maxPoints)",
                        level: StatusLevel.fuelPart(part.score).vessLevel
                    )
                }
            }
            .vessHairlineBottom()
            VESSLegendChip(text: Text("Low · Sufficient · Optimal"), showsTriangles: false)
        }
    }

    static func title(_ kind: FuelScore.Part.Kind) -> LocalizedStringResource {
        switch kind {
        case .energy: "Energy"
        case .protein: "Protein"
        case .hydration: "Hydration"
        case .regularity: "Meal timing"
        }
    }

    static func symbol(_ kind: FuelScore.Part.Kind) -> String {
        switch kind {
        case .energy: "flame"
        case .protein: "fish"
        case .hydration: "drop"
        case .regularity: "clock"
        }
    }

    private func againstTargets(_ summary: DaySummary, fiberTarget: Double) -> some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xs) {
            VESSSectionHeader(title: "Today against your targets")
            VESSRowGroup {
                NavigationLink(value: FuelRoute.energy) {
                    VESSTargetRow(systemImage: "flame", title: Text("Energy"), value: Text("\(VESSFormat.calories(summary.consumed.calories)) of \(VESSFormat.calories(summary.targets.calories))\u{00A0}kcal"),
                                  progress: Self.share(summary.consumed.calories, of: summary.targets.calories), tint: VESSMetricKind.energy.tint)
                }
                .buttonStyle(.vessPress)
                NavigationLink(value: FuelRoute.macros) {
                    VESSTargetRow(systemImage: "fish", title: Text("Protein"), value: Text("\(VESSFormat.grams(summary.consumed.proteinGrams)) of \(VESSFormat.grams(summary.targets.proteinGrams))\u{00A0}g"),
                                  progress: Self.share(summary.consumed.proteinGrams, of: summary.targets.proteinGrams), tint: VESSMetricKind.protein.tint)
                }
                .buttonStyle(.vessPress)
                // Fibre has a target but isn't part of Fuel. Neutral, as on
                // Macros: there is no fibre hue.
                NavigationLink(value: FuelRoute.macros) {
                    VESSTargetRow(systemImage: "leaf", title: Text("Fibre"), value: Text("\(VESSFormat.grams(summary.consumed.fiberGrams ?? 0)) of \(VESSFormat.grams(fiberTarget))\u{00A0}g"),
                                  progress: Self.share(summary.consumed.fiberGrams ?? 0, of: fiberTarget), tint: VESSMetricKind.fuel.tint)
                }
                .buttonStyle(.vessPress)
                NavigationLink(value: HydrationRoute.hydration) {
                    VESSTargetRow(systemImage: "drop", title: Text("Hydration"), value: Text("\(VESSFormat.liters(fromMilliliters: summary.hydration.consumedMilliliters)) of \(VESSFormat.liters(fromMilliliters: summary.hydration.targetMilliliters))\u{00A0}L"),
                                  progress: Self.share(summary.hydration.consumedMilliliters, of: summary.hydration.targetMilliliters), tint: VESSMetricKind.water.tint)
                }
                .buttonStyle(.vessPress)
                .accessibilityIdentifier("fuel.hydration")
            }
            // Each target its own card, as Today's breakdown; the header
            // stays caps.
            .vessRowStyle(.cards)
        }
    }

    /// Share of a target for a row's bar; nothing without a target.
    private static func share(_ value: Double, of target: Double) -> Double {
        target > 0 ? value / target : 0
    }

    /// The rules in words, from `FuelScore`'s own weights and limits.
    static func howItWorks(_ fuel: FuelScore?) -> String {
        func points(_ weight: Double) -> Int { Int((weight * 100).rounded()) }
        let full = String(localized: "Fuel adds up parts of today: energy against your target (\(points(FuelScore.energyWeight)) points), protein (\(points(FuelScore.proteinWeight))), hydration (\(points(FuelScore.hydrationWeight))) and meal timing near your usual times (\(points(FuelScore.regularityWeight))).")
        let rescaled = fuel?.components.regularity == nil
            ? " " + String(localized: "Until there are a few days of meal times, meal timing is left out and the other parts share its points.")
            : ""
        let over = String(localized: "Going well past your energy target costs energy points too. Alcohol's energy doesn't count toward Fuel.")
        return full + rescaled + " " + over
    }

    private func lastSevenDays(_ week: [(day: Date, value: Int?)], now: Date) -> some View {
        let past = week.filter { !calendar.isDate($0.day, inSameDayAs: now) }.compactMap(\.value)
        let average = past.count >= HydrationBreakdown.daysForAverage ? Int((Double(past.reduce(0, +)) / Double(past.count)).rounded()) : nil
        return VStack(alignment: .leading, spacing: VESSSpacing.md) {
            Group {
                if let average {
                    VESSSectionHeader(title: "Last 7 days · avg \(average)")
                } else {
                    VESSSectionHeader(title: "Last 7 days")
                }
            }
            .overlay(alignment: .trailing) {
                NavigationLink(value: FuelRoute.history) {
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
                .accessibilityIdentifier("fuel.history")
            }
            VESSWeekBars(
                bars: week.map { .init(day: $0.day, value: Double($0.value ?? 0)) },
                target: Double(average ?? 100),
                targetLabel: average.map { "\($0)" } ?? "100",
                tint: VESSColor.text
            )
            Text(average == nil
                 ? "An average needs three days with food logged, not counting today."
                 : "Dashed line is your average. Today is still in progress.")
                .vessTextStyle(.bodyS)
                .foregroundStyle(VESSColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The last 30 days of Fuel, newest first.
struct FuelHistoryView: View {
    @Environment(LocalStore.self) private var store

    private let calendar = Calendar.current
    private static let days = 30

    var body: some View {
        let now = AppClock.now
        let start = calendar.startOfDay(for: now)
        let first = calendar.date(byAdding: .day, value: -(Self.days - 1), to: start) ?? start
        let entries = store.foodEntries(from: calendar.date(byAdding: .day, value: -MealRegularity.historyDays, to: first) ?? first, to: now)
        let drinks = store.hydrationLogs(from: first, to: now)

        ScrollView {
            VStack(alignment: .leading, spacing: VESSSpacing.xs) {
                VESSSectionHeader(title: "Last \(Self.days) days")
                VESSRowGroup {
                    ForEach(0..<Self.days, id: \.self) { back in
                        let day = calendar.date(byAdding: .day, value: -back, to: start) ?? start
                        let fuel = store.profile.flatMap { FuelView.score(on: day, entries: entries, drinks: drinks, profile: $0, now: now, calendar: calendar) }
                        VESSListRow(
                            title: Text(day, format: .dateTime.weekday(.abbreviated).day().month(.abbreviated)),
                            value: fuel.map { Text("\($0.value)") } ?? Text("No food logged"),
                            showsChevron: false
                        )
                    }
                }
                .vessHairlineBottom()
            }
            .padding(.horizontal, VESSSpacing.screenInset)
            .padding(.bottom, VESSSpacing.huge)
        }
        .vessScreenBackground()
        .vessDetailTitle("History")
        .vessHidesTabBar()
    }
}

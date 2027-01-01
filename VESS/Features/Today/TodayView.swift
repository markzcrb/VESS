import SwiftUI

/// Today (01-today): the day at a glance. Strip, Fuel ring, one editorial
/// line, the breakdown, an insight, intake, meals and hydration. Variants:
/// first log (S1), syncing with Apple Health (S2), full day (I09).
struct TodayView: View {
    /// Bumped by `VESSOpenCoachAction`: opens Coach.
    var coachRequests = 0

    @Environment(LocalStore.self) private var store
    @Environment(HealthDataStore.self) private var health
    @Environment(\.vessOpenAdd) private var openAdd
    @Environment(\.vessOpenDiary) private var openDiary
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var addFood: AddFoodRequest?
    /// Every push from Today is a value on this path, so a refresh of Today
    /// (Apple Health, a new log) never drops a screen pushed on top of
    /// another (Steps › Statistics snapped back when pushes mixed state-driven
    /// destinations with value links).
    @State private var path = NavigationPath()
    @State private var showFuelInfo = false
    /// A ring tapped in the strip, pushed to its detail screen.
    @State private var showEditRings = false
    @State private var undoLog: HydrationLog?
    @State private var undoDismissal: Task<Void, Never>?
    @State private var waterAddCount = 0
    @State private var showError = false

    private let calendar = Calendar.current
    /// The day's figures as last shown, reused while a screen is pushed over
    /// Today: a write there (a swipe-delete in Hydration) then doesn't
    /// re-fetch and re-score Today underneath. Not observed; back on Today
    /// (the path empties) they're worked out again.
    @State private var shown = ShownDay()
    @State private var coveredRefresh: Task<Void, Never>?

    var body: some View {
        NavigationStack(path: $path) {
            if let profile = store.profile {
                content(profile: profile, now: AppClock.now)
                    // Activity's pushes (workouts, history, statistics) are
                    // registered at the stack root so every link can find them.
                    .activityDestinations()
                    .healthDestinations()
                    .hydrationDestinations()
                    .fuelDestinations()
                    .vessDismissesUndoOnNavigation(path: path.count)
            }
        }
        .environment(\.vessPush, VESSPushAction { path.append($0) })
        // A write under a pushed screen: refresh the reused figures a little
        // later, off the write's frames, so Today is current when it slides
        // back in (the path may empty only once the pop has finished).
        .onChange(of: store.changeCount) {
            #if DEBUG
            SwipeTrace.event("today.changeCount")
            #endif
            guard !path.isEmpty else { return }
            coveredRefresh?.cancel()
            coveredRefresh = Task {
                try? await Task.sleep(for: VESSMotion.coveredRefreshDelay)
                guard !Task.isCancelled, !path.isEmpty, let profile = store.profile else { return }
                #if DEBUG
                let span = SwipeTrace.begin("today.coveredRefresh")
                defer { SwipeTrace.end(span) }
                #endif
                shown.figures = figures(profile: profile, now: AppClock.now)
            }
        }
        #if DEBUG
        // The swipe clip opens on Hydration's drinks.
        .onAppear { if SwipeDemo.isOn, !SwipeDemo.isFood, path.isEmpty { path.append(HydrationRoute.hydration) } }
        #endif
    }

    private func content(profile: UserProfile, now: Date) -> some View {
        #if DEBUG
        let span = SwipeTrace.begin("today.content")
        defer { SwipeTrace.end(span) }
        #endif
        let day: ShownDay.Figures
        if !path.isEmpty, let last = shown.figures {
            day = last
        } else {
            day = figures(profile: profile, now: now)
            shown.figures = day
        }
        let entries = day.entries, drinks = day.drinks, history = day.history
        let summary = day.summary, fuel = day.fuel, mainMealsLogged = day.mainMealsLogged
        let trends = day.trends, insight = day.insight

        return ScrollView {
            Group {
                if health.state == .syncing {
                    TodaySkeleton()
                } else {
                    VStack(alignment: .leading, spacing: 36) {
                        VStack(alignment: .leading, spacing: VESSSpacing.xl) {
                            TodayHeader(
                                date: now,
                                greeting: Greeting.text(for: now, name: profile.name, calendar: calendar),
                                onCoach: { path.append(TodayRoute.coach) }
                            )
                            if !entries.isEmpty {
                                let rings = ringReadings(profile: profile, summary: summary, fuel: fuel, drinks: drinks, now: now)
                                let showsStale = health.isStale && rings.contains { $0.ring.isHealth }
                                TodayMetricStrip(
                                    readings: rings,
                                    dimsHealth: showsStale,
                                    onOpen: { open($0, now: now) },
                                    onEdit: { showEditRings = true }
                                )
                                if showsStale {
                                    TodayHealthStaleLine(updatedAt: health.updatedAt) {
                                        Task { await health.refresh(stepsTarget: profile.dailyStepsTarget) }
                                    }
                                    .padding(.top, -VESSSpacing.md)
                                }
                            }
                        }
                        // The date, greeting and strip sit on the band's strong part.
                        .vessOnBand()

                        VStack(spacing: VESSSpacing.xl) {
                            // The big ring and the line under it open F01 Fuel;
                            // the ring itself doesn't change.
                            TodayFuelRing(fuel: fuel, mainMealsLogged: mainMealsLogged, onOpen: { path.append(FuelRoute.fuel) })
                            Button { path.append(FuelRoute.fuel) } label: {
                                Text(summary.editorialLine)
                                    .vessTextStyle(.editorialL)
                                    .foregroundStyle(VESSColor.text)
                                    .multilineTextAlignment(.center)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(maxWidth: .infinity)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint("Opens Fuel")
                            .accessibilityIdentifier("today.dayWord")
                        }

                        TodayBreakdown(summary: summary, hasLogged: !entries.isEmpty, trends: trends,
                                       onOpenHydration: { path.append(HydrationRoute.hydration) })

                        if let insight {
                            VESSInsightCard(
                                text: Text(insight.text),
                                linkTitle: insight.logMeal.map { "Log \(String(localized: $0.title).lowercased())" } ?? "Break down my day",
                                action: {
                                    if let meal = insight.logMeal {
                                        addFood = AddFoodRequest(meal: meal, day: now)
                                    } else {
                                        path.append(TodayRoute.energy)
                                    }
                                }
                            )
                        }

                        if entries.isEmpty {
                            Button {
                                addFood = AddFoodRequest(meal: .likely(at: now, calendar: calendar), day: now)
                            } label: {
                                Label("Log a meal", systemImage: "plus")
                            }
                            .buttonStyle(.vessPrimary)
                            .accessibilityIdentifier("today.addMeal")
                        } else {
                            TodayIntake(summary: summary, entries: entries, calendar: calendar)
                            TodayMeals(entries: entries, onOpenDiary: { openDiary() })
                        }

                        TodayHydration(
                            hydration: summary.hydration,
                            lastDrink: drinks.map(\.loggedAt).max(),
                            onAddWater: { addWater(250, profile: profile) },
                            onAddDrink: { openAdd(.drink) },
                            onOpen: { path.append(HydrationRoute.hydration) }
                        )

                        if !store.habits.isEmpty {
                            TodayHabitsRow(now: now) { path.append(TodayRoute.habits) }
                        }

                        // Opt-in: nothing about cycles shows while it's off.
                        if profile.isCycleTrackingOn {
                            TodayCycleRow(now: now, onLog: { openAdd(.cycle) }) { path.append(TodayRoute.cycle) }
                        }
                    }
                }
            }
            .padding(.horizontal, VESSSpacing.screenInset)
            .padding(.bottom, VESSSpacing.huge)
            // Today's card rows keep their outlined icons and radius (locked).
            .vessTodayRowCards()
        }
        #if DEBUG
        // `-captureTodayScrolled y`: Today scrolled to an anchor (0...1 down
        // the content), so Meals and Hydration are in frame. For captures.
        .defaultScrollAnchor(Self.captureScrollAnchor, for: .initialOffset)
        #endif
        .vessScreenBackground()
        // Pull down to read Apple Health again.
        .refreshable { await health.refresh(stepsTarget: profile.dailyStepsTarget) }
        .vessScrollsToTopOnReselect()
        .vessTabBarFade()
        .vessStatusBarBackdrop()
        .vessClearsWindowControls()
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: TodayRoute.self) { route in
            switch route {
            case .energy: EnergyDetailView()
            case .cycle: CycleView()
            case .habits: HabitsView()
            case .coach: CoachView()
            case .ring(let ring): ringDetail(ring, now: now)
            }
        }
        .sheet(isPresented: $showEditRings) {
            EditRingsSheet()
        }
        .sheet(isPresented: $showFuelInfo) {
            FuelInfoSheet(fuel: fuel)
        }
        .onChange(of: coachRequests) { path.append(TodayRoute.coach) }
        .safeAreaInset(edge: .bottom) {
            if health.state == .syncing {
                TodaySyncingLabel()
            } else if let undoLog {
                VESSUndoToast(message: Text("Added \(VESSFormat.milliliters(undoLog.volumeMilliliters))\u{00A0}ml of water")) {
                    undo(undoLog)
                }
                .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? VESSMotion.reducedCrossfade : VESSMotion.toast, value: undoLog?.id)
        .vessHaptic(.success, trigger: waterAddCount)
        .sheet(item: $addFood) { request in
            AddSheet(request: request)
        }
        .vessErrorAlert(isPresented: $showError)
    }

    /// Trends for the breakdown rows, from the last 30 days and today so far.
    // MARK: Rings

    private func ringReadings(profile: UserProfile, summary: DaySummary, fuel: FuelScore?, drinks: [HydrationLog], now: Date) -> [TodayRingReading] {
        TodayRingReading.current(profile.todayRingList(on: now, calendar: calendar), profile: profile, summary: summary, fuel: fuel,
                                 store: store, snapshot: health.state.snapshot, drinks: drinks, now: now, calendar: calendar)
    }

    /// Fuel explains itself in a sheet and Water opens W01 Hydration, as the
    /// Hydration section does; every other ring pushes its own screen.
    private func open(_ ring: TodayRing, now: Date) {
        switch ring {
        case .fuel: showFuelInfo = true
        case .water: path.append(HydrationRoute.hydration)
        default: path.append(TodayRoute.ring(ring))
        }
    }

    @ViewBuilder
    private func ringDetail(_ ring: TodayRing, now: Date) -> some View {
        switch ring {
        case .energy, .fuel: EnergyDetailView()
        case .protein, .carbs, .fat, .fiber: MacrosDetailView()
        case .water, .caffeine: CaffeineView(day: now)
        case .steps, .activeEnergy: ActivityView()
        case .sleep: SleepView()
        case .restingHeartRate, .hrv: HeartView()
        case .stress: StressView()
        case .habits: HabitsView()
        case .cycleDay: CycleView()
        case .bmi, .weight: BodyView()
        }
    }

    /// What `content` shows for the day, fetched and scored from the store.
    private func figures(profile: UserProfile, now: Date) -> ShownDay.Figures {
        #if DEBUG
        let span = SwipeTrace.begin("today.figures")
        defer { SwipeTrace.end(span) }
        #endif
        let entries = store.foodEntries(on: now, calendar: calendar)
        let drinks = store.hydrationLogs(on: now, calendar: calendar)
        let history = store.foodEntries(
            from: calendar.date(byAdding: .day, value: -MealRegularity.historyDays, to: calendar.startOfDay(for: now)) ?? now,
            to: calendar.startOfDay(for: now)
        )
        let summary = DaySummary(
            entries: entries,
            hydrationLogs: drinks,
            targets: profile.nutritionTargets,
            waterTargetMilliliters: profile.waterTargetMilliliters,
            day: now,
            now: now,
            calendar: calendar
        )
        let fuel = FuelScore(
            summary: summary,
            hasLoggedFood: !entries.isEmpty,
            regularity: MealRegularity.dayProgress(today: entries, history: history, calendar: calendar)
        )
        let mainMealsLogged = MealType.mainMeals.allSatisfy { !entries.entries(for: $0).isEmpty }
        let trends = trends(now: now)
        let insight = TodayInsight.content(summary: summary, entries: entries, history: history, now: now, calendar: calendar)
        return ShownDay.Figures(entries: entries, drinks: drinks, history: history, summary: summary, fuel: fuel,
                                mainMealsLogged: mainMealsLogged, trends: trends, insight: insight)
    }

    private func trends(now: Date) -> TodayBreakdown.Trends {
        let start = calendar.date(byAdding: .day, value: -TrendRule.windowDays, to: calendar.startOfDay(for: now)) ?? now
        let food = store.foodEntries(from: start, to: now)
        let drinks = store.hydrationLogs(from: start, to: now)
        func trend(_ samples: [TrendRule.Sample]) -> Trend? {
            TrendRule.trend(samples: samples, now: now, calendar: calendar)
        }
        return TodayBreakdown.Trends(
            energy: trend(food.map { .init(date: $0.loggedAt, value: $0.nutrition.calories) }),
            protein: trend(food.map { .init(date: $0.loggedAt, value: $0.nutrition.proteinGrams) }),
            fibre: trend(food.compactMap { entry in entry.nutrition.fiberGrams.map { .init(date: entry.loggedAt, value: $0) } }),
            hydration: trend(drinks.map { .init(date: $0.loggedAt, value: $0.hydrationMilliliters) })
        )
    }

    // MARK: Actions

    private func addWater(_ milliliters: Double, profile: UserProfile) {
        let preset = DrinkPreset.water
        let drink = preset.drink(
            name: String(localized: preset.title),
            hydrationContributionPercent: profile.hydrationContributionPercent(for: preset)
        )
        let log = drink.log(userID: profile.id, volumeMilliliters: milliliters, at: AppClock.now)
        do {
            try store.add(log)
            waterAddCount += 1
            showUndo(for: log)
        } catch {
            showError = true
        }
    }

    private func showUndo(for log: HydrationLog) {
        undoDismissal?.cancel()
        undoLog = log
        undoDismissal = Task {
            try? await Task.sleep(for: VESSMotion.undoDuration)
            guard !Task.isCancelled else { return }
            undoLog = nil
        }
    }

    private func undo(_ log: HydrationLog) {
        undoDismissal?.cancel()
        undoLog = nil
        do {
            try store.deleteHydrationLog(id: log.id)
        } catch {
            showError = true
        }
    }

    #if DEBUG
    private static var captureScrollAnchor: UnitPoint? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-captureTodayScrolled"), index + 1 < arguments.count,
              let y = Double(arguments[index + 1]) else { return nil }
        return UnitPoint(x: 0.5, y: y)
    }
    #endif
}

#if DEBUG
#Preview("Today · Dark") {
    TodayView()
        .previewEnvironment(LocalStore.preview())
        .preferredColorScheme(.dark)
}

#Preview("Today · Light") {
    TodayView()
        .previewEnvironment(LocalStore.preview())
        .preferredColorScheme(.light)
}

#Preview("First log (S1)") {
    TodayView()
        .previewEnvironment(LocalStore.preview(.profileOnly), health: .notConnected)
        .preferredColorScheme(.dark)
}

#Preview("Syncing (S2)") {
    TodayView()
        .previewEnvironment(LocalStore.preview(), health: .syncing)
        .preferredColorScheme(.dark)
}
#endif

/// The screens Today pushes.
enum TodayRoute: Hashable {
    case energy, cycle, habits, coach
    case ring(TodayRing)
}

/// Today's figures as last shown (see `TodayView.shown`).
private final class ShownDay {
    struct Figures {
        let entries: [FoodLogEntry]
        let drinks: [HydrationLog]
        let history: [FoodLogEntry]
        let summary: DaySummary
        let fuel: FuelScore?
        let mainMealsLogged: Bool
        let trends: TodayBreakdown.Trends
        let insight: TodayInsight.Content?
    }
    var figures: Figures?
}

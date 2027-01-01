import SwiftUI

/// Nutrition: the day diary. One day at a time, meal by meal, then drinks.
struct NutritionView: View {
    /// Bumped by Today › Diary (`VESSOpenDiaryAction`): shows today.
    var diaryRequests = 0

    @Environment(LocalStore.self) private var store
    @Environment(\.vessHaptics) private var haptics
    @Environment(FoodLogUndo.self) private var undo
    @State private var selectedDay = AppClock.now
    @State private var addFood: AddFoodRequest?
    @State private var editing: FoodLogEntry?
    @State private var showError = false
    /// Favourites and My foods push by value; the other screens by link.
    @State private var path = NavigationPath()

    private let calendar = Calendar.current

    var body: some View {
        NavigationStack(path: $path) {
            if let profile = store.profile {
                content(profile: profile, now: AppClock.now)
                    .hydrationDestinations()
                    .nutritionDestinations(day: selectedDay)
                    .vessDismissesUndoOnNavigation(path: path.count)
            }
        }
        // Today › Diary lands on the same day Today shows.
        .onChange(of: diaryRequests) { selectedDay = AppClock.now }
        #if DEBUG
        // `-captureNutritionRoute favourites|myFoods`, for captures; after
        // the seeded store has settled, as a tap on the chip would be.
        .task {
            guard let route = CaptureFlags.nutritionRoute, path.isEmpty else { return }
            try? await Task.sleep(for: .seconds(2))
            path.append(route)
        }
        // `-captureEditEntry` (with `-captureNutrition`): Edit entry on
        // today's first logged food. Nothing changes unless Save is tapped.
        .task {
            guard ProcessInfo.processInfo.arguments.contains("-captureEditEntry"), editing == nil else { return }
            try? await Task.sleep(for: .seconds(2))
            editing = store.foodEntries(on: AppClock.now, calendar: .current).first
        }
        #endif
    }

    #if DEBUG
    private static var captureScrollAnchor: UnitPoint? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-captureNutritionScrolled"), index + 1 < arguments.count,
              let y = Double(arguments[index + 1]) else { return nil }
        return UnitPoint(x: 0.5, y: y)
    }
    #endif

    private func content(profile: UserProfile, now: Date) -> some View {
        #if DEBUG
        let span = SwipeTrace.begin("nutrition.content")
        defer { SwipeTrace.end(span) }
        #endif
        let entries = store.foodEntries(on: selectedDay, calendar: calendar)
        let drinks = store.hydrationLogs(on: selectedDay, calendar: calendar)
        let summary = DaySummary(
            entries: entries,
            hydrationLogs: drinks,
            targets: profile.nutritionTargets,
            waterTargetMilliliters: profile.waterTargetMilliliters,
            day: selectedDay,
            now: now,
            calendar: calendar
        )
        let week = weekDays(containing: selectedDay)
        let loggedDays = daysWithLogs(in: week)
        // Read once for every empty meal, not per meal on each render.
        let history = emptyMealHistory(entries: entries, now: now)

        return ScrollView {
            VStack(alignment: .leading, spacing: VESSSpacing.section) {
                VStack(alignment: .leading, spacing: VESSSpacing.xl) {
                    VESSDayStrip(
                        days: week,
                        selection: $selectedDay,
                        today: now,
                        calendar: calendar,
                        hasEntries: { loggedDays.contains(calendar.startOfDay(for: $0)) }
                    )
                    // The strip and the totals sit on the band's strong part.
                    .vessOnBand()
                    Text(editorialLine(isEmpty: entries.isEmpty && drinks.isEmpty))
                        .vessTextStyle(.editorialL)
                        .foregroundStyle(VESSColor.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    DiaryTotals(summary: summary)
                        .vessOnBand()
                    // The full label for the day: vitamins, minerals and more.
                    VESSRowGroup {
                        NavigationLink {
                            NutrientsView(day: selectedDay)
                                .vessSentenceCaseHeaders(false)
                        } label: {
                            VESSListRow(systemImage: "list.bullet.clipboard", title: Text("Nutrients"), subtitle: Text("Vitamins, minerals and more"))
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("nutrition.nutrients")
                    }
                    .vessRowStyle(.cards)
                }

                ForEach(MealType.dayOrder) { meal in
                    MealDiarySection(
                        meal: meal,
                        entries: entries.entries(for: meal),
                        emptyNote: history.flatMap { emptyNote(for: meal, summary: summary, now: now, history: $0) },
                        onAdd: { addFood = AddFoodRequest(meal: meal, day: selectedDay) },
                        onEdit: { editing = $0 },
                        onDelete: { delete(entry: $0) }
                    )
                }

                DrinksDiarySection(
                    day: selectedDay,
                    logs: drinks,
                    caffeineLimit: CaffeineModel.dailyLimit(for: store.profile),
                    onAdd: { addFood = AddFoodRequest(meal: .likely(at: AppClock.now, calendar: calendar), day: selectedDay, type: .drink) },
                    onDelete: { delete(log: $0) }
                )

                // The saved foods, each on its own screen.
                VESSChipFlow {
                    VESSChip(title: "Favourites", isSelected: false) {
                        path.append(NutritionRoute.favourites)
                    }
                    .accessibilityIdentifier("nutrition.favorites")
                    VESSChip(title: "My foods", isSelected: false) {
                        path.append(NutritionRoute.myFoods)
                    }
                    .accessibilityIdentifier("nutrition.myFoods")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, VESSSpacing.screenInset)
            .padding(.top, VESSSpacing.xs)
            .padding(.bottom, VESSSpacing.huge)
            // Meal and drink headers in sentence case; the logged items are
            // card rows (MealDiarySection, DrinksDiarySection).
            .vessSentenceCaseHeaders()
        }
        #if DEBUG
        // The swipe clip on a food row (`-swipeDemo food`) starts with the meals in view.
        // `-captureNutritionScrolled y`: scrolled to an anchor (0...1 down the content), for captures.
        .defaultScrollAnchor(SwipeDemo.isFood ? UnitPoint(x: 0.5, y: 0.3) : Self.captureScrollAnchor, for: .initialOffset)
        #endif
        .vessSwipeActionsGroup()
        .vessScreenBackground()
        .vessScrollsToTopOnReselect()
        .vessTabBarFade()
        .vessStatusBarBackdrop()
        .vessDetailTitle("Nutrition")
        .sheet(item: $addFood) { request in
            AddSheet(request: request)
        }
        .sheet(item: $editing) { entry in
            EditEntrySheet(entry: entry)
        }
        .vessErrorAlert(isPresented: $showError)
    }

    // MARK: Helpers

    private func editorialLine(isEmpty: Bool) -> LocalizedStringResource {
        guard isEmpty else { return "Your day, item by item." }
        return calendar.isDate(selectedDay, inSameDayAs: AppClock.now) ? "Nothing logged yet today." : "Nothing was logged on this day."
    }

    /// The last 14 days' entries, for the empty meals' notes: only when the
    /// diary shows today and a meal is still empty.
    private func emptyMealHistory(entries: [FoodLogEntry], now: Date) -> [FoodLogEntry]? {
        let end = calendar.startOfDay(for: now)
        guard calendar.isDate(selectedDay, inSameDayAs: now),
              MealType.dayOrder.contains(where: { entries.entries(for: $0).isEmpty }),
              let start = calendar.date(byAdding: .day, value: -MealRegularity.historyDays, to: end)
        else { return nil }
        return store.foodEntries(from: start, to: end)
    }

    /// "Usually around 19:30 · 560 kcal left", for a meal not yet logged
    /// today. The usual time is the median of the last 14 days (at least 3).
    private func emptyNote(for meal: MealType, summary: DaySummary, now: Date, history: [FoodLogEntry]) -> Text? {
        #if DEBUG
        let span = SwipeTrace.begin("nutrition.emptyNote")
        defer { SwipeTrace.end(span) }
        #endif
        guard let usual = history.usualTime(for: meal, calendar: calendar),
              let time = calendar.date(bySettingHour: usual.hour ?? 0, minute: usual.minute ?? 0, second: 0, of: now)
        else { return nil }
        let usually = Text("Usually around \(VESSFormat.time(time))")
        let remaining = summary.caloriesRemaining
        guard summary.targets.calories > 0, remaining > 0 else { return usually }
        return Text("\(usually) · \(VESSFormat.calories(remaining))\u{00A0}kcal left")
    }

    private func weekDays(containing day: Date) -> [Date] {
        let start = calendar.dateInterval(of: .weekOfYear, for: day)?.start ?? calendar.startOfDay(for: day)
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    private func daysWithLogs(in week: [Date]) -> Set<Date> {
        guard let first = week.first, let last = week.last,
              let end = calendar.date(byAdding: .day, value: 1, to: last) else { return [] }
        let start = calendar.startOfDay(for: first)
        let foodDays = store.foodEntries(from: start, to: end).map { calendar.startOfDay(for: $0.loggedAt) }
        let drinkDays = store.hydrationLogs(from: start, to: end).map { calendar.startOfDay(for: $0.loggedAt) }
        return Set(foodDays + drinkDays)
    }

    /// Swipe or context menu: deleted at once, with Undo (4 s) putting the
    /// entry back in the same meal, at the same time, with the same data.
    private func delete(entry: FoodLogEntry) {
        do {
            #if DEBUG
            let deleteSpan = SwipeTrace.begin("nutrition.storeDelete")
            try store.deleteFoodEntry(id: entry.id)
            SwipeTrace.end(deleteSpan)
            let hapticSpan = SwipeTrace.begin("nutrition.haptic")
            haptics.play(.warning)
            SwipeTrace.end(hapticSpan)
            let toastSpan = SwipeTrace.begin("nutrition.undoShow")
            undo.showDeleted(entry)
            SwipeTrace.end(toastSpan)
            #else
            try store.deleteFoodEntry(id: entry.id)
            haptics.play(.warning)
            undo.showDeleted(entry)
            #endif
        } catch {
            showError = true
        }
    }

    private func delete(log: HydrationLog) {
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

#if DEBUG
#Preview("Sample day") {
    NutritionView()
        .previewEnvironment(LocalStore.preview())
}

#Preview("Empty day") {
    NutritionView()
        .previewEnvironment(LocalStore.preview(.profileOnly))
}

#Preview("Sample day, dark") {
    NutritionView()
        .previewEnvironment(LocalStore.preview())
        .preferredColorScheme(.dark)
}
#endif

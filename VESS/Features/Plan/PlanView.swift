import SwiftUI

/// Plan: a week of meals (A01). Past days show what was logged (A10); today
/// and later show each main meal as eaten, planned or open. An empty future
/// week offers suggestions or a copy of this week (A09). Recipes: My
/// recipes, Discover and AI Chef (R01–R05).
struct PlanView: View {
    @Environment(LocalStore.self) private var store
    @Environment(RecipeCatalog.self) private var catalog
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion


    /// The shown segment, read only by the control and `PlanPages`: a
    /// switch re-renders them, not this body and every page in it.
    @State private var pages = PlanSegmentState()
    @State private var scroll = ScrollPosition(edge: .top)
    /// Where each segment was scrolled to; not observed (written per scroll frame).
    @State private var offsets = SegmentOffsets()
    @Environment(\.vessTabReselect) private var reselect
    @State private var weekOffset = 0
    /// The day picked in the strip or the month grid (17, 18).
    @State private var selectedDay = Calendar.current.startOfDay(for: AppClock.now)
    @State private var showMonth = false
    @State private var monthOffset = 0
    /// Bumped on every week or month page, so the calendar slides it in.
    @State private var calendarPage = 0
    /// +1 paging forward, -1 back, 0 opening or closing the month (a crossfade).
    @State private var pageDirection: CGFloat = 0
    /// Days whose empty "Nothing planned yet" row was opened to add a meal.
    @State private var expandedDays: Set<Date> = []
    @State private var scrollTarget: Date?
    @State private var showError = false

    private let calendar = Calendar.current

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: VESSSpacing.section) {
                        PlanSegmentControl(state: pages, options: segments, select: select)
                        // Every opened segment stays built, one shown at a
                        // time; the scroll view is as tall as the shown one.
                        PlanPages(state: pages) {
                            // Stacked as before: a segment's sections are siblings.
                            VStack(alignment: .leading, spacing: VESSSpacing.section) { week }
                                .frame(maxWidth: .infinity, alignment: .leading)
                        } recipes: {
                            VStack(alignment: .leading, spacing: VESSSpacing.section) { RecipesContent() }
                                .frame(maxWidth: .infinity, alignment: .leading)
                        } grocery: {
                            VStack(alignment: .leading, spacing: VESSSpacing.section) { GroceryContent(onPlanMeals: { select(.week) }) }
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, VESSSpacing.screenInset)
                    .padding(.top, VESSSpacing.xs)
                    .padding(.bottom, VESSSpacing.huge)
                }
                .scrollPosition($scroll)
                .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, y in
                    offsets.values[pages.segment.rawValue] = y
                }
                // The tab selected again: back to the top (at once with Reduce Motion).
                .onChange(of: reselect) {
                    withAnimation(reduceMotion ? nil : .smooth(duration: 0.35)) { scroll.scrollTo(edge: .top) }
                }
                #if DEBUG
                // `-planTraining`: Week scrolled to Training this week (captures).
                .task {
                    guard PlanDemo.scrollsToTraining else { return }
                    try? await Task.sleep(for: .seconds(1))
                    proxy.scrollTo(PlanTrainingSection.anchor, anchor: .top)
                }
                #endif
                // A day picked in the strip or grid brings its section up.
                .onChange(of: scrollTarget) { _, target in
                    guard let target else { return }
                    withAnimation(reduceMotion ? nil : VESSMotion.selection) { proxy.scrollTo(target, anchor: .top) }
                    scrollTarget = nil
                }
            }
            // Strip and grid days, arrows and swipes all move the selection.
            .vessHaptic(.selection, trigger: selectedDay)
            // Content fades under the title and segments instead of a hard cut.
            .vessScreenBackground(clipsUnderBar: false)
            .vessScrollEdgeEffect(.soft, for: .top)
            .vessTabBarFade()
            .vessStatusBarBackdrop()
            .vessDetailTitle("Plan")
            .vessErrorAlert(isPresented: $showError)
            .vessDismissesUndoOnNavigation()
            // Recipes and Grocery are built a moment after Plan first
            // shows, hidden, so the first switch to them doesn't build a
            // whole page in its first frame.
            .task {
                try? await Task.sleep(for: VESSMotion.planPrebuildDelay)
                pages.opened.formUnion(PlanSegment.allCases)
            }
            #if DEBUG
            .task { await playDemo() }
            #endif
        }
    }

    #if DEBUG
    /// `-planWeekOffset N` opens N weeks from this one (captures of the
    /// title); `-planSegmentDemo` switches Week, Recipes and Grocery back and
    /// forth with the frame log on (`SwipeDemo.startFrameLog`, marks
    /// "segment.<n>"), through the same path as a tap.
    private func playDemo() async {
        if let offset = PlanDemo.weekOffset, weekOffset == 0 {
            changeWeek(by: offset)
        }
        // `-planMonth`: the month grid open on the selected day's month.
        if PlanDemo.opensMonth, !PlanDemo.openedMonth {
            PlanDemo.openedMonth = true
            monthOffset = calendar.dateComponents([.month], from: monthStart(AppClock.now), to: monthStart(selectedDay)).month ?? 0
            showMonth = true
        }
        // `-planGrocery`, `-planRecipes`: Plan › Grocery or Recipes, for captures.
        if PlanDemo.opensGrocery || PlanDemo.opensRecipes, !PlanDemo.openedGrocery {
            PlanDemo.openedGrocery = true
            select(PlanDemo.opensGrocery ? .grocery : .recipes)
        }
        guard PlanDemo.isSegmentDemo, !PlanDemo.played else { return }
        PlanDemo.played = true
        // `-planGrocery40`: a long list, 40 items added by hand, to measure.
        if ProcessInfo.processInfo.arguments.contains("-planGrocery40"), store.groceryItems.filter(\.isManual).count < 40 {
            let names = ["Salmon", "Cod", "Prawns", "Mussels", "Tuna", "Eggs", "Milk", "Yoghurt", "Feta", "Butter",
                         "Bread", "Oats", "Rice", "Pasta", "Lentils", "Chickpeas", "Olive oil", "Tomatoes", "Cucumber", "Spinach",
                         "Broccoli", "Carrots", "Onions", "Garlic", "Lemons", "Apples", "Bananas", "Pears", "Berries", "Avocado",
                         "Peppers", "Courgette", "Mushrooms", "Potatoes", "Sweet potatoes", "Dill", "Parsley", "Ginger", "Honey", "Tofu"]
            for (index, name) in names.enumerated() {
                try? store.save(GroceryItem(id: UUID(), key: GroceryList.key(for: name), name: name, quantity: Double(index % 3 + 1),
                                            unit: nil, aisle: nil, isChecked: index % 7 == 0, isManual: true, isDismissed: false,
                                            createdAt: AppClock.now))
            }
        }
        await SwipeDemo.wait(5)
        SwipeDemo.startFrameLog()
        let order: [PlanSegment] = [.recipes, .grocery, .week, .grocery, .recipes, .week, .recipes, .grocery, .week]
        for next in order {
            await SwipeDemo.wait(1)
            SwipeDemo.mark("segment.\(next.rawValue)")
            withAnimation(reduceMotion ? nil : VESSMotion.selection) { select(next) }
        }
    }
    #endif

    /// Every segment change, from the control, Plan meals or the Grocery list
    /// row: the pill slides as on a tap; the old segment goes and the new
    /// one shows at once, where it was last scrolled to.
    private func select(_ new: PlanSegment) {
        guard new != pages.segment else { return }
        let y = offsets.values[new.rawValue] ?? 0
        // Only the pill animates; the page and the scroll offset change at once.
        withAnimation(reduceMotion ? nil : VESSMotion.selection) {
            pages.opened.insert(new)
            pages.segment = new
        }
        var instant = Transaction()
        instant.disablesAnimations = true
        withTransaction(instant) { scroll.scrollTo(y: y) }
    }

    private var segments: [(value: PlanSegment, title: LocalizedStringResource)] {
        [(.week, "Week"), (.recipes, "Recipes"), (.grocery, "Grocery")]
    }

    // MARK: Week

    @ViewBuilder
    private var week: some View {
        let now = AppClock.now
        let today = calendar.startOfDay(for: now)
        let start = calendar.date(byAdding: .weekOfYear, value: weekOffset, to: calendar.startOfWeek(for: now)) ?? today
        let end = calendar.date(byAdding: .day, value: 7, to: start) ?? start
        let planned = store.plannedMeals(from: start, to: end)
        let plan = WeekPlan(weekStart: start, entries: store.foodEntries(from: start, to: end), planned: planned, now: now, calendar: calendar)
        let isPastWeek = end <= today
        let isEmptyFuture = start > today && plan.filledCount == 0

        VStack(alignment: .leading, spacing: VESSSpacing.lg) {
            // The strip and grid sit right under their title, as in 17 and 18.
            VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                header(start: start, end: end, today: today)
                PlanCalendarGrid(
                    week: plan.days,
                    month: showMonth ? monthDate(today: today) : nil,
                    selection: selectedDay,
                    calendar: calendar,
                    store: store,
                    page: calendarPage,
                    direction: pageDirection
                ) { day in
                    if showMonth {
                        select(fromMonth: day)
                    } else {
                        // The marker slides to the day (fades with Reduce Motion).
                        withAnimation(reduceMotion ? VESSMotion.reducedCrossfade : VESSMotion.planDaySlide) {
                            selectedDay = day
                        }
                        scrollTarget = day
                    }
                } onSwipe: { change in
                    page(by: change)
                }
            }
            // The title and the week strip sit on the band's strong part.
            .vessOnBand()
            Group {
                if showMonth {
                    // The selected day's line replaces the week summary.
                    if let day = selectedPlanDay {
                        Text("\(Text(day.date, format: .dateTime.weekday(.wide).day().month(.wide))) · \(day.spokenStatus)")
                            .vessTextStyle(.bodyM)
                            .foregroundStyle(VESSColor.secondaryText)
                        let open = selectedWeek.openSlots.filter { calendar.isDate($0.day, inSameDayAs: day.date) }
                        if !open.isEmpty {
                            NavigationLink {
                                SuggestionsView(openSlots: open, plannedNames: Set(selectedWeek.days.flatMap { $0.slots.compactMap { if case .planned(let meal) = $0.slot { meal.name } else { nil } } }))
                            } label: {
                                Text("Suggest meals for ^[\(open.count) open slot](inflect: true)")
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .buttonStyle(.vessPrimary)
                            .accessibilityIdentifier("plan.suggest")
                        }
                    }
                } else if isPastWeek {
                    pastSummary(plan)
                } else if isEmptyFuture {
                    // Nothing under a "Later" header: the week's empty
                    // state (`emptyWeek`) says it instead.
                } else {
                    Text("\(plan.filledCount) of \(plan.slotCount) meals planned · ^[\(plan.openSlots.count) open slot](inflect: true)")
                        .vessTextStyle(.bodyM)
                        .foregroundStyle(VESSColor.secondaryText)
                    if !plan.openSlots.isEmpty {
                        suggestLink(plan, planned: planned, title: "Suggest meals for ^[\(plan.openSlots.count) open slot](inflect: true)")
                    }
                }
            }
            .transition(swapTransition)
        }

        if isEmptyFuture && !showMonth {
            emptyWeek(plan, planned: planned, start: start)
            PlanTrainingSection(weekStart: start)
        } else {
            VESSRowGroup {
                if !isPastWeek {
                    let toBuy = GroceryModel(store: store, calendar: calendar).list(now: now).toBuy.count
                    Button { select(.grocery) } label: {
                        VESSListRow(
                            systemImage: "cart",
                            title: Text("Grocery list"),
                            subtitle: toBuy == 0 ? Text("Nothing to buy") : Text("\(toBuy) to buy · kept in step with this plan")
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("plan.grocery")
                }
                NavigationLink {
                    PantryView()
                } label: {
                    let overview = PantryOverview(items: store.inventory, now: now, calendar: calendar)
                    VESSListRow(
                        systemImage: "refrigerator",
                        title: Text("Pantry"),
                        subtitle: overview.useSoon.isEmpty
                            ? Text("^[\(overview.totalCount) item](inflect: true) at home")
                            : Text("^[\(overview.totalCount) item](inflect: true) at home · \(overview.useSoon.count) to use soon")
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("plan.pantry")
            }
            .vessRowStyle(.cards)

            Group {
                if showMonth {
                    // 18: only the selected day under the grid.
                    if let day = selectedPlanDay {
                        daySection(day)
                    }
                } else {
                    PlanTrainingSection(weekStart: start)

                    featuredRecipe(plan)

                    ForEach(plan.days, id: \.date) { day in
                        daySection(day)
                    }
                }

                if !isPastWeek, !showMonth, let insight = insight(plan) {
                    VESSInsightCard(text: insight, linkTitle: nil)
                }
            }
            .transition(swapTransition)
        }
    }

    /// What the week and the month show differently under the calendar: the
    /// old goes at once (it would sit under the growing grid while fading),
    /// the new fades in; the rows both share move with the calendar.
    private var swapTransition: AnyTransition {
        .asymmetric(insertion: .opacity, removal: .identity)
    }

    /// "19–25 October ˅" (tap for the month) or "October ˄", the Today
    /// chip when away from this week, and the arrows (week or month).
    @ViewBuilder
    private func header(start: Date, end: Date, today: Date) -> some View {
        let isAway = showMonth ? (monthOffset != 0 || !isInThisWeek(selectedDay, today: today)) : (weekOffset != 0 || !isInThisWeek(selectedDay, today: today))
        // At accessibility sizes the controls go under the title, so the
        // range never breaks mid-word. Otherwise the title is never cut: the
        // full month beside the controls, else the short month, else a
        // smaller size, else (a narrow screen with the Today chip) the
        // controls go under it.
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: VESSSpacing.sm) {
                titleButton(title(start: start, end: end, today: today, short: false), style: .editorialL, wraps: true)
                headerControls(isAway: isAway, today: today)
            }
        } else {
            let full = title(start: start, end: end, today: today, short: false)
            let short = title(start: start, end: end, today: today, short: true)
            ViewThatFits(in: .horizontal) {
                headerRow(full, style: .editorialL, isAway: isAway, today: today)
                headerRow(short, style: .editorialL, isAway: isAway, today: today)
                headerRow(short, style: .editorialM, isAway: isAway, today: today)
                VStack(alignment: .leading, spacing: VESSSpacing.sm) {
                    titleButton(full, style: .editorialL, wraps: true)
                    headerControls(isAway: isAway, today: today)
                }
            }
        }
    }

    private func headerRow(_ title: String, style: VESSTextStyle, isAway: Bool, today: Date) -> some View {
        HStack(spacing: VESSSpacing.sm) {
            titleButton(title, style: style, wraps: false)
                .fixedSize()
            Spacer(minLength: 0)
            headerControls(isAway: isAway, today: today)
        }
    }

    /// "16–22 November" (short: "16–22 Nov"), "29 Sep–5 Oct", or the month.
    private func title(start: Date, end: Date, today: Date, short: Bool) -> String {
        showMonth ? monthDate(today: today).formatted(.dateTime.month(.wide)) : rangeText(start: start, end: end, short: short)
    }

    private func titleButton(_ title: String, style: VESSTextStyle, wraps: Bool) -> some View {
        Button {
            pageDirection = 0
            // The month folds into its week, or unfolds from it.
            withAnimation(reduceMotion ? VESSMotion.reducedCrossfade : VESSMotion.planFold) {
                if !showMonth {
                    monthOffset = calendar.dateComponents([.month], from: monthStart(AppClock.now), to: monthStart(selectedDay)).month ?? 0
                }
                showMonth.toggle()
            }
        } label: {
            // Wrapped (AX sizes), the chevron follows the last line.
            HStack(alignment: wraps ? .lastTextBaseline : .firstTextBaseline, spacing: VESSSpacing.xs) {
                // Opening or closing the month crossfades the title; paging
                // slides the new one in with the calendar.
                ZStack(alignment: .leading) {
                    Text(title)
                        .vessTextStyle(style)
                        .foregroundStyle(VESSColor.text)
                        .lineLimit(wraps ? nil : 1)
                        .fixedSize(horizontal: false, vertical: wraps)
                        .id(title)
                        .transition(titleTransition)
                }
                Image(systemName: "chevron.down")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(VESSColor.secondaryText)
                    .rotationEffect(.degrees(showMonth ? 180 : 0))
                    .accessibilityHidden(true)
            }
            .frame(minHeight: VESSHitTarget.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isHeader)
        .accessibilityHint(showMonth ? "Closes the month" : "Opens the month")
        .accessibilityIdentifier("plan.title")
    }

    private func headerControls(isAway: Bool, today: Date) -> some View {
        HStack(spacing: VESSSpacing.xxs) {
            // Glass buttons of one height on iOS 26; solid ones on iOS 18
            // and with Reduce Transparency.
            if isAway {
                VESSCapsuleButton(title: "Today", variant: .systemGlass) { goToToday(today) }
                    .fixedSize()
                    .accessibilityIdentifier("plan.today")
            }
            VESSIconButton(systemImage: "chevron.left", label: showMonth ? "Previous month" : "Previous week", variant: .systemGlass) {
                page(by: -1)
            }
            .accessibilityIdentifier("plan.previousWeek")
            VESSIconButton(systemImage: "chevron.right", label: showMonth ? "Next month" : "Next week", variant: .systemGlass) {
                page(by: 1)
            }
            .accessibilityIdentifier("plan.nextWeek")
        }
    }

    // MARK: Calendar

    private var selectedWeek: WeekPlan {
        PlanCalendarData(store: store, calendar: calendar).week(containing: selectedDay, now: AppClock.now)
    }

    private var selectedPlanDay: WeekPlan.Day? {
        selectedWeek.days.first { calendar.isDate($0.date, inSameDayAs: selectedDay) }
    }

    private func monthStart(_ date: Date) -> Date {
        calendar.dateInterval(of: .month, for: date)?.start ?? calendar.startOfDay(for: date)
    }

    private func monthDate(today: Date) -> Date {
        calendar.date(byAdding: .month, value: monthOffset, to: monthStart(today)) ?? today
    }

    private func isInThisWeek(_ day: Date, today: Date) -> Bool {
        calendar.isDate(day, equalTo: today, toGranularity: .weekOfYear)
    }

    /// Arrows and swipes: the week moves, and the selected day with it.
    private func changeWeek(by change: Int) {
        weekOffset += change
        selectedDay = calendar.date(byAdding: .day, value: 7 * change, to: selectedDay) ?? selectedDay
    }

    /// Arrows and swipes: the next or previous week, or month when it's open,
    /// sliding in from that side (a crossfade with Reduce Motion).
    private func page(by change: Int) {
        pageDirection = CGFloat(change)
        withAnimation(pageAnimation) {
            calendarPage += change
            if showMonth { monthOffset += change } else { changeWeek(by: change) }
        }
    }

    /// Today: back to this week, or this month when it's open, sliding in
    /// from the side it's on; within this week only the selection moves.
    private func goToToday(_ today: Date) {
        let away = showMonth ? monthOffset : weekOffset
        pageDirection = away > 0 ? -1 : 1
        withAnimation(pageAnimation) {
            if away != 0 { calendarPage += 1 }
            weekOffset = 0
            monthOffset = 0
            selectedDay = today
        }
    }

    private var pageAnimation: Animation {
        reduceMotion ? VESSMotion.reducedCrossfade : VESSMotion.planPage
    }

    /// The title follows its page; opening or closing the month crossfades it.
    private var titleTransition: AnyTransition {
        guard !reduceMotion, pageDirection != 0 else { return .opacity }
        let shift = PlanCalendarGrid.pageShift * pageDirection
        return .asymmetric(
            insertion: .offset(x: shift).combined(with: .opacity),
            removal: .offset(x: -shift).combined(with: .opacity)
        )
    }

    /// A day in the month grid: its week opens with it selected.
    private func select(fromMonth day: Date) {
        let thisWeek = calendar.startOfWeek(for: AppClock.now)
        // Both are week starts, so the day count is a whole number of weeks.
        let weeks = (calendar.dateComponents([.day], from: thisWeek, to: calendar.startOfWeek(for: day)).day ?? 0) / 7
        pageDirection = 0
        withAnimation(reduceMotion ? VESSMotion.reducedCrossfade : VESSMotion.planFold) {
            selectedDay = calendar.startOfDay(for: day)
            weekOffset = weeks
            showMonth = false
        }
        Task { @MainActor in scrollTarget = calendar.startOfDay(for: day) }
    }

    /// "5–11 October" ("5–11 Oct" when `short`), or "28 Sep–4 Oct" across months.
    private func rangeText(start: Date, end: Date, short: Bool) -> String {
        let last = calendar.date(byAdding: .day, value: -1, to: end) ?? end
        if calendar.isDate(start, equalTo: last, toGranularity: .month) {
            return "\(start.formatted(.dateTime.day()))–\(last.formatted(.dateTime.day().month(short ? .abbreviated : .wide)))"
        }
        return "\(start.formatted(.dateTime.day().month(.abbreviated)))–\(last.formatted(.dateTime.day().month(.abbreviated)))"
    }

    /// A10: "21 meals logged, about 1,771 kcal a day."
    private func pastSummary(_ plan: WeekPlan) -> some View {
        let loggedDays = plan.days.filter { !$0.logged.isEmpty }
        let meals = plan.days.reduce(0) { $0 + $1.slots.filter { if case .eaten = $0.slot { true } else { false } }.count }
        let average = loggedDays.isEmpty ? 0 : loggedDays.reduce(0) { $0 + $1.logged.totalNutrition.calories } / Double(loggedDays.count)
        return Text(meals == 0
                    ? "Nothing was logged this week."
                    : "^[\(meals) meal](inflect: true) logged, about \(VESSFormat.calories(average))\u{00A0}kcal a day.")
            .vessTextStyle(.bodyM)
            .foregroundStyle(VESSColor.secondaryText)
    }

    private func suggestLink(_ plan: WeekPlan, planned: [PlannedMeal], title: LocalizedStringResource) -> some View {
        NavigationLink {
            SuggestionsView(openSlots: plan.openSlots, plannedNames: Set(planned.map(\.name)))
        } label: {
            // Wraps to a second line, centred, at large sizes: never cut off.
            Text(title)
                .fixedSize(horizontal: false, vertical: true)
        }
        .buttonStyle(.vessPrimary)
        .accessibilityIdentifier("plan.suggest")
    }

    /// A09.
    private func emptyWeek(_ plan: WeekPlan, planned: [PlannedMeal], start: Date) -> some View {
        VStack(alignment: .leading, spacing: VESSSpacing.lg) {
            Text("Nothing planned yet")
                .vessTextStyle(.titleL)
                .foregroundStyle(VESSColor.text)
            Text("Plan a few dinners and UMEVA builds the grocery list from them.")
                .vessTextStyle(.bodyM)
                .foregroundStyle(VESSColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: VESSSpacing.sm) {
                suggestLink(plan, planned: planned, title: "Suggest meals for the week")
                Button("Copy this week's plan") { copyPreviousWeek(into: start) }
                    .buttonStyle(.vessSecondary)
                    .accessibilityIdentifier("plan.copyWeek")
            }
            .padding(.top, VESSSpacing.xs)
        }
        .padding(.top, VESSSpacing.huge)
    }

    // MARK: Days

    private func daySection(_ day: WeekPlan.Day) -> some View {
        let isSelected = calendar.isDate(day.date, inSameDayAs: selectedDay)
        return VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
            Group {
                if day.isToday {
                    Text("Today · \(Text(day.date, format: .dateTime.weekday(.wide).day().month(.abbreviated)))")
                } else {
                    Text(day.date, format: .dateTime.weekday(.wide).day().month(.abbreviated))
                }
            }
            // Over card rows: the card header (sentence case, inset past
            // the cards' edge), as on the other card-row pages.
            .vessTextStyle(.sectionHeader)
            // The day picked in the strip stands out.
            .foregroundStyle(isSelected ? VESSColor.text : VESSColor.secondaryText)
            .padding(.horizontal, VESSRowCard.headerInset)
            .accessibilityAddTraits(.isHeader)

            VESSRowGroup {
                if day.isPast {
                    let eaten = day.slots.filter { if case .eaten = $0.slot { true } else { false } }
                    if eaten.isEmpty {
                        emptyRow(Text("Nothing logged"))
                    } else {
                        ForEach(eaten, id: \.meal) { slot in
                            slotRow(slot.meal, slot.slot, day: day)
                        }
                    }
                } else if day.filledCount == 0 && !expandedDays.contains(day.date) {
                    Button {
                        withAnimation(reduceMotion ? nil : VESSMotion.selection) { _ = expandedDays.insert(day.date) }
                    } label: {
                        emptyRow(Text("Nothing planned yet"))
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Shows the meals to plan")
                } else {
                    ForEach(day.slots, id: \.meal) { slot in
                        slotRow(slot.meal, slot.slot, day: day)
                    }
                }
            }
            // Meal slots are card rows, like Grocery list and Pantry above.
            .vessRowStyle(.cards)
        }
        .id(day.date)
    }

    /// "Nothing logged", "Nothing planned yet": one card row, text only.
    private func emptyRow(_ text: Text) -> some View {
        text
            .vessTextStyle(.bodyM)
            .foregroundStyle(VESSColor.secondaryText)
            .frame(maxWidth: .infinity, minHeight: VESSSize.rowHeight, alignment: .leading)
            .vessRowCardInsets(hasSubtitle: false)
            .contentShape(Rectangle())
    }

    /// Eaten (check), planned (clock) and open (+) rows, as in 17.
    @ViewBuilder
    private func slotRow(_ meal: MealType, _ slot: WeekPlan.Slot, day: WeekPlan.Day) -> some View {
        switch slot {
        case .eaten(let entries):
            VESSListRow(
                systemImage: "checkmark",
                title: Text(MealSuggestions.Candidate.mealName(entries.map(\.foodName))),
                subtitle: Text("\(Text(meal.title)) · eaten"),
                value: Text("\(VESSFormat.calories(entries.totalNutrition.calories))\u{00A0}kcal"),
                showsChevron: false
            )
        case .planned(let plannedMeal):
            NavigationLink {
                PlannedMealView(mealID: plannedMeal.id)
            } label: {
                VESSListRow(
                    systemImage: "clock",
                    title: Text(plannedMeal.name),
                    subtitle: Text("\(Text(meal.title)) · planned"),
                    value: Text("\(VESSFormat.calories(plannedMeal.nutrition.calories))\u{00A0}kcal")
                )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("plan.planned.\(plannedMeal.name)")
        case .open:
            NavigationLink {
                AddToSlotView(day: day.date, meal: meal)
            } label: {
                VESSListRow(systemImage: "plus", title: Text(meal.addTitle), subtitle: Text("\(Text(meal.title)) · open slot"))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("plan.open.\(day.date.formatted(.dateTime.weekday(.abbreviated))).\(meal.rawValue)")
        }
    }

    // MARK: Insight

    /// Facts only: the week's average, and a day that's light on protein.
    private func insight(_ plan: WeekPlan) -> Text? {
        guard let profile = store.profile else { return nil }
        let totals = plan.days.map { day -> (date: Date, nutrition: NutritionFacts, filled: Int, upcoming: Bool) in
            var facts: [NutritionFacts] = []
            var filled = 0
            for slot in day.slots {
                switch slot.slot {
                case .eaten(let entries): facts.append(entries.totalNutrition); filled += 1
                case .planned(let meal): facts.append(meal.nutrition); filled += 1
                case .open: break
                }
            }
            return (day.date, facts.total, filled, !day.isPast)
        }
        let counted = totals.filter { $0.filled > 0 }
        guard !counted.isEmpty, counted.contains(where: { $0.upcoming }) else { return nil }
        let kcal = counted.reduce(0) { $0 + $1.nutrition.calories } / Double(counted.count)
        let protein = counted.reduce(0) { $0 + $1.nutrition.proteinGrams } / Double(counted.count)
        // Non-breaking spaces keep each number with its unit.
        let average = Text("This week averages \(VESSFormat.calories(kcal))\u{00A0}kcal and \(VESSFormat.grams(protein))\u{00A0}g protein.")
        let light = counted
            .filter { $0.upcoming && $0.filled >= 2 && $0.nutrition.proteinGrams < profile.nutritionTargets.proteinGrams * 0.75 }
            .min { $0.nutrition.proteinGrams < $1.nutrition.proteinGrams }
        guard let light else { return average }
        return Text("\(average) \(Text(light.date, format: .dateTime.weekday(.wide))) is light on protein.")
    }

    /// 07's "Cook tonight" card, when tonight's dinner is a recipe.
    @ViewBuilder
    private func featuredRecipe(_ plan: WeekPlan) -> some View {
        if let today = plan.days.first(where: \.isToday),
           let dinner = today.slots.first(where: { $0.meal == .dinner }),
           case .planned(let meal) = dinner.slot,
           case .recipe(let id) = meal.source,
           let recipe = catalog.recipe(id: id) {
            let expiring = MealSuggestions.expiringUsed(
                by: .init(recipe: recipe), day: today.date, pantry: store.inventory, now: AppClock.now, calendar: calendar
            )
            NavigationLink {
                RecipeView(recipe: recipe)
            } label: {
                VStack(alignment: .leading, spacing: VESSSpacing.sm) {
                    Text(expiring.isEmpty ? "Cook tonight" : "Cook tonight · uses what expires soon")
                        .vessTextStyle(.labelCapsS)
                        .foregroundStyle(VESSColor.warningText)
                    Text(recipe.name)
                        .vessTextStyle(.bodyMStrong)
                        .foregroundStyle(VESSColor.text)
                    if !expiring.isEmpty {
                        Text("Uses the \(expiring.map { $0.name.lowercased() }.formatted(.list(type: .and))) before \(expiring.count == 1 ? "it expires" : "they expire").")
                            .vessTextStyle(.bodyS)
                            .foregroundStyle(VESSColor.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text("\(Image(systemName: "clock")) \(recipe.minutes)\u{00A0}min   \(Image(systemName: "flame")) \(VESSFormat.calories(recipe.nutrition.calories))\u{00A0}kcal")
                        .vessTextStyle(.caption)
                        .foregroundStyle(VESSColor.secondaryText)
                        // Without the inline symbols' names ("clock", "flame").
                        .accessibilityLabel(Text("\(recipe.minutes)\u{00A0}min, \(VESSFormat.calories(recipe.nutrition.calories))\u{00A0}kcal"))
                }
                .padding(VESSSpacing.lg)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(VESSColor.card, in: RoundedRectangle(cornerRadius: VESSRadius.large, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("plan.featuredRecipe")
        }
    }

    // MARK: Actions

    /// A09: copies last week's planned meals into this week's open slots.
    private func copyPreviousWeek(into start: Date) {
        guard let previous = calendar.date(byAdding: .day, value: -7, to: start) else { return }
        do {
            for meal in store.plannedMeals(from: previous, to: start) {
                guard let day = calendar.date(byAdding: .day, value: 7, to: meal.day) else { continue }
                let copy = PlannedMeal(
                    id: UUID(), day: day, mealType: meal.mealType, name: meal.name, nutrition: meal.nutrition,
                    items: meal.items, source: meal.source, loggedAt: nil, createdAt: AppClock.now
                )
                try store.save(copy)
            }
        } catch {
            showError = true
        }
    }
}

#if DEBUG
#Preview("Plan") {
    PlanView()
        .previewEnvironment(LocalStore.preview())
}
#endif

/// Where each Plan segment was scrolled to. A class, so writing it on
/// every scroll frame doesn't re-render the page.
private final class SegmentOffsets {
    var values: [Int: CGFloat] = [:]
}

enum PlanSegment: Int, Hashable, CaseIterable { case week, recipes, grocery }

/// Which Plan segment shows, and which were opened (each stays built).
@Observable
final class PlanSegmentState {
    var segment: PlanSegment = .week
    var opened: Set<PlanSegment> = [.week]
}

private struct PlanSegmentControl: View {
    let state: PlanSegmentState
    let options: [(value: PlanSegment, title: LocalizedStringResource)]
    let select: (PlanSegment) -> Void

    var body: some View {
        VESSSegmented(selection: Binding(get: { state.segment }, set: select), options: options)
    }
}

/// The three segments, built once opened. The pages come in built by
/// `PlanView`; a switch re-renders only this layer.
private struct PlanPages<Week: View, Recipes: View, Grocery: View>: View {
    let state: PlanSegmentState
    @ViewBuilder let week: Week
    @ViewBuilder let recipes: Recipes
    @ViewBuilder let grocery: Grocery

    var body: some View {
        PlanPagesLayout(shown: state.segment.rawValue) {
            page(.week) { week }
            page(.recipes) { recipes }
            page(.grocery) { grocery }
        }
    }

    /// Always one view per segment, opened or not.
    private func page(_ segment: PlanSegment, @ViewBuilder content: () -> some View) -> some View {
        ZStack(alignment: .topLeading) {
            if state.opened.contains(segment) { content() }
        }
        .modifier(PlanPageVisibility(isShown: state.segment == segment))
    }
}

/// The shown segment appears at once and the others are hidden at once
/// (a fade from 0 read as a blank frame or two on the phone); hidden pages
/// can't be touched and are gone for VoiceOver.
private struct PlanPageVisibility: ViewModifier {
    let isShown: Bool

    func body(content: Content) -> some View {
        content
            .opacity(isShown ? 1 : 0)
            .animation(nil, value: isShown)
            .allowsHitTesting(isShown)
            .accessibilityHidden(!isShown)
            // Pages kept alive while hidden don't fetch until shown (Grocery's prices).
            .environment(\.vessPageIsShown, isShown)
    }
}

/// The Plan segments on top of each other, as tall as the shown one: the
/// others keep their layout (and scroll state) but take no room.
private struct PlanPagesLayout: Layout {
    let shown: Int

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard subviews.indices.contains(shown) else { return .zero }
        let size = subviews[shown].sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: proposal.width ?? size.width, height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for subview in subviews {
            subview.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(width: bounds.width, height: nil))
        }
    }
}

#if DEBUG
/// Plan's launch arguments for the clip and captures (see `PlanView.playDemo`).
enum PlanDemo {
    static let isSegmentDemo = ProcessInfo.processInfo.arguments.contains("-planSegmentDemo")
    static let weekOffset: Int? = {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-planWeekOffset"), index + 1 < arguments.count else { return nil }
        return Int(arguments[index + 1])
    }()
    /// `-planTraining`: Plan › Week, scrolled to Training this week.
    static let scrollsToTraining = ProcessInfo.processInfo.arguments.contains("-planTraining")
    /// `-planMonth`: Plan › Week with the month grid open.
    static let opensMonth = ProcessInfo.processInfo.arguments.contains("-planMonth")
    static var openedMonth = false
    /// `-planTrainingEdit`: Plan › Week with the Training week sheet open.
    static let opensTrainingEditor = ProcessInfo.processInfo.arguments.contains("-planTrainingEdit")
    static var openedTrainingEditor = false
    /// `-planGrocery`: Plan › Grocery.
    static let opensGrocery = ProcessInfo.processInfo.arguments.contains("-planGrocery")
    static var openedGrocery = false
    /// `-planRecipes`: Plan › Recipes.
    static let opensRecipes = ProcessInfo.processInfo.arguments.contains("-planRecipes")
    static var isOn: Bool { isSegmentDemo || weekOffset != nil || scrollsToTraining || opensMonth || opensTrainingEditor || opensGrocery || opensRecipes }
    static var played = false
}
#endif

extension EnvironmentValues {
    /// False for a Plan page kept alive but hidden; true everywhere else.
    @Entry var vessPageIsShown = true
}

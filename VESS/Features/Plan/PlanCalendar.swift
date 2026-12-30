import SwiftUI

/// Week plans for any range of days, for the strip, the month grid and the
/// selected day's line (17, 18). Reads only: nothing new is stored.
struct PlanCalendarData {
    let store: LocalStore
    let calendar: Calendar

    /// The plan of the week that contains `day`.
    func week(containing day: Date, now: Date) -> WeekPlan {
        let start = calendar.startOfWeek(for: day)
        let end = calendar.date(byAdding: .day, value: 7, to: start) ?? start
        return WeekPlan(
            weekStart: start,
            entries: store.foodEntries(from: start, to: end),
            planned: store.plannedMeals(from: start, to: end),
            now: now, calendar: calendar
        )
    }

    func day(_ day: Date, now: Date) -> WeekPlan.Day? {
        week(containing: day, now: now).days.first { calendar.isDate($0.date, inSameDayAs: day) }
    }

    /// Always six weeks from the start of the week holding the 1st, so the
    /// grid never changes height between months.
    func monthDays(_ month: Date, now: Date) -> [WeekPlan.Day] {
        let first = calendar.dateInterval(of: .month, for: month)?.start ?? month
        var start = calendar.startOfWeek(for: first)
        var days: [WeekPlan.Day] = []
        for _ in 0..<6 {
            days += week(containing: start, now: now).days
            start = calendar.date(byAdding: .day, value: 7, to: start) ?? start
        }
        return days
    }
}

extension WeekPlan.Coverage {
    var dot: VESSPlanDay.Dot {
        switch self {
        case .none: .none
        case .some: .some
        case .all: .all
        }
    }
}

extension WeekPlan.Day {
    /// Spoken after the date: "2 of 3 meals planned".
    var spokenStatus: Text {
        isPast
            ? Text("\(filledCount) of \(slots.count) meals logged")
            : Text("\(filledCount) of \(slots.count) meals planned")
    }
}

/// The calendar under the Plan title: the week strip (17) or, with a
/// `month`, the month grid (18): weekday letters, six rows of days (outside
/// the month muted, no dot), then the legend.
///
/// Rows are keyed by their first day, so the selected week's row is the same
/// view in both: expanding keeps it and unfolds the other weeks around it,
/// collapsing folds them back. Seven equal columns at every text size (the
/// days cap their own text). A horizontal swipe drags the page and pages,
/// and each page (a new `page`) slides in from the side it's on.
struct PlanCalendarGrid: View {
    /// The week shown as a strip.
    let week: [WeekPlan.Day]
    /// The month shown as a grid; `nil` for the strip.
    let month: Date?
    let selection: Date
    let calendar: Calendar
    let store: LocalStore
    /// Changes on every page (arrows, swipes, Today), never on expand or collapse.
    let page: Int
    /// +1 forward, -1 back, 0 for a crossfade.
    let direction: CGFloat
    let onSelect: (Date) -> Void
    let onSwipe: (Int) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The selected day's marker, one per page: it slides between that
    /// page's days and leaves with its page.
    @Namespace private var selectionSpace
    /// How far the page follows the finger; back to 0 when the drag ends
    /// or is cancelled (a vertical scroll took over).
    @GestureState(resetTransaction: Transaction(animation: VESSMotion.planPage)) private var dragX: CGFloat = 0
    /// The calendar's width: a page slides in by all of it.
    @State private var width: CGFloat = 0
    /// One row plus the gap under it: the other weeks fold into the top row.
    @State private var rowStep: CGFloat = 0

    /// How far a new page (and Plan's segments) slides in.
    static let pageShift: CGFloat = 28

    var body: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.md) {
            VStack(spacing: VESSSpacing.xxs) {
                if month != nil {
                    weekdayLetters
                        .transition(.opacity)
                }
                // One page at a time, the old one leaving the other way.
                ZStack(alignment: .top) {
                    VStack(spacing: VESSSpacing.xxs) {
                        ForEach(Array(rows.enumerated()), id: \.element[0].date) { index, row in
                            HStack(spacing: 0) {
                                ForEach(row, id: \.date) { cell($0) }
                            }
                            // A hairline between weeks, centred in the gap
                            // above each row after the first; it folds with its row.
                            .overlay(alignment: .top) {
                                if index > 0 {
                                    VESSHairline()
                                        .offset(y: -VESSSpacing.xxs / 2)
                                }
                            }
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                                if index == 0 { rowStep = height + VESSSpacing.xxs }
                            }
                            .transition(foldTransition(index: index))
                        }
                    }
                    .offset(x: dragX)
                    // With Reduce Motion, opening or closing the month is a
                    // new page too: a crossfade, nothing moves.
                    .id(reduceMotion ? AnyHashable("\(page).\(month != nil)") : AnyHashable(page))
                    .transition(pageTransition)
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
                // Rows show only inside the calendar's growing height, so the
                // weeks unfold instead of fading in over what's below; wide
                // enough sideways for a page's slide.
                .mask { Rectangle().padding(.horizontal, -VESSSpacing.xxl) }
                .contentShape(Rectangle())
                // The page follows the finger (not with Reduce Motion) and
                // pages past 50 pt or on a flick; else it settles back.
                .gesture(
                    DragGesture(minimumDistance: 24)
                        .updating($dragX) { value, state, _ in
                            // Turned vertical: the page goes back under the finger.
                            guard !reduceMotion, abs(value.translation.width) > abs(value.translation.height) else {
                                state = 0
                                return
                            }
                            state = value.translation.width
                        }
                        .onEnded { value in
                            let dx = value.translation.width
                            let flick = value.predictedEndTranslation.width
                            guard abs(dx) > abs(value.translation.height),
                                  abs(dx) > 50 || abs(flick) > width / 2 else { return }
                            onSwipe((abs(dx) > 50 ? dx : flick) < 0 ? 1 : -1)
                        }
                )
                .accessibilityElement(children: .contain)
                .accessibilityAction(named: Text(month == nil ? LocalizedStringResource("Next week") : "Next month")) { onSwipe(1) }
                .accessibilityAction(named: Text(month == nil ? LocalizedStringResource("Previous week") : "Previous month")) { onSwipe(-1) }
            }
            if month != nil {
                legend
                    .transition(.opacity)
            }
        }
    }

    /// The strip's one week, or the month's six.
    private var rows: [[WeekPlan.Day]] {
        guard let month else { return week.isEmpty ? [] : [week] }
        let days = PlanCalendarData(store: store, calendar: calendar).monthDays(month, now: AppClock.now)
        return stride(from: 0, to: days.count, by: 7).map { Array(days[$0..<min($0 + 7, days.count)]) }
    }

    /// A slide by the calendar's width plus a fade towards the direction
    /// of travel, so a swiped page carries on off the side; a crossfade
    /// with Reduce Motion.
    private var pageTransition: AnyTransition {
        guard !reduceMotion, direction != 0 else { return .opacity }
        let shift = max(width, Self.pageShift) * direction
        return .asymmetric(
            insertion: .offset(x: shift).combined(with: .opacity),
            removal: .offset(x: -shift).combined(with: .opacity)
        )
    }

    /// The other weeks fold up into the top row as the month closes (the
    /// kept week rises to it), and unfold from it as the month opens.
    private func foldTransition(index: Int) -> AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .offset(y: -CGFloat(index) * rowStep).combined(with: .opacity)
    }

    private func cell(_ day: WeekPlan.Day) -> some View {
        let inMonth = month.map { calendar.isDate(day.date, equalTo: $0, toGranularity: .month) } ?? true
        return VESSPlanDay(
            date: day.date,
            dot: inMonth ? day.coverage.dot : .none,
            isSelected: calendar.isDate(day.date, inSameDayAs: selection),
            isToday: day.isToday,
            isMuted: !inMonth,
            showsWeekday: month == nil,
            spokenStatus: day.spokenStatus,
            selectionGroup: reduceMotion ? nil : .init(namespace: selectionSpace, id: page)
        ) {
            onSelect(day.date)
        }
        .accessibilityIdentifier(month == nil ? "plan.day.\(day.date.formatted(.dateTime.day()))" : "")
    }

    /// "M T W T F S S", starting on the locale's first weekday.
    private var weekdayLetters: some View {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let first = calendar.firstWeekday - 1
        let letters = Array(symbols[first...] + symbols[..<first])
        return HStack(spacing: 0) {
            ForEach(Array(letters.enumerated()), id: \.offset) { _, letter in
                Text(letter)
                    .vessTextStyle(.labelCapsS)
                    .foregroundStyle(VESSColor.tertiaryText)
                    .frame(maxWidth: .infinity)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityHidden(true)
    }

    private var legend: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: VESSSpacing.lg) { legendItems }
            VStack(alignment: .leading, spacing: VESSSpacing.xs) { legendItems }
        }
        .vessTextStyle(.bodyS)
        .foregroundStyle(VESSColor.tertiaryText)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var legendItems: some View {
        HStack(spacing: VESSSpacing.xs) {
            VESSPlanDay.DotMark(dot: .all)
            Text("All main meals")
        }
        HStack(spacing: VESSSpacing.xs) {
            VESSPlanDay.DotMark(dot: .some)
            Text("Some")
        }
        HStack(spacing: VESSSpacing.xs) {
            // Today as the grid draws it on opening: the filled day circle.
            Circle().fill(VESSColor.accentFill).frame(width: 12, height: 12)
            Text("Today")
        }
    }
}

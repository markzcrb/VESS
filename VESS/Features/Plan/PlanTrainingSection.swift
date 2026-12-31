import SwiftUI

/// Plan › Week's "Training this week" (Figma R07): a card per planned or
/// done day from `TrainingWeek`, Edit for the recurring plan, and Add a
/// template. TODAY starts that template's session; PLANNED (and an earlier
/// day without a tag) opens Edit. DONE has no session detail screen yet, so
/// it opens nothing.
struct PlanTrainingSection: View {
    /// The start of the shown week.
    let weekStart: Date

    @Environment(LocalStore.self) private var store
    @Environment(StrengthSessionEngine.self) private var strength
    @Environment(\.vessOpenStrength) private var openStrength
    @State private var showEdit = false
    @State private var showNewTemplate = false

    private let calendar = Calendar.current

    var body: some View {
        let templates = store.workoutTemplates
        let cards = TrainingWeek.cards(plan: store.trainingPlan, templates: templates, sessions: store.finishedWorkoutSessions,
                                       weekStart: weekStart, now: AppClock.now, calendar: calendar)

        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            VESSSectionHeader(title: "Training this week", actionTitle: "Edit", action: { showEdit = true })
                // The card-row header, as over Plan's day sections.
                .vessRowStyle(.cards)
                .accessibilityIdentifier("plan.training.edit")
            ForEach(cards) { card in
                cardButton(card, templates: templates)
            }
            Button("Add a template") { showNewTemplate = true }
                .buttonStyle(.vessSecondary)
                .padding(.top, VESSSpacing.xs)
                .accessibilityIdentifier("plan.training.addTemplate")
        }
        .id(PlanTrainingSection.anchor)
        #if DEBUG
        .task {
            guard PlanDemo.opensTrainingEditor, !PlanDemo.openedTrainingEditor else { return }
            PlanDemo.openedTrainingEditor = true
            try? await Task.sleep(for: .seconds(1))
            showEdit = true
        }
        #endif
        .sheet(isPresented: $showEdit) {
            TrainingWeekEditor(plan: store.trainingPlan, templates: templates)
        }
        .sheet(isPresented: $showNewTemplate) {
            StrengthTemplateEditor()
        }
    }

    /// For `-planTraining` captures: Plan scrolls here.
    static let anchor = "plan.training"

    @ViewBuilder
    private func cardButton(_ card: TrainingWeek.Card, templates: [WorkoutTemplate]) -> some View {
        let identifier = "plan.training.card.\(calendar.component(.weekday, from: card.date))"
        switch (card.status, card.kind) {
        case (.done, _):
            TrainingDayCard(card: card)
                .accessibilityIdentifier(identifier)
        case (.today, .template(let id, _, _, _)):
            Button {
                guard let template = templates.first(where: { $0.id == id }) else { return }
                strength.start(from: template)
                openStrength()
            } label: {
                TrainingDayCard(card: card)
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text(strength.isActive ? "Resumes the workout in progress" : "Starts this workout"))
            .accessibilityIdentifier(identifier)
        default:
            Button { showEdit = true } label: {
                TrainingDayCard(card: card)
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("Opens the training week"))
            .accessibilityIdentifier(identifier)
        }
    }
}

/// One R07 card: weekday and date on the left, the title and a line of
/// detail, and the status tag (DONE green, TODAY link accent, PLANNED grey;
/// none for an earlier day without a session).
struct TrainingDayCard: View {
    let card: TrainingWeek.Card

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: VESSSpacing.sm))
            : AnyLayout(HStackLayout(alignment: .center, spacing: VESSSpacing.md))

        layout {
            dateColumn
            VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                Text(verbatim: card.title)
                    .vessTextStyle(.bodyMStrong)
                    .foregroundStyle(VESSColor.text)
                    .fixedSize(horizontal: false, vertical: true)
                if let detail = Self.detail(card) {
                    detail
                        .vessTextStyle(.bodyS)
                        .foregroundStyle(VESSColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let tag = Self.tag(card.status) {
                tag
            }
        }
        .padding(VESSSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(VESSColor.card, in: RoundedRectangle(cornerRadius: VESSRadius.large, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: VESSRadius.large, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenLabel)
    }

    private var dateColumn: some View {
        VStack(alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .center, spacing: 2) {
            Text(card.date, format: .dateTime.weekday(.abbreviated))
                .vessTextStyle(.labelCapsS)
                .foregroundStyle(VESSColor.tertiaryText)
            Text(card.date, format: .dateTime.day())
                .vessTextStyle(.titleL)
                .monospacedDigit()
                .foregroundStyle(VESSColor.text)
        }
        .frame(minWidth: VESSSpacing.huge - VESSSpacing.xxs, alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .center)
    }

    /// "Wednesday 18 December, Lower body, Back squat, Romanian deadlift, Walking lunge · ~55 min, Today".
    private var spokenLabel: Text {
        var parts = [Text(card.date, format: .dateTime.weekday(.wide).day().month(.wide)), Text(verbatim: card.title)]
        if let detail = Self.detail(card) { parts.append(detail) }
        if let status = Self.statusText(card.status) { parts.append(status) }
        return parts.dropFirst().reduce(parts[0]) { Text("\($0), \($1)") }
    }

    /// DONE: "Bench press, Barbell row, Pull-up · 6 exercises · 52 min".
    /// TODAY: "Back squat, Romanian deadlift, Walking lunge · ~55 min".
    /// PLANNED (and earlier): "Template · 7 exercises · ~60 min".
    /// Activity: "40 min".
    static func detail(_ card: TrainingWeek.Card) -> Text? {
        switch card.kind {
        case .session(_, let names, let count, let minutes):
            return Text("\(list(names)) · \(count) exercises · \(minutes) min")
        case .template(_, let names, let count, let typical):
            if card.status == .today {
                if let typical { return Text("\(list(names)) · ~\(typical) min") }
                return Text(verbatim: list(names))
            }
            if let typical { return Text("Template · \(count) exercises · ~\(typical) min") }
            return Text("Template · \(count) exercises")
        case .activity(let minutes):
            return minutes.map { Text("\($0)\u{00A0}min") }
        }
    }

    private static func list(_ names: [String]) -> String {
        names.formatted(.list(type: .and, width: .narrow))
    }

    static func statusText(_ status: TrainingWeek.Status?) -> Text? {
        switch status {
        case .done: Text("Done")
        case .today: Text("Today")
        case .planned: Text("Planned")
        case nil: nil
        }
    }

    static func tag(_ status: TrainingWeek.Status?) -> VESSTag? {
        switch status {
        case .done: VESSTag(text: Text("Done"), tone: .positive)
        case .today: VESSTag(text: Text("Today"), tone: .accent)
        case .planned: VESSTag(text: Text("Planned"), tone: .neutral)
        case nil: nil
        }
    }
}

/// Edit (R07): each weekday in the user's calendar order holds rest, a saved
/// template or another activity (a name and minutes). Done saves the plan,
/// which repeats every week; ✕ leaves it as it was.
struct TrainingWeekEditor: View {
    enum Choice: Hashable {
        case rest
        case template(UUID)
        case activity
    }

    let templates: [WorkoutTemplate]

    @Environment(LocalStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var choices: [Int: Choice]
    @State private var names: [Int: String]
    @State private var minutes: [Int: String]
    @State private var showError = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var pillHeight = VESSSize.iconButton

    private let calendar = Calendar.current
    static let minutesRange = 1...600

    init(plan: TrainingPlan, templates: [WorkoutTemplate]) {
        self.templates = templates
        var choices: [Int: Choice] = [:]
        var names: [Int: String] = [:]
        var minutes: [Int: String] = [:]
        for day in plan.days {
            switch day.item {
            case .template(let id) where templates.contains(where: { $0.id == id }):
                choices[day.weekday] = .template(id)
            case .template:
                break
            case .activity(let name, let value):
                choices[day.weekday] = .activity
                names[day.weekday] = name
                minutes[day.weekday] = value.map(String.init) ?? ""
            }
        }
        _choices = State(initialValue: choices)
        _names = State(initialValue: names)
        _minutes = State(initialValue: minutes)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: VESSSpacing.lg) {
                    VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                        summary
                            .vessTextStyle(.bodyMStrong)
                            .foregroundStyle(VESSColor.text)
                            .contentTransition(.numericText())
                        Text("Each day repeats every week. Pick a template, another activity or rest.")
                            .vessTextStyle(.bodyM)
                            .foregroundStyle(VESSColor.secondaryText)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    VESSRowGroup {
                        ForEach(TrainingWeek.orderedWeekdays(calendar), id: \.self) { weekday in
                            dayRow(weekday)
                        }
                    }
                    .vessRowStyle(.cards, onCardSurface: true)
                }
                .padding(.horizontal, VESSSpacing.screenInset)
                .padding(.top, VESSSpacing.md)
                .padding(.bottom, VESSSpacing.huge)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(VESSColor.card)
            .vessBottomAction {
                Button("Done", action: save)
                    .buttonStyle(.vessPrimary)
                    .accessibilityIdentifier("plan.training.done")
            }
            .vessSheetHeader("Training week", leading: .close { dismiss() })
            .vessErrorAlert(isPresented: $showError)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(VESSRadius.sheet)
    }

    /// "3 training days, 4 rest", from the choices as they stand.
    private var summary: Text {
        // As `save()` stores it: an activity without a name is rest.
        let training = (1...7).filter { weekday in
            switch choices[weekday] ?? .rest {
            case .rest: false
            case .template: true
            case .activity: !(names[weekday] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            }
        }.count
        return Text("\(training) training days, \(7 - training) rest")
    }

    /// One card per weekday: the choice's icon (activity hue for training,
    /// grey for rest), the day (secondary ink on rest), TODAY on today, and
    /// the choice as a glass pill; an activity's name and minutes below.
    private func dayRow(_ weekday: Int) -> some View {
        let choice = choices[weekday] ?? .rest
        let dayName = calendar.standaloneWeekdaySymbols[weekday - 1]
        let isTraining = choice != .rest
        let isToday = calendar.component(.weekday, from: AppClock.now) == weekday
        let isLarge = dynamicTypeSize.isAccessibilitySize
        let label = HStack(spacing: VESSRowCard.iconGap) {
            // Icons go at accessibility sizes, as on other card rows.
            if !isLarge {
                VESSRowIcon(systemImage: Self.symbol(choice), tint: isTraining ? VESSColor.activity : VESSColor.tertiaryText)
            }
            // The day name never wraps mid-word; TODAY sits under it. At
            // accessibility sizes the name has the row to itself and only
            // truncates if even that is too narrow.
            VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                Text(verbatim: dayName)
                    .vessTextStyle(.rowCardTitle)
                    .foregroundStyle(isTraining ? VESSColor.text : VESSColor.secondaryText)
                    .lineLimit(1)
                    .fixedSize(horizontal: !isLarge, vertical: false)
                if isToday {
                    VESSTag(text: Text("Today"), tone: .accent)
                }
            }
        }

        return VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            if isLarge {
                VStack(alignment: .leading, spacing: VESSSpacing.xs) {
                    label
                    menu(weekday, choice: choice, dayName: dayName)
                }
            } else {
                // The pill keeps its full width: when the day and the pill
                // don't fit side by side, the pill moves under the day.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: VESSSpacing.xs) {
                        label
                        Spacer(minLength: 0)
                        menu(weekday, choice: choice, dayName: dayName)
                            .fixedSize()
                    }
                    VStack(alignment: .leading, spacing: VESSSpacing.xs) {
                        label
                        menu(weekday, choice: choice, dayName: dayName)
                            .padding(.leading, VESSSize.rowIcon + VESSRowCard.iconGap)
                    }
                }
            }
            if choice == .activity {
                VESSTextField("Activity", text: nameBinding(weekday), prompt: "Easy walk")
                    .accessibilityIdentifier("plan.training.name.\(weekday)")
                VESSTextField("Minutes", text: minutesBinding(weekday), unit: "min")
                    .keyboardType(.numberPad)
                    .accessibilityIdentifier("plan.training.minutes.\(weekday)")
            }
        }
        .padding(.vertical, VESSSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .vessRowCardInsets(hasSubtitle: false)
    }

    /// Outlined symbols: a template is strength, another activity a walk.
    private static func symbol(_ choice: Choice) -> String {
        switch choice {
        case .rest: "moon.zzz"
        case .template: "dumbbell"
        case .activity: "figure.walk"
        }
    }

    /// The day's choice as a glass capsule (material below iOS 26, as
    /// `VESSIconButton`'s glass), opening the list of choices.
    private func menu(_ weekday: Int, choice: Choice, dayName: String) -> some View {
        let isTraining = choice != .rest
        return Menu {
            Picker(selection: Binding(get: { choices[weekday] ?? .rest }, set: { choices[weekday] = $0 })) {
                Text("Rest").tag(Choice.rest)
                ForEach(templates) { template in
                    Text(verbatim: template.name).tag(Choice.template(template.id))
                }
                Text("Other activity").tag(Choice.activity)
            } label: {
                Text(verbatim: dayName)
            }
        } label: {
            HStack(spacing: VESSSpacing.xxs) {
                choiceTitle(choice)
                    .vessTextStyle(.bodyMStrong)
                    .fontWeight(.semibold)
                    .lineLimit(1)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption.weight(.semibold))
                    .accessibilityHidden(true)
            }
            .foregroundStyle(isTraining ? VESSColor.text : VESSColor.secondaryText)
            .padding(.horizontal, VESSSpacing.md)
            .frame(minHeight: min(pillHeight, VESSSize.iconButton * 1.4))
            .modifier(VESSIconButtonSurface(variant: .glass, shape: Capsule()))
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .frame(minHeight: VESSHitTarget.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: dayName))
        .accessibilityValue(choiceTitle(choice))
        .accessibilityShowsLargeContentViewer { choiceTitle(choice) }
        .accessibilityIdentifier("plan.training.day.\(weekday)")
    }

    private func choiceTitle(_ choice: Choice) -> Text {
        switch choice {
        case .rest: Text("Rest")
        case .template(let id): Text(verbatim: templates.first { $0.id == id }?.name ?? "")
        case .activity: Text("Other activity")
        }
    }

    private func nameBinding(_ weekday: Int) -> Binding<String> {
        Binding(get: { names[weekday] ?? "" },
                set: { names[weekday] = InputLimits.clamp($0, to: InputLimits.itemName) })
    }

    private func minutesBinding(_ weekday: Int) -> Binding<String> {
        Binding(get: { minutes[weekday] ?? "" },
                set: { minutes[weekday] = String($0.filter(\.isNumber).prefix(3)) })
    }

    /// An activity without a name is saved as rest; minutes outside 1–600 are left out.
    private func save() {
        var plan = TrainingPlan()
        for weekday in 1...7 {
            switch choices[weekday] ?? .rest {
            case .rest:
                break
            case .template(let id):
                plan.set(.template(id), on: weekday)
            case .activity:
                let name = (names[weekday] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                guard !name.isEmpty else { continue }
                let value = Int(minutes[weekday] ?? "").flatMap { Self.minutesRange.contains($0) ? $0 : nil }
                plan.set(.activity(name: name, minutes: value), on: weekday)
            }
        }
        do {
            try store.save(plan)
            dismiss()
        } catch {
            showError = true
        }
    }
}

#if DEBUG
#Preview("Training cards") {
    let today = Calendar.current.startOfDay(for: AppClock.now)
    func day(_ offset: Int) -> Date { Calendar.current.date(byAdding: .day, value: offset, to: today) ?? today }
    return VStack(spacing: VESSSpacing.sm) {
        TrainingDayCard(card: .init(date: day(-2), title: "Upper body",
                                    kind: .session(id: UUID(), exerciseNames: ["Bench press", "Barbell row", "Pull-up"], exerciseCount: 6, minutes: 52),
                                    status: .done))
        TrainingDayCard(card: .init(date: today, title: "Lower body",
                                    kind: .template(id: UUID(), exerciseNames: ["Back squat", "Romanian deadlift", "Walking lunge"], exerciseCount: 5, typicalMinutes: 55),
                                    status: .today))
        TrainingDayCard(card: .init(date: day(2), title: "Full body",
                                    kind: .template(id: UUID(), exerciseNames: [], exerciseCount: 7, typicalMinutes: 60), status: .planned))
        TrainingDayCard(card: .init(date: day(4), title: "Easy walk", kind: .activity(minutes: 40), status: .planned))
    }
    .padding(VESSSpacing.screenInset)
    .vessScreenBackground(.workout)
    .preferredColorScheme(.dark)
}
#endif

import SwiftUI

/// E04: the user's own supplements and doses, with an optional daily
/// reminder each. VESS records what the user chose and never suggests one.
struct SupplementsView: View {
    @Environment(LocalStore.self) private var store
    @Environment(ReminderService.self) private var reminders
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(FoodLogUndo.self) private var undo
    @Environment(\.vessHaptics) private var haptics

    @State private var editing: Supplement?
    @State private var adding = false
    @State private var showDenied = false
    @State private var showError = false

    private let calendar = Calendar.current

    var body: some View {
        let supplements = store.supplements
        // The same log as the reminder's Taken, so a Taken there shows here.
        let today = SupplementRules.today(supplements, logs: store.supplementLogs(on: AppClock.now, calendar: calendar),
                                          on: AppClock.now, calendar: calendar)

        // Each supplement its own card; the header the card-row header.
        ProfilePage(title: "Supplements", rowStyle: .cards) {
            ProfileIntro(title: "A separate daily rhythm.", text: "Your own supplements and doses, kept apart from food. UMEVA never suggests one.")

            if supplements.isEmpty {
                Text("No supplements yet.")
                    .vessTextStyle(.bodyM)
                    .foregroundStyle(VESSColor.secondaryText)
            } else {
                VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
                    VESSSectionHeader(title: "Daily")
                    VESSRowGroup {
                        ForEach(supplements) { supplement in
                            let item = today.items.first { $0.supplement.id == supplement.id }
                            // The circle and the switch stay their own
                            // controls; tapping the rest opens the editor.
                            VESSSwipeActions(onTap: { editing = supplement }, actions: [.delete { delete(supplement) }],
                                             combinesForAccessibility: false) {
                                row(supplement, takenAt: item?.takenAt, isDue: item != nil)
                            }
                        }
                    }
                    ActivityFootnote(text: Text("Tap the circle once you've taken it today. Switch on to get a reminder at its time."))
                }
                .vessSwipeListTransition()
            }

            if showDenied {
                NotificationsDeniedNote { openSettings() }
            }

            Button("Add supplement") { adding = true }
                .buttonStyle(.vessSecondary)
                .accessibilityIdentifier("supplements.add")
        }
        .vessSwipeActionsGroup()
        .sheet(item: $editing) { SupplementEditSheet(supplement: $0) }
        .sheet(isPresented: $adding) { SupplementEditSheet(supplement: nil) }
        .vessErrorAlert(isPresented: $showError)
    }

    private func row(_ supplement: Supplement, takenAt: Date?, isDue: Bool) -> some View {
        let state: Text = takenAt.map { Text("Taken \(VESSFormat.time($0))") }
            ?? (isDue ? Text("Not taken yet today") : Text("Not due today"))
        return HStack(spacing: VESSSpacing.md) {
            // Taken today, or not yet: the habit check, with its haptic.
            Button { toggleTaken(supplement, takenAt: takenAt) } label: {
                VESSCheckMark(isDone: takenAt != nil)
            }
            .buttonStyle(.plain)
            .vessHaptic(.success, trigger: takenAt != nil) { _, new in new }
            .accessibilityLabel(Text(verbatim: supplement.name))
            .accessibilityValue(state)
            .accessibilityHint(takenAt == nil ? Text("Logs it as taken now") : Text("Marks it as not taken"))
            .accessibilityIdentifier("supplements.taken.\(supplement.name)")

            // Not a button, so a swipe can start here (the row's tap edits).
            VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                Text(supplement.name)
                    .vessTextStyle(.rowCardTitle)
                    .foregroundStyle(VESSColor.text)
                supplement.summary
                    .vessTextStyle(.rowCardSubtitle)
                    .foregroundStyle(VESSColor.secondaryText)
                state
                    .vessTextStyle(.rowCardSubtitle)
                    .foregroundStyle(takenAt == nil ? VESSColor.tertiaryText : VESSColor.secondaryText)
                    .accessibilityIdentifier("supplements.state.\(supplement.name)")
            }
            .frame(maxWidth: .infinity, minHeight: VESSHitTarget.minimum, alignment: .leading)
            .contentShape(Rectangle())
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { editing = supplement }
            .accessibilityAction(named: "Delete") { delete(supplement) }
            .accessibilityHint("Edit, or delete")

            // The switch has no visible label; VoiceOver hears the one below.
            Toggle(isOn: Binding(
                get: { supplement.reminderEnabled },
                set: { setReminder($0, for: supplement) }
            )) { EmptyView() }
            .toggleStyle(.vess)
            .fixedSize()
            .frame(minWidth: VESSHitTarget.minimum, minHeight: VESSHitTarget.minimum)
            .contentShape(Rectangle())
            .accessibilityLabel(Text("Reminder for \(supplement.name)"))
        }
        .padding(.vertical, VESSSpacing.sm)
        // A card row's insets and height, the circle where a row icon sits.
        .vessRowCardInsets(hasSubtitle: true)
    }

    /// Taken now, or (tapped again) today's log removed: what the Add
    /// sheet's Today list does.
    private func toggleTaken(_ supplement: Supplement, takenAt: Date?) {
        do {
            if takenAt == nil {
                guard let profile = store.profile else { return }
                try store.add(SupplementLog(id: UUID(), userID: profile.id, supplementID: supplement.id, takenAt: AppClock.now,
                                            dosage: supplement.dosage, unit: supplement.unit))
            } else {
                for entry in store.supplementLogs(on: AppClock.now, calendar: calendar) where entry.supplementID == supplement.id {
                    try store.deleteSupplementLog(id: entry.id)
                }
            }
        } catch {
            showError = true
        }
    }

    private func setReminder(_ on: Bool, for supplement: Supplement) {
        guard on else {
            save(supplement, reminder: false)
            return
        }
        // A reminder needs a time; the edit sheet asks for one.
        guard supplement.reminderTime != nil else {
            editing = supplement
            return
        }
        Task {
            let granted = await reminders.requestPermissionIfNeeded()
            withAnimation(reduceMotion ? nil : VESSMotion.selection) { showDenied = !granted }
            if granted { save(supplement, reminder: true) }
        }
    }

    private func save(_ supplement: Supplement, reminder: Bool) {
        var updated = supplement
        updated.reminderEnabled = reminder
        do {
            try store.save(updated)
            Task { await reminders.sync(store: store) }
        } catch {
            showError = true
        }
    }

    /// What the edit sheet's Delete does, without its confirmation: Undo
    /// (4 s) puts the supplement back with every time it was taken.
    private func delete(_ supplement: Supplement) {
        let logs = store.supplementLogs(for: supplement.id)
        do {
            try store.deleteSupplement(id: supplement.id)
            haptics.play(.warning)
            Task { await reminders.sync(store: store) }
            let reminders = reminders
            undo.showDeleted(Text("Deleted \(supplement.name)")) { store in
                try store.restore(supplement, logs: logs)
                Task { await reminders.sync(store: store) }
            }
        } catch {
            showError = true
        }
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
    }
}

/// Add or edit a supplement (E04, 22): name, the user's own dose and unit,
/// category, time of day, days, and an optional reminder (off by default).
/// A preset fills in the name, category and unit; never a dose.
struct SupplementEditSheet: View {
    let supplement: Supplement?

    @Environment(LocalStore.self) private var store

    @Environment(\.vessHaptics) private var haptics
    @Environment(ReminderService.self) private var reminders
    @Environment(\.dismiss) private var dismiss

    private enum Days: Hashable { case daily, chosen, asNeeded }

    @State private var name: String
    @State private var doseText: String
    @State private var unit: SupplementUnit
    @State private var category: SupplementCategory
    @State private var timeOfDay: SupplementTimeOfDay
    @State private var days: Days
    @State private var weekdays: Set<Locale.Weekday>
    @State private var remind: Bool
    @State private var time: Date
    @State private var showDeleteConfirmation = false
    @State private var showError = false

    private let calendar = Calendar.current

    init(supplement: Supplement?, preset: SupplementRules.Preset? = nil, category: SupplementCategory? = nil) {
        self.supplement = supplement
        _name = State(initialValue: supplement?.name ?? preset?.name ?? "")
        _doseText = State(initialValue: supplement.map { VESSFormat.quantity($0.dosage) } ?? "")
        _unit = State(initialValue: supplement?.unit ?? preset?.unit ?? .milligram)
        _category = State(initialValue: supplement?.category ?? preset?.category ?? category ?? .other)
        _timeOfDay = State(initialValue: supplement?.timeOfDay ?? .morning)
        switch supplement?.schedule {
        case .weekdays(let chosen):
            _days = State(initialValue: .chosen)
            _weekdays = State(initialValue: chosen)
        case .asNeeded:
            _days = State(initialValue: .asNeeded)
            _weekdays = State(initialValue: [])
        case .daily, nil:
            _days = State(initialValue: .daily)
            _weekdays = State(initialValue: [])
        }
        _remind = State(initialValue: supplement?.reminderEnabled ?? false)
        let parts = supplement?.reminderTime ?? (supplement?.timeOfDay ?? .morning).defaultTime
        _time = State(initialValue: Calendar.current.date(bySettingHour: parts.hour ?? 8, minute: parts.minute ?? 0, second: 0, of: AppClock.now) ?? AppClock.now)
    }

    private var dose: Double? { VESSFormat.number(from: doseText) }
    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && (dose ?? 0) > 0 && (days != .chosen || !weekdays.isEmpty)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: VESSSpacing.xl) {
                    VESSTextField("Name", text: $name)
                    HStack(alignment: .bottom, spacing: VESSSpacing.sm) {
                        VESSTextField("Dose", text: $doseText)
                            .keyboardType(.decimalPad)
                        Menu {
                            ForEach(SupplementUnit.allCases, id: \.self) { option in
                                Button { unit = option } label: { Text(option.abbreviation) }
                            }
                        } label: {
                            HStack(spacing: VESSSpacing.xxs) {
                                Text(unit.abbreviation)
                                Image(systemName: "chevron.up.chevron.down").font(.caption)
                            }
                            .vessTextStyle(.bodyM)
                            .foregroundStyle(VESSColor.text)
                            .frame(minWidth: 72, minHeight: VESSHitTarget.control)
                            .background(VESSColor.fill, in: RoundedRectangle(cornerRadius: VESSRadius.control, style: .continuous))
                        }
                        .accessibilityLabel(Text("Unit, \(Text(unit.abbreviation))"))
                    }
                    VStack(alignment: .leading, spacing: VESSSpacing.sm) {
                        VESSSectionHeader(title: "Category")
                        VESSChipFlow {
                            ForEach(SupplementCategory.allCases, id: \.self) { option in
                                VESSChip(title: option.title, isSelected: category == option) { category = option }
                            }
                        }
                    }
                    VStack(alignment: .leading, spacing: VESSSpacing.sm) {
                        VESSSectionHeader(title: "Time of day")
                        VESSSegmented(selection: $timeOfDay, options: SupplementTimeOfDay.allCases.map { ($0, $0.title) })
                        if timeOfDay == .custom {
                            VESSDateRow(title: Text("Time"), date: $time, components: .hourAndMinute, sheetTitle: "Time")
                                .vessRowCardBackground()
                        }
                    }
                    VStack(alignment: .leading, spacing: VESSSpacing.sm) {
                        VESSSectionHeader(title: "Days")
                        VESSSegmented(selection: $days, options: dayOptions)
                        if days == .chosen {
                            VESSChipFlow {
                                ForEach(orderedWeekdays, id: \.self) { day in
                                    VESSChip(title: weekdayTitle(day), isSelected: weekdays.contains(day)) {
                                        if weekdays.contains(day) { weekdays.remove(day) } else { weekdays.insert(day) }
                                    }
                                }
                            }
                        }
                    }
                    VStack(alignment: .leading, spacing: VESSSpacing.sm) {
                        ProfileToggleRow(title: Text("Reminder"), isOn: $remind)
                            .vessRowCardBackground()
                        if remind, timeOfDay != .custom {
                            VESSDateRow(title: Text("Time"), date: $time, components: .hourAndMinute, sheetTitle: "Time")
                                .vessRowCardBackground()
                        }
                    }
                    Text("UMEVA records the dose you choose. It doesn't recommend supplements or doses.")
                        .vessTextStyle(.caption)
                        .foregroundStyle(VESSColor.tertiaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    if supplement != nil {
                        Button("Delete") { showDeleteConfirmation = true }
                            .buttonStyle(.vessSecondary)
                            .accessibilityIdentifier("supplement.delete")
                    }
                }
                .padding(VESSSpacing.screenInset)
                // Rows on cards on the sheet's card surface.
                .vessRowStyle(.cards, onCardSurface: true)
            }
            .background(VESSColor.card)
            .vessDetailTitle(supplement == nil ? "Add supplement" : "Supplement")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    VESSSheetCloseButton { dismiss() }
                }
                .vessSharedBackgroundHidden()
            }
            .vessBottomAction {
                Button("Save", action: save)
                    .buttonStyle(.vessPrimary)
                    .disabled(!canSave)
                    .accessibilityIdentifier("supplement.save")
            }
            .confirmationDialog("Delete this supplement?", isPresented: $showDeleteConfirmation, titleVisibility: .visible) {
                Button("Delete", role: .destructive, action: delete)
            }
            .vessKeyboardDoneButton()
            .vessErrorAlert(isPresented: $showError)
            // A time of day picked suggests its reminder time.
            .onChange(of: timeOfDay) { _, new in
                guard new != .custom else { return }
                let parts = new.defaultTime
                time = calendar.date(bySettingHour: parts.hour ?? 8, minute: parts.minute ?? 0, second: 0, of: time) ?? time
            }
        }
        .presentationCornerRadius(VESSRadius.sheet)
        .presentationDragIndicator(.visible)
    }

    private var dayOptions: [(value: Days, title: LocalizedStringResource)] {
        var options: [(value: Days, title: LocalizedStringResource)] = [(.daily, "Daily"), (.chosen, "Chosen days")]
        // Kept only for supplements saved as needed before.
        if days == .asNeeded || supplement?.schedule == .asNeeded { options.append((.asNeeded, "As needed")) }
        return options
    }

    /// In the locale's week order.
    private var orderedWeekdays: [Locale.Weekday] {
        let all: [Locale.Weekday] = [.sunday, .monday, .tuesday, .wednesday, .thursday, .friday, .saturday]
        return (0..<7).map { all[(calendar.firstWeekday - 1 + $0) % 7] }
    }

    private func weekdayTitle(_ day: Locale.Weekday) -> LocalizedStringResource {
        let all: [Locale.Weekday] = [.sunday, .monday, .tuesday, .wednesday, .thursday, .friday, .saturday]
        let index = all.firstIndex(of: day) ?? 0
        return LocalizedStringResource(stringLiteral: calendar.shortStandaloneWeekdaySymbols[index])
    }

    private func save() {
        guard let dose else { return }
        let parts = calendar.dateComponents([.hour, .minute], from: time)
        let usesTime = remind || timeOfDay == .custom
        let schedule: SupplementSchedule = switch days {
        case .daily: .daily
        case .chosen: .weekdays(weekdays)
        case .asNeeded: .asNeeded
        }
        let updated = Supplement(
            id: supplement?.id ?? UUID(),
            name: name.trimmingCharacters(in: .whitespaces),
            dosage: dose,
            unit: unit,
            schedule: schedule,
            reminderTime: usesTime ? DateComponents(hour: parts.hour, minute: parts.minute) : nil,
            reminderEnabled: remind,
            notes: supplement?.notes,
            category: category,
            timeOfDay: timeOfDay
        )
        Task {
            // Turning a reminder on asks for permission the first time.
            var toSave = updated
            if remind, !(supplement?.reminderEnabled ?? false) {
                toSave.reminderEnabled = await reminders.requestPermissionIfNeeded()
            }
            do {
                try store.save(toSave)
                haptics.play(.success)
                await reminders.sync(store: store)
                dismiss()
            } catch {
                showError = true
            }
        }
    }

    private func delete() {
        guard let supplement else { return }
        do {
            try store.deleteSupplement(id: supplement.id)
            haptics.play(.warning)
            Task { await reminders.sync(store: store) }
            dismiss()
        } catch {
            showError = true
        }
    }
}

extension SupplementCategory {
    var title: LocalizedStringResource {
        switch self {
        case .vitamins: "Vitamins"
        case .minerals: "Minerals"
        case .omega3: "Omega-3"
        case .performance: "Performance"
        case .herbal: "Herbal"
        case .other: "Other"
        }
    }
}

extension SupplementTimeOfDay {
    var title: LocalizedStringResource {
        switch self {
        case .morning: "Morning"
        case .withMeal: "With a meal"
        case .evening: "Evening"
        case .custom: "Custom"
        }
    }

    /// The reminder time it suggests; the user can change it.
    var defaultTime: DateComponents {
        switch self {
        case .morning: DateComponents(hour: 8, minute: 0)
        case .withMeal: DateComponents(hour: 12, minute: 30)
        case .evening, .custom: DateComponents(hour: 20, minute: 0)
        }
    }
}

/// "Notifications are off for VESS" with a way to Settings.
struct NotificationsDeniedNote: View {
    let openSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            Text("Notifications are off for UMEVA. You can turn them on in Settings.")
                .vessTextStyle(.bodyS)
                .foregroundStyle(VESSColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            Button("Open Settings", action: openSettings)
                .buttonStyle(.vessSecondary)
        }
    }
}

extension Supplement {
    /// "1,000 IU · 08:00" or "5 g · no reminder".
    var summary: Text {
        let dose = Text(verbatim: unit.amountText(dosage))
        guard let time = reminderTime,
              let date = Calendar.current.date(from: DateComponents(year: 2000, month: 1, day: 1, hour: time.hour, minute: time.minute))
        else { return Text("\(dose) · no reminder") }
        return Text("\(dose) · \(VESSFormat.time(date))")
    }
}

extension SupplementUnit {
    /// "1 capsule", "2 tablets", "1,000 IU".
    func amountText(_ amount: Double) -> String {
        if let count = Int(exactly: amount) {
            switch self {
            case .capsule: return String(localized: "\(count) capsule")
            case .tablet: return String(localized: "\(count) tablet")
            default: break
            }
        }
        switch self {
        case .capsule: return String(localized: "\(VESSFormat.quantity(amount)) capsules")
        case .tablet: return String(localized: "\(VESSFormat.quantity(amount)) tablets")
        default: return "\(VESSFormat.quantity(amount)) \(String(localized: abbreviation))"
        }
    }

    var abbreviation: LocalizedStringResource {
        switch self {
        case .milligram: "mg"
        case .microgram: "µg"
        case .gram: "g"
        case .internationalUnit: "IU"
        case .capsule: "capsule"
        case .tablet: "tablet"
        case .milliliter: "ml"
        }
    }
}

import SwiftUI

/// W01: the strength session in progress, as a full-height sheet. The rest
/// pill and Finish on top, the day and session, every exercise's set table,
/// Add exercise, a quiet session note and today's protein. Renders
/// `StrengthSessionEngine` and calls it; the sheet closing keeps the session.
struct StrengthSessionView: View {
    @Environment(StrengthSessionEngine.self) private var engine
    @Environment(LocalStore.self) private var store
    @Environment(ReminderService.self) private var reminders
    @Environment(FoodLogUndo.self) private var undo
    @Environment(\.vessHaptics) private var haptics

    private enum PickerRequest: Identifiable {
        case add
        case replace(UUID)

        var id: String {
            switch self {
            case .add: "add"
            case .replace(let id): id.uuidString
            }
        }
    }

    private enum NoteTarget: Equatable {
        case session
        case exercise(UUID)
    }

    private struct SummaryItem: Identifiable {
        let id = UUID()
        let summary: WorkoutSummary
    }

    @State private var picker: PickerRequest?
    @State private var history: StrengthExerciseRoute?
    @State private var noteTarget: NoteTarget?
    @State private var noteText = ""
    @State private var confirmsDiscard = false
    @State private var summary: SummaryItem?
    @State private var showError = false
    @State private var opensChef = false
    @State private var showsRest = false
    @State private var explainsRestNotification = false
    @State private var successTicks = 0
    @State private var recordTicks = 0

    private let calendar = Calendar.current

    private var display: StrengthDisplay {
        StrengthDisplay(unit: store.profile?.strengthWeightUnit)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                if let session = engine.session {
                    VStack(alignment: .leading, spacing: VESSSpacing.xl) {
                        titleBlock(session)
                        ForEach(Array(session.exercises.enumerated()), id: \.element.id) { position, exercise in
                            StrengthExerciseBlock(
                                exercise: exercise,
                                position: position,
                                isFirst: position == 0,
                                isLast: position == session.exercises.count - 1,
                                display: display,
                                onReplace: { picker = .replace(exercise.id) },
                                onNote: { editNote(.exercise(exercise.id), current: exercise.note) },
                                onHistory: { history = StrengthExerciseRoute(id: exercise.exerciseId, name: exercise.exerciseName) },
                                onRemove: { remove(exercise) },
                                onCheck: played
                            )
                        }
                        Button("Add exercise") { picker = .add }
                            .buttonStyle(.vessSecondary)
                            .accessibilityIdentifier("strength.addExercise")
                        proteinCard
                    }
                    .padding(.horizontal, VESSSpacing.screenInset)
                    .padding(.top, VESSSpacing.md)
                    .padding(.bottom, VESSSpacing.huge)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            // Undo for a deleted set or exercise, on this sheet.
            .vessFoodUndoToast()
            .vessSwipeActionsGroup()
            .background(VESSColor.card)
            .safeAreaInset(edge: .top, spacing: 0) { header }
            .toolbar(.hidden, for: .navigationBar)
            .vessKeyboardDoneButton()
            .navigationDestination(isPresented: $opensChef) {
                ScrollView {
                    AIChefContent(initialSort: .protein) { opensChef = false }
                        .padding(.horizontal, VESSSpacing.screenInset)
                        .padding(.bottom, VESSSpacing.huge)
                }
                .vessSheetPush("AI Chef", onClose: nil, background: VESSColor.card)
            }
        }
        .vessHaptic(.success, trigger: successTicks)
        .vessHaptic(.record, trigger: recordTicks)
        .sheet(item: $picker) { request in
            switch request {
            case .add:
                StrengthExercisePicker(title: "Add exercise") { engine.addExercise($0) }
            case .replace(let id):
                StrengthExercisePicker(title: "Replace exercise") { engine.replaceExercise(id: id, with: $0) }
            }
        }
        .sheet(item: $history) { route in
            StrengthExerciseDetailSheet(exerciseId: route.id, exerciseName: route.name)
        }
        .sheet(isPresented: $showsRest) {
            StrengthRestSheet(display: display)
        }
        #if DEBUG
        // Captures: W02 over W01 (`-strengthRestDemo`).
        .task {
            guard StrengthDemo.opensRest else { return }
            try? await Task.sleep(for: .seconds(1))
            showsRest = true
        }
        #endif
        .sheet(item: $summary) { item in
            StrengthSummarySheet(summary: item.summary, display: display) {
                do {
                    // W01 closes when the session ends (RootTabView).
                    try engine.finish()
                    return true
                } catch {
                    return false
                }
            }
        }
        .alert("Note", isPresented: Binding(get: { noteTarget != nil }, set: { if !$0 { noteTarget = nil } })) {
            TextField("Note", text: $noteText, axis: .vertical)
            Button("Save", action: saveNote)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Notes stay on this iPhone.")
        }
        .confirmationDialog("Discard this workout?", isPresented: $confirmsDiscard, titleVisibility: .visible) {
            Button("Discard", role: .destructive, action: discard)
            Button("Keep going", role: .cancel) {}
        } message: {
            Text("No set is checked yet, so there is nothing to save.")
        }
        // Before the system prompt, once: only Continue, which always goes on
        // to it (App Review 5.1.1(iv)). The timer runs whatever is chosen.
        .alert("Know when your rest is over", isPresented: $explainsRestNotification) {
            Button("Continue", action: requestRestNotification)
        } message: {
            Text("If you leave UMEVA during a rest, a notification says when it's over. iOS asks next; the timer works either way.")
        }
        .vessErrorAlert(isPresented: $showError)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(VESSRadius.sheet)
        .presentationBackground(VESSColor.card)
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: VESSSpacing.sm) {
            if let endsAt = engine.restEndsAt {
                TimelineView(.periodic(from: AppClock.now, by: 1)) { _ in
                    let left = endsAt.timeIntervalSince(AppClock.now)
                    if left > 0 { restPill(left) }
                }
            }
            Spacer(minLength: 0)
            Button("Finish", action: finish)
                .buttonStyle(.vessPrimary)
                .fixedSize()
                .accessibilityIdentifier("strength.finish")
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .padding(.horizontal, VESSSpacing.screenInset)
        .padding(.top, VESSSpacing.xl)
        .padding(.bottom, VESSSpacing.xs)
        .background(VESSColor.card)
    }

    /// "Rest 1:12". Opens the rest timer (W02).
    private func restPill(_ left: TimeInterval) -> some View {
        Button {
            showsRest = true
        } label: {
            Label {
                Text("Rest \(StrengthDisplay.clock(left.rounded(.up)))")
                    .monospacedDigit()
            } icon: {
                Image(systemName: "clock")
            }
            .vessTextStyle(.bodyMStrong)
            .foregroundStyle(VESSColor.accent)
            .padding(.horizontal, VESSSpacing.md)
            .frame(minHeight: VESSSetTable.restPillHeight)
            .background(VESSColor.tintLink, in: Capsule())
            .frame(minHeight: VESSHitTarget.minimum)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("strength.rest")
    }

    // MARK: Title

    private func titleBlock(_ session: WorkoutSession) -> some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
            Text("\(Text(session.start, format: .dateTime.weekday(.wide))) · \(session.title)")
                .vessTextStyle(.displayM)
                .foregroundStyle(VESSColor.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            TimelineView(.periodic(from: AppClock.now, by: 1)) { _ in
                let elapsed = StrengthDisplay.clock(AppClock.now.timeIntervalSince(session.start))
                Text("Started \(VESSFormat.time(session.start)) · \(elapsed) · \(Text("\(engine.doneSetCount) of \(engine.totalSetCount) sets"))")
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
                    .monospacedDigit()
                    .fixedSize(horizontal: false, vertical: true)
            }
            sessionNote(session.note)
        }
    }

    /// Quiet: "Add a note", or the note itself, which opens it to edit.
    private func sessionNote(_ note: String?) -> some View {
        Button {
            editNote(.session, current: note)
        } label: {
            Group {
                if let note {
                    Text(verbatim: note)
                        .foregroundStyle(VESSColor.secondaryText)
                } else {
                    Label("Add a note", systemImage: "square.and.pencil")
                        .foregroundStyle(VESSColor.tertiaryText)
                }
            }
            .vessTextStyle(.bodyS)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: VESSHitTarget.minimum, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(note.map { Text("Workout note, \($0)") } ?? Text("Add a workout note"))
        .accessibilityIdentifier("strength.note")
    }

    // MARK: Protein

    @ViewBuilder
    private var proteinCard: some View {
        let now = AppClock.now
        if let note = StrengthProteinNote(profile: store.profile,
                                          entries: store.foodEntries(on: now, calendar: calendar),
                                          drinks: store.hydrationLogs(on: now, calendar: calendar),
                                          now: now, calendar: calendar) {
            VESSInsightCard(kicker: Text("Today's protein"), text: note.text, linkTitle: "Ideas from your pantry") {
                opensChef = true
            }
            .accessibilityIdentifier("strength.protein")
        }
    }

    // MARK: Actions

    private func played(_ check: StrengthSessionEngine.SetCheck) {
        guard case .done(let isNewBest) = check else { return }
        if isNewBest { recordTicks += 1 } else { successTicks += 1 }
        // The first rest timer explains the notification, until iOS has asked.
        guard engine.rest != nil else { return }
        Task {
            if await reminders.shouldExplainRestNotification() { explainsRestNotification = true }
        }
    }

    private func requestRestNotification() {
        Task {
            _ = await reminders.requestPermissionIfNeeded()
            reminders.syncRestOver(endsAt: engine.restEndsAt)
        }
    }

    /// Removes at once and offers Undo, as deleting food does.
    private func remove(_ exercise: WorkoutExercise) {
        guard let removed = engine.removeExercise(id: exercise.id) else { return }
        haptics.play(.warning)
        undo.showDeleted(Text("Removed \(exercise.exerciseName)")) { [engine] _ in
            engine.restoreExercise(removed)
        }
    }

    private func finish() {
        if engine.doneSetCount == 0 {
            confirmsDiscard = true
        } else if let current = engine.summary() {
            summary = SummaryItem(summary: current)
        }
    }

    private func discard() {
        do {
            try engine.discard()
        } catch {
            showError = true
        }
    }

    private func editNote(_ target: NoteTarget, current: String?) {
        noteText = current ?? ""
        noteTarget = target
    }

    private func saveNote() {
        switch noteTarget {
        case .session: engine.setSessionNote(noteText)
        case .exercise(let id): engine.setNote(noteText, exerciseID: id)
        case nil: break
        }
        noteTarget = nil
    }
}

#if DEBUG
#Preview("W01") {
    let store = LocalStore.preview()
    let engine = StrengthSessionEngine(store: store)
    Color.clear
        .sheet(isPresented: .constant(true)) {
            StrengthSessionView()
        }
        .environment(engine)
        .previewEnvironment(store)
        .onAppear {
            engine.start(title: "Upper body")
            if let bench = ExerciseLibrary.exercise(id: "bench-press") { engine.addExercise(bench) }
        }
        .preferredColorScheme(.dark)
}
#endif

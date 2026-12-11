import SwiftUI

/// W01: the strength session in progress, as a full-height sheet. Minimize
/// and Finish on top, the day and the running clock, three stat tiles, every
/// exercise as a card with Add exercise after them, and a docked bar: the
/// clock, or the rest with −15 s, +15 s and Skip. Renders `StrengthSessionEngine` and
/// calls it; the sheet closing (Minimize) keeps the session.
struct StrengthSessionView: View {
    @Environment(StrengthSessionEngine.self) private var engine
    @Environment(LocalStore.self) private var store
    @Environment(ReminderService.self) private var reminders
    @Environment(FoodLogUndo.self) private var undo
    @Environment(\.vessHaptics) private var haptics
    @Environment(\.vessShowStrengthSummary) private var showSummary
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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

    @State private var picker: PickerRequest?
    @State private var history: StrengthExerciseRoute?
    /// The exercise whose note is being edited.
    @State private var noteExercise: UUID?
    @State private var noteText = ""
    @State private var confirmsDiscard = false
    @State private var confirmsFinish = false
    /// The session just finished, drawn while W01 goes down, so it never shows empty.
    @State private var finishedSession: WorkoutSession?
    @State private var showError = false
    @State private var showsRest = false
    @State private var explainsRestNotification = false
    @State private var keyboard = NumberPadFocus.shared
    @State private var successTicks = 0
    @State private var recordTicks = 0

    private var display: StrengthDisplay {
        StrengthDisplay(unit: store.profile?.strengthWeightUnit)
    }

    private var hasExercises: Bool {
        !((engine.session ?? finishedSession)?.exercises.isEmpty ?? true)
    }

    /// With exercises, or while a rest runs (its countdown and Skip stay
    /// reachable even if the last exercise was removed).
    private var showsDock: Bool {
        hasExercises || engine.rest != nil
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                if let session = engine.session ?? finishedSession {
                    VStack(alignment: .leading, spacing: VESSSpacing.xl) {
                        hero(session)
                        stats(session)
                        if session.exercises.isEmpty {
                            emptyState
                        } else {
                            VStack(spacing: VESSSpacing.sm) {
                                ForEach(Array(session.exercises.enumerated()), id: \.element.id) { position, exercise in
                                    StrengthExerciseBlock(
                                        exercise: exercise,
                                        position: position,
                                        isFirst: position == 0,
                                        isLast: position == session.exercises.count - 1,
                                        display: display,
                                        onReplace: { picker = .replace(exercise.id) },
                                        onNote: { editNote(exercise) },
                                        onHistory: { history = StrengthExerciseRoute(id: exercise.exerciseId, name: exercise.exerciseName) },
                                        onRemove: { remove(exercise) },
                                        onCheck: played
                                    )
                                    // A picked exercise comes in instead of jumping into place.
                                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: VESSMotion.cardInsertScale, anchor: .top)))
                                }
                            }
                            // Always here, at the end of the list, so nothing
                            // reflows when a rest starts or ends.
                            Button { picker = .add } label: {
                                Label("Add exercise", systemImage: "plus")
                            }
                            .buttonStyle(.vessSecondary)
                            .accessibilityIdentifier("strength.addExercise")
                        }
                    }
                    .padding(.horizontal, VESSSpacing.screenInset)
                    .padding(.top, VESSSpacing.xs)
                    .padding(.bottom, VESSSpacing.xl)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            // Undo for a deleted set or exercise, on this sheet.
            .vessFoodUndoToast()
            .vessSwipeActionsGroup()
            .background(VESSColor.background)
            .safeAreaInset(edge: .top, spacing: 0) { header }
            // Out of the layout while a field is edited: riding up with the
            // keyboard, the dock covered the row being edited. It fades out
            // as editing begins (before the keyboard rises) and back in
            // when it ends.
            .safeAreaInset(edge: .bottom, spacing: 0) {
                ZStack {
                    if showsDock, !keyboard.isEditingText {
                        dock.transition(.opacity)
                    }
                }
                .animation(VESSMotion.dockKeyboardFade, value: keyboard.isEditingText)
            }
            .toolbar(.hidden, for: .navigationBar)
            .vessKeyboardDoneButton()
        }
        .vessHaptic(.success, trigger: successTicks)
        .vessHaptic(.record, trigger: recordTicks)
        .sheet(item: $picker) { request in
            switch request {
            case .add:
                StrengthExercisePicker(title: "Add exercise") { exercise in
                    withAnimation(reduceMotion ? VESSMotion.reducedCrossfade : VESSMotion.cardInsert) {
                        engine.addExercise(exercise)
                    }
                }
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
        .alert("Note", isPresented: Binding(get: { noteExercise != nil }, set: { if !$0 { noteExercise = nil } })) {
            TextField("Note", text: $noteText, axis: .vertical)
            Button("Save", action: saveNote)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Notes stay on this iPhone.")
        }
        // Only with sets left unchecked: those aren't saved.
        .vessConfirmSheet(
            isPresented: $confirmsFinish,
            systemImage: "flag.checkered",
            title: "Finish workout?",
            message: "Sets you haven't checked aren't saved.",
            confirmTitle: "Finish",
            confirmIdentifier: "strength.finish.confirm",
            cancelIdentifier: "strength.finish.keepGoing",
            action: save
        )
        .vessConfirmSheet(
            isPresented: $confirmsDiscard,
            systemImage: "trash",
            title: "Discard this workout?",
            message: "No set is checked yet, so there is nothing to save.",
            confirmTitle: "Discard",
            role: .destructive,
            confirmIdentifier: "strength.discard.confirm",
            cancelIdentifier: "strength.discard.keepGoing",
            action: discard
        )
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
        .presentationBackground(VESSColor.background)
    }

    // MARK: Header

    /// Minimize (the session keeps running) and Finish.
    private var header: some View {
        HStack(spacing: VESSSpacing.sm) {
            VESSIconButton(systemImage: "chevron.down", label: "Minimize workout") { dismiss() }
                .accessibilityIdentifier("strength.minimize")
            Spacer(minLength: 0)
            // Nothing checked yet means nothing to save: a muted Discard (with
            // its confirm sheet), so Add exercise stays the one primary action.
            // From the first checked set on, Finish is primary, rest or not.
            // The finished session too, so the label doesn't flip while W01 goes down.
            let canSave = (engine.session ?? finishedSession).map(StrengthRules.doneSetCount) ?? 0 > 0
            Button(canSave ? "Finish" : "Discard", action: finish)
                .buttonStyle(VESSButtonStyle(variant: canSave ? .primary : .secondary))
                .fixedSize()
                .accessibilityIdentifier("strength.finish")
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .padding(.horizontal, VESSSpacing.screenInset - VESSSpacing.xxs)
        .padding(.top, VESSSpacing.xl)
        .padding(.bottom, VESSSpacing.xs)
        .background(VESSColor.background)
    }

    // MARK: Hero

    /// "Wednesday · Upper body" over the running clock.
    private func hero(_ session: WorkoutSession) -> some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
            Text("\(Text(session.start, format: .dateTime.weekday(.wide))) · \(session.title)")
                .vessTextStyle(.bodyS)
                .foregroundStyle(VESSColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            TimelineView(.periodic(from: AppClock.now, by: 1)) { _ in
                let elapsed = AppClock.now.timeIntervalSince(session.start)
                Text(verbatim: StrengthDisplay.clock(elapsed))
                    .vessTextStyle(.timerHero)
                    .foregroundStyle(VESSColor.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                    .accessibilityLabel(Text("Workout time"))
                    .accessibilityValue(Text(verbatim: StrengthDisplay.spoken(elapsed)))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Volume of the done working sets, sets done of all, and exercises.
    private func stats(_ session: WorkoutSession) -> some View {
        let sets = session.exercises.flatMap(\.sets)
        let done = StrengthRules.doneSetCount(session)
        let volume = sets.reduce(0) { $0 + $1.volumeKg(bodyWeightKg: engine.bodyWeightKg) }
        // Done working sets but no volume: bodyweight sets without a body weight.
        let bodyweightOnly = volume == 0 && sets.contains { $0.isDone && !$0.isWarmup }
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: VESSSpacing.xs))
            : AnyLayout(HStackLayout(spacing: VESSSpacing.xs))
        return layout {
            if bodyweightOnly {
                VESSStatTile(title: "Volume", value: Text(verbatim: "—"), caption: Text("Bodyweight"))
            } else {
                VESSStatTile(title: "Volume", value: Text(verbatim: display.volume(volume)))
            }
            VESSStatTile(title: "Sets",
                         value: Text("\(done) of \(sets.count)", comment: "W01: sets done of all the session's sets, such as 4 of 12."),
                         spokenValue: Text("\(done) of \(sets.count) sets"))
            VESSStatTile(title: "Exercises", value: Text(verbatim: "\(session.exercises.count)"))
        }
    }

    // MARK: Empty

    private var emptyState: some View {
        VStack(spacing: VESSSpacing.lg) {
            Image(systemName: "dumbbell")
                .font(.title2)
                .foregroundStyle(VESSColor.secondaryText)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .frame(width: VESSSize.emptyStateMark, height: VESSSize.emptyStateMark)
                .background(Circle().fill(VESSColor.fill))
                .accessibilityHidden(true)
            Text("Add your first exercise. Sets, rest and bests follow from there.")
                .vessTextStyle(.bodyM)
                .foregroundStyle(VESSColor.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button("Add exercise") { picker = .add }
                .buttonStyle(.vessPrimary)
                .accessibilityIdentifier("strength.addExercise")
        }
        .frame(maxWidth: .infinity)
        .padding(.top, VESSSpacing.md)
    }

    // MARK: Dock

    /// The workout clock, or the rest. One countdown on screen: with the
    /// full rest timer (W02) open, the bar shows the clock. The engine ends
    /// the rest at zero (`AppRootView.endRest`), which swaps the bar back.
    /// The choice is made here, outside the per-second timelines, so the
    /// swap is one animated change: a cross-fade, and the bar widening from
    /// the clock to the rest's controls (`VESSMotion.dockSwap`).
    private var dock: some View {
        let rest = showsRest ? nil : engine.rest
        let session = engine.session ?? finishedSession
        // Reduce Motion: always full width, so the swap is only a cross-fade.
        return VESSDockedBar(fillsWidth: rest != nil || reduceMotion) {
            ZStack {
                if let rest {
                    TimelineView(.periodic(from: AppClock.now, by: 1)) { _ in
                        StrengthRestBar(rest: rest, now: AppClock.now) { showsRest = true }
                    }
                    .transition(.opacity)
                } else if let session {
                    TimelineView(.periodic(from: AppClock.now, by: 1)) { _ in
                        clockBar(session, now: AppClock.now)
                    }
                    .transition(.opacity)
                }
            }
        }
        .animation(reduceMotion ? VESSMotion.reducedCrossfade : VESSMotion.dockSwap, value: rest != nil)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    private func clockBar(_ session: WorkoutSession, now: Date) -> some View {
        let elapsed = now.timeIntervalSince(session.start)
        return HStack(spacing: VESSSpacing.sm) {
            Text(verbatim: StrengthDisplay.clock(elapsed))
                .vessTextStyle(.timerBar)
                .foregroundStyle(VESSColor.text)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityLabel(Text("Workout time"))
                .accessibilityValue(Text(verbatim: StrengthDisplay.spoken(elapsed)))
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
        let sets = engine.session?.exercises.flatMap(\.sets) ?? []
        if engine.doneSetCount == 0 {
            confirmsDiscard = true
        } else if sets.contains(where: { !$0.isDone }) {
            confirmsFinish = true
        } else {
            save()
        }
    }

    /// Saves; RootTabView swaps W01 for the summary in one presentation.
    private func save() {
        let session = engine.session
        do {
            guard let summary = try engine.finish() else { return }
            finishedSession = session
            showSummary(summary, display: display)
        } catch {
            showError = true
        }
    }

    private func discard() {
        do {
            try engine.discard()
        } catch {
            showError = true
        }
    }

    private func editNote(_ exercise: WorkoutExercise) {
        noteText = exercise.note ?? ""
        noteExercise = exercise.id
    }

    private func saveNote() {
        if let noteExercise { engine.setNote(noteText, exerciseID: noteExercise) }
        noteExercise = nil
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

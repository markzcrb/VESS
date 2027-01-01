import SwiftUI

/// W01: the strength session in progress, as a full-height sheet. Minimize
/// and Finish on top, the day and title, Duration and Volume tiles, every
/// exercise as a card, and a docked bar: the clock and Add exercise, or
/// the rest with −15 s, +15 s and Skip (Add exercise then sits after the
/// last card). Renders `StrengthSessionEngine` and calls it; the sheet closing (Minimize) keeps the session.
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
    /// What the picker chose, applied when it has gone down (`applyPick`).
    @State private var pendingPick: (PickerRequest, StrengthExercise)?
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
    /// The dock's measured height, reserved at the bottom of the list.
    @State private var dockHeight: CGFloat = 0
    @State private var successTicks = 0
    @State private var recordTicks = 0
    /// The muscle map open or folded; remembered between sessions.
    @AppStorage("strength.musclesExpanded") private var musclesExpanded = true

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

    /// A field is edited or the keyboard is still on screen.
    private var keyboardHidesDock: Bool {
        keyboard.isEditingText || keyboard.isKeyboardShown
    }

    /// The dock shows the rest (not the clock and Add exercise).
    private var restInDock: Bool {
        engine.rest != nil && !showsRest
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                if let session = engine.session ?? finishedSession {
                    VStack(alignment: .leading, spacing: VESSSpacing.xl) {
                        hero(session)
                        stats(session)
                        if !session.exercises.isEmpty {
                            muscles(session)
                        }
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
                                    // Reduce Motion: only the card fades in; the list below
                                    // it moves down at once rather than sliding. Removal
                                    // stays instant, as without Reduce Motion.
                                    .transition(reduceMotion
                                        ? .asymmetric(insertion: .opacity.animation(VESSMotion.reducedCrossfade), removal: .identity)
                                        : .opacity.combined(with: .scale(scale: VESSMotion.cardInsertScale, anchor: .top)))
                                }
                            }
                            // The dock offers Add exercise next to the clock; while
                            // it shows the rest, Add exercise is here instead. Its
                            // room is always kept, so nothing reflows when a rest
                            // starts or ends.
                            let addInList = restInDock
                            Button { picker = .add } label: {
                                Label("Add exercise", systemImage: "plus")
                            }
                            .buttonStyle(.vessSecondary)
                            .accessibilityIdentifier("strength.addExercise")
                            .opacity(addInList ? 1 : 0)
                            .disabled(!addInList)
                            .accessibilityHidden(!addInList)
                        }
                    }
                    .padding(.horizontal, VESSSpacing.screenInset)
                    .padding(.top, VESSSpacing.xs)
                    .padding(.bottom, VESSSpacing.xl)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            #if DEBUG
            .defaultScrollAnchor(StrengthDemo.sessionScrollAnchor, for: .initialOffset)
            #endif
            // Undo for a deleted set or exercise, on this sheet.
            .vessFoodUndoToast()
            .vessSwipeActionsGroup()
            .background(VESSColor.background)
            .safeAreaInset(edge: .top, spacing: 0) { header }
            // The dock's room at the bottom of the list. Gone at once while a
            // field is edited, so the edited row scrolls in right above the
            // keyboard.
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if showsDock, !keyboardHidesDock {
                    Color.clear.frame(height: dockHeight)
                }
            }
            // The dock itself ignores the keyboard, so it never rides up with
            // it. It leaves at once as editing begins (no fade, so no frame of
            // it over the rising keyboard) and fades back in only once the
            // keyboard is fully down.
            .overlay(alignment: .bottom) {
                ZStack {
                    if showsDock, !keyboardHidesDock {
                        dock
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { dockHeight = $0 }
                            .transition(.asymmetric(insertion: .opacity.animation(VESSMotion.dockKeyboardFade), removal: .identity))
                    }
                }
                .ignoresSafeArea(.keyboard, edges: .bottom)
            }
            .toolbar(.hidden, for: .navigationBar)
            .vessKeyboardDoneButton()
        }
        .vessHaptic(.success, trigger: successTicks)
        .vessHaptic(.record, trigger: recordTicks)
        // The pick is applied once the picker is fully down: applied while
        // it slid down, the new card's layout stalled the dismissal and the
        // sheet jumped.
        .sheet(item: $picker, onDismiss: applyPick) { request in
            switch request {
            case .add:
                StrengthExercisePicker(title: "Add exercise") { pendingPick = (.add, $0) }
            case .replace(let id):
                StrengthExercisePicker(title: "Replace exercise") { pendingPick = (.replace(id), $0) }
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
            message: "No working set is checked yet, so there is nothing to save.",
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
            // Nothing checked yet means nothing to save: Discard (with its
            // confirm sheet); from the first checked set on, Finish. Both a
            // quiet outline, so Add exercise stays the one strong action.
            // The finished session too, so the label doesn't flip while W01 goes down.
            let canSave = ((engine.session ?? finishedSession).map(StrengthRules.doneSetCount) ?? 0) > 0
            Button(canSave ? "Finish" : "Discard", action: finish)
                .buttonStyle(.vessOutline)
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

    /// "Wednesday · Upper body", the screen's title line.
    private func hero(_ session: WorkoutSession) -> some View {
        Text("\(Text(session.start, format: .dateTime.weekday(.wide))) · \(session.title)")
            .vessTextStyle(.titleL)
            .foregroundStyle(VESSColor.text)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }

    /// The running duration, and the volume of the done working sets with
    /// the sets done of all under it.
    private func stats(_ session: WorkoutSession) -> some View {
        let sets = session.exercises.flatMap(\.sets)
        // Working sets only: warm-ups don't count ("5 of 9 sets").
        let done = StrengthRules.doneSetCount(session)
        let working = StrengthRules.workingSetCount(session)
        let volume = sets.reduce(0) { $0 + $1.volumeKg(bodyWeightKg: engine.bodyWeightKg) }
        // Done working sets but no volume: bodyweight sets without a body weight.
        let bodyweightOnly = volume == 0 && sets.contains { $0.isDone && !$0.isWarmup }
        // At accessibility sizes the tiles stack, each title and value on
        // one line (capped at AX3 so they fit it), so the column stays short
        // enough to sit above the docked rest timer instead of under it.
        let isColumn = dynamicTypeSize.isAccessibilitySize
        let layout = isColumn
            ? AnyLayout(VStackLayout(spacing: VESSSpacing.xs))
            : AnyLayout(HStackLayout(spacing: VESSSpacing.xs))
        let setsDone = Text("\(done) of \(working) sets")
        return layout {
            StrengthDurationTile(start: session.start, isInline: isColumn)
            if bodyweightOnly {
                VESSStatTile(title: "Volume", value: Text(verbatim: "—"),
                             spokenValue: Text("\(Text("Bodyweight")), \(setsDone)"),
                             caption: Text("\(Text("Bodyweight")) · \(setsDone)"))
                    .inline(isColumn)
            } else {
                let value = display.volume(volume)
                VESSStatTile(title: "Volume", value: Text(verbatim: value),
                             spokenValue: Text("\(Text(verbatim: value)), \(setsDone)"),
                             caption: setsDone)
                    .rolling(volume)
                    .inline(isColumn)
            }
        }
        // One height for both tiles in a row.
        .fixedSize(horizontal: false, vertical: true)
        .dynamicTypeSize(...DynamicTypeSize.accessibility3)
    }

    // MARK: Muscles

    /// "Muscles" and a chevron over the map and its list: the groups with
    /// at least one done working set (`StrengthStats.muscleShares`). Folds
    /// away with a tap; the figure sits beside the list, above it at
    /// accessibility sizes.
    private func muscles(_ session: WorkoutSession) -> some View {
        // Only this session's exercises: bundled ones from the library, a
        // fetch only for custom ones.
        let groups = Set(session.exercises.map(\.exerciseId)).reduce(into: [String: MuscleGroup]()) { groups, id in
            groups[id] = store.strengthExercise(id: id)?.muscleGroup
        }
        let trained = Set(StrengthStats.muscleShares(of: [session], muscleGroups: groups).map(\.group))
        return VStack(alignment: .leading, spacing: VESSSpacing.md) {
            Button {
                if reduceMotion {
                    musclesExpanded.toggle()
                } else {
                    withAnimation(VESSMotion.spring) { musclesExpanded.toggle() }
                }
            } label: {
                HStack(spacing: VESSSpacing.xs) {
                    Text("Muscles")
                        .vessTextStyle(.sectionHeader)
                        .foregroundStyle(VESSColor.text)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.down")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(VESSColor.tertiaryText)
                        .rotationEffect(.degrees(musclesExpanded ? 180 : 0))
                        .accessibilityHidden(true)
                }
                .frame(minHeight: VESSHitTarget.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(.isHeader)
            .accessibilityValue(musclesExpanded ? Text("Expanded") : Text("Collapsed"))
            .accessibilityIdentifier("strength.muscles")

            if musclesExpanded {
                let layout = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: VESSSpacing.md))
                    : AnyLayout(HStackLayout(alignment: .center, spacing: VESSSpacing.lg))
                layout {
                    StrengthMuscleMap(trained: trained)
                        .frame(maxWidth: .infinity)
                    muscleList(trained)
                }
                .transition(.opacity)
            }
        }
        .padding(.horizontal, VESSSpacing.md)
        .padding(.top, VESSSpacing.xs)
        .padding(.bottom, musclesExpanded ? VESSSpacing.md : VESSSpacing.xs)
        .background(VESSColor.card, in: RoundedRectangle(cornerRadius: VESSRadius.large, style: .continuous))
    }

    /// Every group with a dot, in the hue when trained. The map already
    /// tells VoiceOver which, so the list is hidden from it.
    private func muscleList(_ trained: Set<MuscleGroup>) -> some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xs) {
            ForEach(MuscleGroup.allCases.filter { $0 != .fullBody }, id: \.self) { group in
                let isTrained = trained.contains(group) || trained.contains(.fullBody)
                HStack(spacing: VESSSpacing.xs) {
                    // As the figure: softer when only "Full body" trained it.
                    Circle()
                        .fill(trained.contains(group) ? VESSColor.activity
                              : isTrained ? VESSColor.activity.opacity(0.45) : VESSColor.chartTrack)
                        .frame(width: VESSSpacing.xs, height: VESSSpacing.xs)
                    Text(group.title)
                        .vessTextStyle(.bodyM)
                        .foregroundStyle(isTrained ? VESSColor.text : VESSColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityHidden(true)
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

    /// The workout clock and Add exercise, or the rest. One countdown on screen: with the
    /// full rest timer (W02) open, the bar shows the clock. The engine ends
    /// the rest at zero (`AppRootView.endRest`), which swaps the bar back.
    /// The choice is made here, outside the per-second timelines (each
    /// side's clock owns its own), so the swap is one animated change: a
    /// cross-fade in a full-width bar (`VESSMotion.dockSwap`).
    private var dock: some View {
        let rest = showsRest ? nil : engine.rest
        let session = engine.session ?? finishedSession
        // Always full width, so the bar never resizes as the clock ticks.
        return VESSDockedBar {
            ZStack {
                if let rest {
                    StrengthRestBar(rest: rest) { showsRest = true }
                        .transition(dockContentTransition)
                } else if let session {
                    HStack(spacing: VESSSpacing.sm) {
                        StrengthWorkoutClock(start: session.start, style: .timerBar, minimumScaleFactor: 0.6)
                        Spacer(minLength: 0)
                        Button { picker = .add } label: {
                            Label("Add exercise", systemImage: "plus")
                        }
                        .buttonStyle(.vessSecondary)
                        .fixedSize()
                        .accessibilityIdentifier("strength.addExercise")
                    }
                    .transition(dockContentTransition)
                }
            }
        }
        .animation(reduceMotion ? nil : VESSMotion.dockSwap, value: rest != nil)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    /// The clock and the rest swapping in the dock. Reduce Motion: a fade
    /// carried by the transition itself, so the bar's frame (taller for the
    /// rest at accessibility sizes) changes at once instead of sliding.
    private var dockContentTransition: AnyTransition {
        reduceMotion ? .opacity.animation(VESSMotion.reducedCrossfade) : .opacity
    }

    // MARK: Actions

    private func applyPick() {
        guard let (request, exercise) = pendingPick else { return }
        pendingPick = nil
        switch request {
        case .add:
            // Reduce Motion: the first exercise replaces the empty state in
            // one cross-fade; later ones fade on their own (the card's
            // transition) while the list moves at once.
            let reduced = hasExercises ? nil : VESSMotion.reducedCrossfade
            withAnimation(reduceMotion ? reduced : VESSMotion.cardInsert) {
                engine.addExercise(exercise)
            }
        case .replace(let id):
            engine.replaceExercise(id: id, with: exercise)
        }
    }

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

/// W01's Duration tile: the running workout clock, on its own per-second
/// timeline, so a tick redraws only this tile.
private struct StrengthDurationTile: View {
    let start: Date
    let isInline: Bool

    var body: some View {
        TimelineView(.periodic(from: AppClock.now, by: 1)) { _ in
            let elapsed = AppClock.now.timeIntervalSince(start)
            VESSStatTile(title: "Duration", value: Text(verbatim: StrengthDisplay.clock(elapsed)),
                         spokenValue: Text(verbatim: StrengthDisplay.spoken(elapsed)))
                .rolling(Int(elapsed))
                .inline(isInline)
        }
    }
}

/// W01's running workout clock, in the dock. It owns its
/// per-second timeline, so a tick redraws only this text; the digits roll
/// (`vessNumericText`, instant with Reduce Motion).
struct StrengthWorkoutClock: View {
    let start: Date
    let style: VESSTextStyle
    var minimumScaleFactor: CGFloat = 1

    var body: some View {
        TimelineView(.periodic(from: AppClock.now, by: 1)) { _ in
            let elapsed = AppClock.now.timeIntervalSince(start)
            Text(verbatim: StrengthDisplay.clock(elapsed))
                .vessTextStyle(style)
                .foregroundStyle(VESSColor.text)
                .lineLimit(1)
                .minimumScaleFactor(minimumScaleFactor)
                .vessNumericText(value: Int(elapsed))
                .accessibilityLabel(Text("Workout time"))
                .accessibilityValue(Text(verbatim: StrengthDisplay.spoken(elapsed)))
        }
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

import SwiftUI

/// One exercise in W01, as a card: its name, e1RM or Bodyweight pill and
/// menu, the note, the set table and "Add set". Renders the engine's state
/// and calls it; sheets and dialogs for the menu live in `StrengthSessionView`.
struct StrengthExerciseBlock: View {
    let exercise: WorkoutExercise
    /// Its position in the session, for the UI tests' identifiers.
    let position: Int
    let isFirst: Bool
    let isLast: Bool
    let display: StrengthDisplay
    let onReplace: () -> Void
    let onNote: () -> Void
    let onHistory: () -> Void
    let onRemove: () -> Void
    /// A set was checked: the view plays the haptic.
    let onCheck: (StrengthSessionEngine.SetCheck) -> Void

    @Environment(StrengthSessionEngine.self) private var engine
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Shown with its set table or as the summary only. Chosen when the card
    /// first shows (finished exercises summarised), then only by a tap, so
    /// checking the last set never folds the table away under the finger.
    @State private var expandedChoice: Bool?
    /// The card's content width and PREVIOUS's natural width, for `stacksTable`.
    @State private var contentWidth: CGFloat = 0
    @State private var previousHeaderWidth: CGFloat = 0

    /// Rest times offered in the menu, in seconds.
    static let restOptions = [30, 45, 60, 90, 120, 150, 180, 240, 300]

    var body: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xs) {
            head
            summary
            if isExpanded {
                details
                    .transition(reduceMotion
                        ? .opacity.animation(VESSMotion.reducedCrossfade)
                        : .opacity.combined(with: .scale(scale: VESSMotion.cardInsertScale, anchor: .top)))
            }
        }
        .onAppear {
            if expandedChoice == nil { expandedChoice = isExpanded }
            #if DEBUG
            if StrengthDemo.foldsFirstCard, position == 0 { expandedChoice = false }
            #endif
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { contentWidth = $0 }
        .background(alignment: .topLeading) {
            StrengthSetHeader.label("Previous")
                .fixedSize()
                .hidden()
                .accessibilityHidden(true)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { previousHeaderWidth = $0 }
        }
        .padding(.horizontal, VESSSetTable.cardInset)
        .padding(.top, VESSSpacing.md)
        // Expanded, "Add set" brings its own room.
        .padding(.bottom, isExpanded ? VESSSpacing.xxs : VESSSpacing.md)
        .background(VESSColor.card, in: RoundedRectangle(cornerRadius: VESSRadius.large, style: .continuous))
        // A swiped set row slides under the card's edge, not past it; the
        // table folding away stays inside it.
        .clipShape(RoundedRectangle(cornerRadius: VESSRadius.large, style: .continuous))
    }

    private var isExpanded: Bool {
        expandedChoice ?? !(exercise.sets.allSatisfy(\.isDone) && !exercise.sets.isEmpty)
    }

    /// The card's spring morph (its height and the table's fade-in);
    /// Reduce Motion: the table cross-fades and the card resizes at once.
    private func toggleExpanded() {
        let expand = !isExpanded
        if reduceMotion {
            expandedChoice = expand
        } else {
            withAnimation(VESSMotion.spring) { expandedChoice = expand }
        }
    }

    // MARK: Summary

    /// "2 of 3 sets · best 72,5 kg × 9" and the chevron, over one segment
    /// per set. A tap anywhere on it folds or unfolds the card.
    private var summary: some View {
        // Working sets only: warm-ups don't count ("2 of 3 sets").
        let done = exercise.sets.filter { $0.isDone && !$0.isWarmup }.count
        let best = StrengthRules.bestSet(of: exercise, bodyWeightKg: engine.bodyWeightKg).flatMap(display.load)
        return VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
            HStack(spacing: VESSSpacing.xs) {
                summaryText(done: done, best: best)
                Spacer(minLength: 0)
                disclosure
            }
            .contentShape(Rectangle())
            .onTapGesture(perform: toggleExpanded)
            if !exercise.sets.isEmpty {
                VESSSegmentBar(segments: exercise.sets.filter { !$0.isWarmup }.map(\.isDone), hue: VESSColor.activity)
            }
        }
        .padding(.leading, VESSSpacing.xxs)
    }

    private func summaryText(done: Int, best: String?) -> some View {
        Group {
                if let best {
                    Text("\(done) of \(workingCount) sets · best \(best)",
                         comment: "W01: an exercise card's summary: sets done of all, and the best done set, such as 2 of 3 sets · best 72,5 kg × 9.")
                } else {
                    Text("\(done) of \(workingCount) sets")
                }
            }
        .vessTextStyle(.bodyS)
        .foregroundStyle(VESSColor.secondaryText)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var workingCount: Int { exercise.sets.filter { !$0.isWarmup }.count }

    // MARK: Details

    /// The note, the set table and "Add set": what folds away.
    private var details: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xs) {
            if let note = exercise.note {
                Text(verbatim: note)
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if showsWarmUpCard {
                warmUpCard
            }
            VStack(spacing: 0) {
                StrengthSetHeader(display: display, stacks: stacksTable)
                ForEach(Array(exercise.sets.enumerated()), id: \.element.id) { offset, set in
                    StrengthSetRow(
                        set: set,
                        exercise: exercise,
                        number: workingNumber(of: offset),
                        identifier: "strength.set.\(position).\(offset)",
                        display: display,
                        previous: engine.previous(setID: set.id, exerciseID: exercise.id),
                        isNewBest: engine.isNewBest(setID: set.id, exerciseID: exercise.id),
                        stacks: stacksTable,
                        onCheck: onCheck
                    )
                }
            }
            Button {
                engine.addSet(exerciseID: exercise.id)
            } label: {
                Label("Add set", systemImage: "plus")
                    .labelStyle(AddSetLabelStyle())
            }
            .buttonStyle(.vessQuiet)
            .frame(maxWidth: .infinity)
            .accessibilityLabel(Text("Add set to \(exercise.exerciseName)"))
            .accessibilityIdentifier("strength.addSet.\(position)")
        }
    }

    // MARK: Warm-up

    /// Offered for a weighted exercise with a working weight to build
    /// toward, until it has warm-ups or a done working set.
    private var showsWarmUpCard: Bool {
        !exercise.sets.contains { $0.isDone && !$0.isWarmup } && engine.warmUpWorkingWeight(exerciseID: exercise.id, unit: display.unit) != nil
    }

    /// "Warm-up sets", what they are, and "Add warm-up sets": two lighter
    /// sets before the working ones (`StrengthRules.warmUpSets`).
    private var warmUpCard: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xs) {
            Text("Warm-up sets")
                .vessTextStyle(.bodyMStrong)
                .foregroundStyle(VESSColor.text)
            Text("Two lighter sets first: about half your working weight for 8 reps, then about \(StrengthRules.warmUpSteps[1].share.formatted(.percent)) for 5. They don't count in volume or bests.",
                 comment: "W01 warm-up card. The percentage is the second warm-up's share of the working weight, such as 70 %.")
                .vessTextStyle(.bodyS)
                .foregroundStyle(VESSColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            VESSCapsuleButton(title: "Add warm-up sets", size: .small) {
                if reduceMotion {
                    engine.addWarmUpSets(exerciseID: exercise.id, unit: display.unit)
                } else {
                    withAnimation(VESSMotion.spring) { engine.addWarmUpSets(exerciseID: exercise.id, unit: display.unit) }
                }
            }
            .padding(.top, VESSSpacing.xxs)
            .accessibilityIdentifier("strength.warmUp.\(position)")
        }
        .padding(VESSSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(VESSColor.fill, in: RoundedRectangle(cornerRadius: VESSRadius.thumbnail, style: .continuous))
        .padding(.vertical, VESSSpacing.xxs)
    }

    /// The set table in two lines per set, as at accessibility sizes: also
    /// from the size where PREVIOUS, tightened and shrunk as far as it may,
    /// no longer fits the column the other columns leave it.
    private var stacksTable: Bool {
        guard !dynamicTypeSize.isAccessibilitySize else { return true }
        guard contentWidth > 0 else { return false }
        let room = contentWidth - VESSSetTable.fixedColumnsWidth
        return previousHeaderWidth * VESSSetTable.headerMinimumScale > room
    }

    // MARK: Head

    @ViewBuilder
    private var head: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                name
                HStack(spacing: VESSSpacing.xs) {
                    pill
                    Spacer(minLength: 0)
                    menu
                }
            }
        } else {
            HStack(spacing: VESSSpacing.xs) {
                name
                Spacer(minLength: VESSSpacing.xs)
                pill
                menu
            }
            .padding(.leading, VESSSpacing.xxs)
        }
    }

    // A tap on the name folds the card too; VoiceOver uses the chevron.
    private var name: some View {
        Text(verbatim: exercise.exerciseName)
            .vessTextStyle(.titleL)
            .foregroundStyle(VESSColor.text)
            .fixedSize(horizontal: false, vertical: true)
            .contentShape(Rectangle())
            .onTapGesture(perform: toggleExpanded)
            .accessibilityAddTraits(.isHeader)
    }

    /// Shows or hides the set table; points down when folded.
    private var disclosure: some View {
        Button(action: toggleExpanded) {
            Image(systemName: "chevron.down")
                .font(.body.weight(.semibold))
                .foregroundStyle(VESSColor.secondaryText)
                .rotationEffect(.degrees(isExpanded ? 180 : 0))
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .frame(minWidth: VESSHitTarget.minimum, minHeight: VESSHitTarget.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isExpanded
            ? Text("Hide sets of \(exercise.exerciseName)")
            : Text("Show sets of \(exercise.exerciseName)"))
        .accessibilityIdentifier("strength.toggle.\(position)")
    }

    @ViewBuilder
    private var pill: some View {
        if let best = engine.historyBest(exerciseId: exercise.exerciseId) {
            VESSPill(text: Text("e1RM \(display.estimate(best))"))
                .accessibilityLabel(Text("Best estimated one-rep max, \(display.estimate(best))"))
        } else if exercise.isBodyweight {
            VESSPill(text: Text("Bodyweight"))
        }
    }

    private var menu: some View {
        Menu {
            Button("Replace", systemImage: "arrow.triangle.2.circlepath", action: onReplace)
            Button("Move up", systemImage: "arrow.up") { engine.moveExercise(id: exercise.id, by: -1) }
                .disabled(isFirst)
            Button("Move down", systemImage: "arrow.down") { engine.moveExercise(id: exercise.id, by: 1) }
                .disabled(isLast)
            Picker(selection: Binding(
                get: { exercise.restSeconds },
                set: { engine.setRest(seconds: $0, exerciseID: exercise.id) }
            )) {
                ForEach(restOptions, id: \.self) { seconds in
                    Text(verbatim: StrengthDisplay.clock(TimeInterval(seconds))).tag(seconds)
                }
            } label: {
                Label("Rest time", systemImage: "timer")
            }
            .pickerStyle(.menu)
            Button("History", systemImage: "chart.line.uptrend.xyaxis", action: onHistory)
                .accessibilityIdentifier("strength.menu.history")
            Button(exercise.note == nil ? "Add note" : "Edit note", systemImage: "note.text", action: onNote)
            Divider()
            Button("Remove", systemImage: "trash", role: .destructive, action: onRemove)
        } label: {
            Image(systemName: "ellipsis")
                .font(.body.weight(.semibold))
                .foregroundStyle(VESSColor.secondaryText)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .frame(minWidth: VESSHitTarget.minimum, minHeight: VESSHitTarget.minimum)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(Text("More for \(exercise.exerciseName)"))
        .accessibilityIdentifier("strength.menu.\(position)")
    }

    /// The menu's rest times, with the current one if it isn't a preset.
    private var restOptions: [Int] {
        Self.restOptions.contains(exercise.restSeconds)
            ? Self.restOptions
            : (Self.restOptions + [exercise.restSeconds]).sorted()
    }

    /// Working sets are numbered 1, 2, 3…; warm-ups show "W" and don't count.
    private func workingNumber(of offset: Int) -> Int? {
        guard !exercise.sets[offset].isWarmup else { return nil }
        return exercise.sets[...offset].filter { !$0.isWarmup }.count
    }
}

/// "+ Add set": the plus inline with the words, in the link accent.
private struct AddSetLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: VESSSpacing.xxs) {
            configuration.icon
            configuration.title
        }
    }
}

// MARK: - Set table

/// SET · PREVIOUS · KG · REPS, in tracked caps over the columns.
private struct StrengthSetHeader: View {
    let display: StrengthDisplay
    /// Two lines per set (`StrengthExerciseBlock.stacksTable`): no SET or PREVIOUS column.
    let stacks: Bool

    var body: some View {
        Group {
            if stacks {
                HStack(spacing: VESSSpacing.xs) {
                    Self.label(display.unitTitle).frame(maxWidth: .infinity)
                    Self.label("Reps").frame(maxWidth: .infinity)
                    Color.clear.frame(width: VESSHitTarget.minimum, height: 0)
                }
            } else {
                HStack(spacing: 0) {
                    Self.label("Set").frame(width: VESSSetTable.setColumn, alignment: .leading)
                    Self.label("Previous")
                        .padding(.leading, VESSSpacing.sm)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Self.label(display.unitTitle).frame(width: VESSSetTable.weightColumn)
                        .padding(.trailing, VESSSpacing.xs)
                    Self.label("Reps").frame(width: VESSSetTable.repsColumn)
                    Color.clear.frame(width: VESSHitTarget.minimum, height: 0)
                        .padding(.leading, VESSSpacing.xxs)
                }
            }
        }
        .padding(.horizontal, VESSSpacing.xxs)
        .padding(.top, VESSSpacing.xxs)
        .accessibilityHidden(true)
    }

    /// Tightens, then shrinks to `headerMinimumScale`; past that the table stacks.
    static func label(_ title: LocalizedStringResource) -> some View {
        Text(title)
            .vessTextStyle(.labelCapsS)
            .foregroundStyle(VESSColor.tertiaryText)
            .lineLimit(1)
            .allowsTightening(true)
            .minimumScaleFactor(VESSSetTable.headerMinimumScale)
    }
}

/// One set: number (or W) in an outlined circle, Previous, outlined weight and reps
/// fields and ✓. Done sets drop the outlines and sit on a green tint; a new best gets its pill underneath. Swipe left to
/// delete, long-press to toggle warm-up.
private struct StrengthSetRow: View {
    let set: SetEntry
    let exercise: WorkoutExercise
    /// `nil` for a warm-up.
    let number: Int?
    let identifier: String
    let display: StrengthDisplay
    let previous: SetEntry?
    let isNewBest: Bool
    /// Two lines: the number and Previous, then the fields and ✓.
    let stacks: Bool
    let onCheck: (StrengthSessionEngine.SetCheck) -> Void

    @Environment(StrengthSessionEngine.self) private var engine
    @Environment(FoodLogUndo.self) private var undo
    @Environment(\.vessHaptics) private var haptics
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
            // On the card's colour, symbol only: the row is too short for a
            // full "Delete" under the button; VoiceOver reads "Delete set".
            VESSSwipeActions(background: VESSColor.card, actions: [.delete("Delete set", action: delete)],
                             combinesForAccessibility: false, showsCaptions: false) {
                row
                    .background {
                        RoundedRectangle(cornerRadius: VESSRadius.thumbnail, style: .continuous)
                            .fill(set.isDone ? VESSColor.tintOptimal : Color.clear)
                    }
                    .animation(reduceMotion ? nil : VESSMotion.selection, value: set.isDone)
                    // Two done rows read as two tints, as in Figma.
                    .padding(.vertical, VESSSpacing.xxs / 2)
                    .onLongPressGesture { engine.toggleWarmup(setID: set.id, exerciseID: exercise.id) }
            }
            if isNewBest, let estimate = StrengthRules.estimatedOneRepMax(set, bodyWeightKg: engine.bodyWeightKg).map(display.estimate) {
                let weight = set.weightKg.map(display.weightWithUnit) ?? String(localized: "BW", comment: "Bodyweight, in the strength set table. Keep it two or three letters.")
                VESSPill(text: Text("New best · \(weight) × \(set.reps) · e1RM \(estimate)"), tone: .positive)
                    .padding(.bottom, VESSSpacing.xxs)
                    .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : VESSMotion.selection, value: isNewBest)
    }

    // MARK: Layout

    @ViewBuilder
    private var row: some View {
        if stacks {
            VStack(alignment: .leading, spacing: VESSSpacing.xs) {
                HStack(alignment: .firstTextBaseline, spacing: VESSSpacing.sm) {
                    setCell
                    previousCell
                }
                HStack(spacing: VESSSpacing.xs) {
                    weightField.frame(maxWidth: .infinity)
                    repsField.frame(maxWidth: .infinity)
                    checkButton
                }
            }
            .padding(VESSSpacing.xs)
        } else {
            HStack(spacing: 0) {
                setCell.frame(width: VESSSetTable.setColumn, alignment: .leading)
                previousCell
                    .padding(.leading, VESSSpacing.sm)
                    .frame(maxWidth: .infinity, alignment: .leading)
                weightField.frame(width: VESSSetTable.weightColumn)
                    .padding(.trailing, VESSSpacing.xs)
                repsField.frame(width: VESSSetTable.repsColumn)
                checkButton.padding(.leading, VESSSpacing.xxs)
            }
            .padding(.horizontal, VESSSpacing.xxs)
            .frame(minHeight: VESSSetTable.rowHeight)
        }
    }

    // MARK: Cells

    private var setName: Text {
        number.map { Text("Set \($0)") } ?? Text("Warm-up set")
    }

    private var setCell: some View {
        Text(verbatim: number.map { "\($0)" } ?? String(localized: "W", comment: "A warm-up set in the strength set table. One letter."))
            .vessTextStyle(.numberS)
            .foregroundStyle(isNewBest ? VESSColor.statusOptimalText : (number == nil ? VESSColor.secondaryText : VESSColor.text))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(width: VESSSetTable.setBadge, height: VESSSetTable.setBadge)
            .overlay { if !set.isDone { Circle().strokeBorder(VESSColor.divider, lineWidth: VESSSize.hairline) } }
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(setName)
            .accessibilityValue(previous.map { Text("Previous \(display.previous($0))") } ?? Text("No previous set"))
            .accessibilityHint(Text("Swipe up or down for actions."))
            .accessibilityAction(named: Text(number == nil ? "Mark as working set" : "Mark as warm-up")) {
                engine.toggleWarmup(setID: set.id, exerciseID: exercise.id)
            }
            .accessibilityAction(named: Text("Delete set"), delete)
    }

    /// Deletes at once and offers Undo, as deleting food does.
    private func delete() {
        let exerciseID = exercise.id
        guard let removed = engine.deleteSet(id: set.id, exerciseID: exerciseID) else { return }
        haptics.play(.warning)
        let message = number.map { Text("Deleted set \($0)") } ?? Text("Deleted warm-up set")
        undo.showDeleted(message) { [engine] _ in
            engine.restoreSet(removed, exerciseID: exerciseID)
        }
    }

    private var previousCell: some View {
        Text(verbatim: previous.map(display.previous) ?? "–")
            .vessTextStyle(.bodyS)
            .foregroundStyle(VESSColor.tertiaryText)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .accessibilityHidden(true)
    }

    private var weightField: some View {
        StrengthNumberField(
            value: set.weightKg.map(display.weight) ?? "",
            placeholder: exercise.isBodyweight ? String(localized: "BW") : "–",
            placeholderIsValue: exercise.isBodyweight,
            isDecimal: true,
            isDone: set.isDone,
            label: Text("\(setName), \(Text(display.unitTitle))"),
            identifier: "\(identifier).kg"
        ) { text in
            engine.setWeight(display.kilograms(fromTyped: text), setID: set.id, exerciseID: exercise.id)
        }
    }

    private var repsField: some View {
        StrengthNumberField(
            value: set.reps > 0 ? "\(set.reps)" : "",
            placeholder: "–",
            placeholderIsValue: false,
            isDecimal: false,
            isDone: set.isDone,
            label: Text("\(setName), reps"),
            identifier: "\(identifier).reps"
        ) { text in
            engine.setReps(Int(text.trimmingCharacters(in: .whitespaces)) ?? 0, setID: set.id, exerciseID: exercise.id)
        }
    }

    private var checkButton: some View {
        Button {
            if let result = engine.toggleDone(setID: set.id, exerciseID: exercise.id) { onCheck(result) }
        } label: {
            Image(systemName: "checkmark")
                .font(.body.weight(.semibold))
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .foregroundStyle(set.isDone ? VESSColor.onAccent : VESSColor.tertiaryText)
                .frame(width: VESSSetTable.checkSize, height: VESSSetTable.checkSize)
                // Open: outlined like the fields beside it; done: the fill
                // springs out from the centre (Reduce Motion: fades in).
                .background {
                    Circle()
                        .fill(VESSColor.statusOptimal)
                        .scaleEffect(set.isDone || reduceMotion ? 1 : VESSMotion.checkFillScale)
                        .opacity(set.isDone ? 1 : 0)
                }
                .overlay { if !set.isDone { Circle().strokeBorder(VESSColor.divider, lineWidth: VESSSize.hairline) } }
                .animation(reduceMotion ? VESSMotion.reducedCrossfade : VESSMotion.checkFill, value: set.isDone)
                .frame(width: VESSHitTarget.minimum, height: VESSHitTarget.minimum)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("\(setName) done"))
        .accessibilityAddTraits(set.isDone ? .isSelected : [])
        .accessibilityIdentifier("\(identifier).check")
    }
}

/// A weight or reps box. Shows the engine's value; while focused it keeps
/// what is typed (so "72," isn't rewritten to "72") and sends each change.
private struct StrengthNumberField: View {
    /// The engine's value, formatted; empty when there is none.
    let value: String
    let placeholder: String
    /// "BW" reads as a value, "–" as an empty box.
    let placeholderIsValue: Bool
    let isDecimal: Bool
    let isDone: Bool
    let label: Text
    let identifier: String
    let commit: (String) -> Void

    @State private var text = ""
    @FocusState private var isFocused: Bool
    @ScaledMetric(relativeTo: .title3) private var height = VESSSetTable.fieldHeight

    var body: some View {
        let shape = Capsule()

        TextField(text: $text, prompt: Text(verbatim: "")) { label }
            .keyboardType(isDecimal ? .decimalPad : .numberPad)
            .focused($isFocused)
            .multilineTextAlignment(.center)
            .vessTextStyle(.numberRow)
            .foregroundStyle(VESSColor.text)
            .background {
                if text.isEmpty {
                    Text(verbatim: placeholder)
                        .vessTextStyle(.numberRow)
                        .foregroundStyle(placeholderIsValue ? VESSColor.text : VESSColor.tertiaryText)
                        .lineLimit(1)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, VESSSpacing.xxs)
            .frame(maxWidth: .infinity, minHeight: height)
            // Open: a hairline outline, no fill; done: neither (the row's
            // tint is the state); focused: the stronger outline.
            .overlay {
                if isFocused {
                    shape.strokeBorder(VESSColor.borderStrong, lineWidth: VESSSize.hairline)
                } else if !isDone {
                    shape.strokeBorder(VESSColor.divider, lineWidth: VESSSize.hairline)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { isFocused = true }
            .accessibilityValue(text.isEmpty ? Text(verbatim: placeholderIsValue ? placeholder : "") : Text(verbatim: text))
            .accessibilityIdentifier(identifier)
            .onChange(of: value, initial: true) { _, new in
                if !isFocused { text = new }
            }
            .onChange(of: text) { _, new in
                if isFocused, new != value { commit(new) }
            }
            .onChange(of: isFocused) { _, focused in
                // Leaving the box shows the value as stored ("72,50" → "72,5").
                if !focused { text = value }
            }
    }
}

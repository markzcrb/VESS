import SwiftUI

/// Finish (W01): the session just saved (`StrengthSessionEngine.finish()`),
/// in numbers. The name and date, the duration, two tiles, the exercises
/// with their best sets (new bests tagged) and the energy estimate. It takes W01's place; Done closes it,
/// Share makes the card, the trash deletes the saved session. Duration and
/// start can be corrected (`StrengthTimeSheet`); the saved session changes with them.
struct StrengthSummarySheet: View {
    @State private var summary: WorkoutSummary
    let display: StrengthDisplay

    @Environment(LocalStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var showShare = false
    @State private var confirmsDelete = false
    @State private var showInfo = false
    /// How we count explains Resting and Active only when the summary shows them.
    @State private var infoShowsSplit = false
    @State private var deleteFailed = false
    @State private var editsTime: StrengthTimeSheet.Field?
    @State private var timeSaveFailed = false

    init(summary: WorkoutSummary, display: StrengthDisplay) {
        _summary = State(initialValue: summary)
        self.display = display
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: VESSSpacing.section) {
                    StrengthSummaryHeaderCard(summary: summary, display: display) { editsTime = $0 }

                    if !summary.exercises.isEmpty {
                        VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
                            VESSSectionHeader(title: "Exercises")
                            VESSRowGroup {
                                ForEach(summary.exercises, id: \.exerciseId) { line in
                                    VESSListRow(title: Text(verbatim: line.name), subtitle: exerciseDetail(line),
                                                value: line.bestSet.flatMap(display.load).map { Text(verbatim: $0) },
                                                showsChevron: false) {
                                        if line.isNewBest {
                                            VESSTag(text: Text("New best"), tone: .positive)
                                        }
                                    }
                                }
                            }
                        }
                        // Each exercise its own card, on the sheet's card surface.
                        .vessRowStyle(.cards, onCardSurface: true)
                        .accessibilityIdentifier("strength.summary.exercises")
                    }

                    if let split = StrengthActivity.energySplit(duration: summary.duration, profile: store.profile, now: AppClock.now) {
                        StrengthSummaryEnergySection(split: split) {
                            infoShowsSplit = split.resting != nil
                            showInfo = true
                        }
                    }

                    // Step 4: "Save as template" goes here, above Done.
                }
                // The page's headers in sentence case, with its card rows.
                .vessSentenceCaseHeaders()
                .padding(.horizontal, VESSSpacing.screenInset)
                .padding(.top, VESSSpacing.md)
                .padding(.bottom, VESSSpacing.huge)
            }
            #if DEBUG
            // Captures: `-strengthSessionScroll 1` opens it at the energy.
            .defaultScrollAnchor(StrengthDemo.sessionScrollAnchor, for: .initialOffset)
            #endif
            .background(VESSColor.card)
            .vessBottomAction {
                Button("Done") { dismiss() }
                .buttonStyle(.vessPrimary)
                .accessibilityIdentifier("strength.summary.done")
            }
            // Delete and Share apart, one each side of the title.
            .vessSheetHeader("Workout", leading: .action(AnyView(deleteButton)), trailing: AnyView(shareButton))
        }
        .sheet(isPresented: $showShare) {
            StrengthShareSheet(content: ShareCardContent(summary: summary, unit: display.unit))
        }
        .sheet(isPresented: $showInfo) { StrengthSummaryInfoSheet(showsSplit: infoShowsSplit) }
        .sheet(item: $editsTime) { field in
            StrengthTimeSheet(field: field, start: editStart, duration: summary.duration, onSave: saveTimes)
        }
        .vessErrorAlert(isPresented: $timeSaveFailed)
        #if DEBUG
        .onAppear { if StrengthDemo.editsTime { editsTime = .start } }
        .onAppear {
            if StrengthDemo.opensInfo {
                infoShowsSplit = StrengthActivity.energySplit(duration: summary.duration, profile: store.profile,
                                                              now: AppClock.now)?.resting != nil
                showInfo = true
            }
        }
        #endif
        .vessConfirmSheet(
            isPresented: $confirmsDelete,
            systemImage: "trash",
            title: "Delete this workout?",
            message: "It's removed from Activity and your history on this iPhone.",
            confirmTitle: "Delete",
            cancelTitle: "Keep",
            role: .destructive,
            confirmIdentifier: "strength.summary.delete.confirm",
            cancelIdentifier: "strength.summary.delete.cancel",
            action: delete
        )
        .vessErrorAlert(isPresented: $deleteFailed, retry: delete)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(VESSRadius.sheet)
    }

    private var deleteButton: some View {
        VESSIconButton(systemImage: "trash", label: "Delete workout") { confirmsDelete = true }
            .accessibilityIdentifier("strength.summary.delete")
    }

    private var shareButton: some View {
        VESSSheetHeaderAction(title: "Share") { showShare = true }
            .accessibilityIdentifier("strength.summary.share")
    }

    /// Deletes the saved session, then closes; on failure it stays, with the error.
    private func delete() {
        do {
            try store.deleteWorkoutSession(id: summary.sessionId)
            dismiss()
        } catch {
            deleteFailed = true
        }
    }

    /// The start the time sheet opens with; in DEBUG captures with
    /// `-strengthTimeEditDemo`, 10 minutes ago, so it shows its message.
    private var editStart: Date {
        #if DEBUG
        if StrengthDemo.editsTime { return AppClock.now.addingTimeInterval(-10 * 60) }
        #endif
        return summary.date
    }

    /// Saves the edited start and end on the finished session (the sheet
    /// has checked them), then shows them; on failure the summary keeps its
    /// times and says so.
    private func saveTimes(start: Date, duration: TimeInterval) {
        guard var session = store.workoutSession(id: summary.sessionId), session.end != nil else {
            timeSaveFailed = true
            return
        }
        session.start = start
        session.end = start.addingTimeInterval(duration)
        do {
            try store.save(session)
            summary = summary.retimed(start: start, duration: duration)
        } catch {
            timeSaveFailed = true
        }
    }

    /// "3 sets", and for a new best its estimate: "3 sets · e1RM 94 kg".
    /// The best set itself sits right of the row.
    private func exerciseDetail(_ line: WorkoutSummary.ExerciseLine) -> Text {
        let sets = Text("\(line.setCount) sets")
        guard line.isNewBest, let estimate = line.bestEstimatedOneRepMax else { return sets }
        return Text("\(sets) · e1RM \(display.estimate(estimate))",
                    comment: "Workout summary: an exercise's done sets and its new best estimated one-rep max, such as 3 sets · e1RM 94 kg.")
    }
}

// MARK: - Header card

/// "Strength workout" (or the session's own name, such as "Upper body"),
/// the day "Thursday, 10 Dec", and four tiles: duration and start (each
/// with a pencil, to correct it), volume and sets. Two by two; one column
/// at accessibility sizes.
private struct StrengthSummaryHeaderCard: View {
    let summary: WorkoutSummary
    let display: StrengthDisplay
    let onEdit: (StrengthTimeSheet.Field) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.lg) {
                VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                    title
                        .vessTextStyle(.titleL)
                        .foregroundStyle(VESSColor.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Text(verbatim: summary.date.formatted(.dateTime.weekday(.wide).day().month(.abbreviated)))
                        .vessTextStyle(.bodyS)
                        .foregroundStyle(VESSColor.secondaryText)
                }
                .accessibilityElement(children: .combine)

                Grid(alignment: .topLeading, horizontalSpacing: VESSSpacing.xs, verticalSpacing: VESSSpacing.xs) {
                    if dynamicTypeSize.isAccessibilitySize {
                        ForEach(tiles) { tile in GridRow { tile } }
                    } else {
                        GridRow { tiles[0]; tiles[1] }
                        GridRow { tiles[2]; tiles[3] }
                    }
                }
        }
    }

    /// A session started without a name is called "Strength": it reads
    /// "Strength workout" here rather than "Strength" twice.
    private var title: Text {
        summary.title == String(localized: "Strength", comment: "The title of a new strength workout.")
            ? Text("Strength workout", comment: "Workout summary: the title of a session started without a name.")
            : Text(verbatim: summary.title)
    }

    private var tiles: [StrengthSummaryTile] {
        [
            StrengthSummaryTile(id: "duration", label: "Duration", value: StrengthDisplay.duration(summary.duration)) { onEdit(.duration) },
            StrengthSummaryTile(id: "start", label: "Start", value: VESSFormat.time(summary.date)) { onEdit(.start) },
            summary.isBodyweightOnlyWithoutWeight
                ? StrengthSummaryTile(id: "volume", label: "Volume", value: "—", caption: "Bodyweight")
                : StrengthSummaryTile(id: "volume", label: "Volume", value: display.volume(summary.totalVolumeKg)),
            StrengthSummaryTile(id: "sets", label: "Sets",
                                value: String(localized: "\(summary.setCount) of \(summary.totalSetCount)",
                                              comment: "Workout summary: done working sets of all working sets, such as 7 of 9.")),
        ]
    }
}

/// One of the tiles: its own card, a caps label over a large rounded
/// value (as W01's tiles and hero clock). With `onEdit`, the whole tile is
/// a button with a pencil beside the label.
private struct StrengthSummaryTile: View, Identifiable {
    let id: String
    let label: LocalizedStringResource
    let value: String
    var caption: LocalizedStringResource?
    var onEdit: (() -> Void)?

    var body: some View {
        if let onEdit {
            Button(action: onEdit) { tile }
                .buttonStyle(.plain)
                .accessibilityHint(Text("Opens a picker to correct it."))
        } else {
            tile
        }
    }

    private var tile: some View {
        VESSCard(padding: VESSSpacing.md) {
            VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                HStack(spacing: VESSSpacing.xxs) {
                    Text(label)
                        .vessTextStyle(.labelCaps)
                        .foregroundStyle(VESSColor.secondaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    if onEdit != nil {
                        Spacer(minLength: 0)
                        Image(systemName: "pencil")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(VESSColor.tertiaryText)
                            .accessibilityHidden(true)
                    }
                }
                Text(verbatim: value)
                    .vessTextStyle(.statValue)
                    .foregroundStyle(VESSColor.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if let caption {
                    Text(caption)
                        .vessTextStyle(.caption)
                        .foregroundStyle(VESSColor.secondaryText)
                }
            }
        }
        // The caption ("Bodyweight") instead of a spoken dash.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityValue(caption.map { Text($0) } ?? Text(verbatim: value))
        .accessibilityIdentifier("strength.summary.\(id)")
    }
}

// MARK: - Energy

/// The "Energy" header over one card: Active, Resting ("Your body burns
/// this at rest anyway") and the workout total, each "≈" and an estimate,
/// from the same estimate as Activity; "How we count" under it. Without
/// a split (no age or height, under 18), only the workout total, with a
/// note when the profile lacks age or height. Only
/// with a body weight. Display only.
private struct StrengthSummaryEnergySection: View {
    let split: StrengthActivity.EnergySplit
    let showInfo: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
            // Inset like "Exercises" above it, which sits over card rows.
            VESSSectionHeader(title: "Energy")
                .padding(.horizontal, VESSRowCard.headerInset)
            VESSCard {
                VStack(alignment: .leading, spacing: VESSSpacing.md) {
                    if let resting = split.resting {
                        row(title: "Active", note: Text("Estimate"), kilocalories: split.shown, id: "active")
                        row(title: "Resting", note: Text("Estimate. Your body burns this at rest anyway."),
                            kilocalories: resting, id: "resting", isResting: true)
                        VESSHairline()
                        row(title: "Workout total", note: nil, kilocalories: split.total, id: "total")
                    } else {
                        // No split: the whole estimate, never called Active.
                        row(title: "Workout total", note: Text("Estimate"), kilocalories: split.shown, id: "total")
                        if split.missesProfile {
                            Text("Resting energy isn't split out without your age and height in your profile.")
                                .vessTextStyle(.bodyS)
                                .foregroundStyle(VESSColor.secondaryText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityIdentifier("strength.summary.energy")
            VESSCapsuleButton(title: "How we count", action: showInfo)
                .padding(.top, VESSSpacing.md)
                .accessibilityIdentifier("strength.summary.energy.info")
        }
    }

    /// "Active" on the left and "≈ 326 kcal" on the right (stacked when
    /// they don't fit), its note under them; one VoiceOver element.
    /// `isResting`: VoiceOver also says it's burnt at rest anyway, as the note does.
    private func row(title: LocalizedStringResource, note: Text?, kilocalories: Double, id: String,
                     isResting: Bool = false) -> some View {
        let value = VESSFormat.calories(kilocalories)
        return VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: VESSSpacing.sm) {
                    titleText(title)
                    Spacer(minLength: 0)
                    amount(value)
                }
                VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                    titleText(title)
                    amount(value)
                }
            }
            if let note {
                note
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
        .accessibilityValue(isResting
            ? Text("About \(value) kilocalories, an estimate. Your body burns this at rest anyway.",
                   comment: "VoiceOver: the workout summary's resting energy, such as About 64 kilocalories, an estimate. Your body burns this at rest anyway.")
            : Text("About \(value) kilocalories, an estimate",
                   comment: "VoiceOver, workout summary: an energy row's spoken value, capitalised because it starts its own sentence, such as About 310 kilocalories, an estimate. Not Activity's lowercase key."))
        .accessibilityIdentifier("strength.summary.energy.\(id)")
    }

    private func titleText(_ title: LocalizedStringResource) -> some View {
        Text(title)
            .vessTextStyle(.bodyMStrong)
            .foregroundStyle(VESSColor.text)
    }

    private func amount(_ value: String) -> some View {
        Text(verbatim: "≈\u{00A0}\(value)\u{00A0}" + String(localized: "kcal"))
            .vessTextStyle(.numberRow)
            .foregroundStyle(VESSColor.text)
            .lineLimit(1)
    }
}

/// What the energy number is, and isn't. The standard sheet header (✕ and
/// the caps title), sized to its text.
private struct StrengthSummaryInfoSheet: View {
    /// The summary shows Resting and Active (else one workout total).
    let showsSplit: Bool

    @Environment(\.dismiss) private var dismiss
    @State private var textHeight: CGFloat = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                explanation
                    .vessTextStyle(.bodyM)
                    .foregroundStyle(VESSColor.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, VESSSpacing.screenInset)
                    .padding(.top, VESSSpacing.xs)
                    .padding(.bottom, VESSSpacing.xl)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { textHeight = $0 }
            }
            .background(VESSColor.card)
            .vessSheetHeader("How we count", leading: .close { dismiss() })
        }
        // As tall as the text (up to large); medium until it's measured.
        .presentationDetents(textHeight > 0 ? [.height(textHeight + VESSSheetHeader.height)] : [.medium])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(VESSRadius.sheet)
    }

    /// Whole sentences: the Resting and Active part only with the split.
    private var explanation: Text {
        let hours = StrengthActivity.maxMinutes / 60
        return showsSplit
            ? Text("An estimate from your workout's length, a typical value for resistance training (MET \(met)) and your body weight. The rate is lighter than for a workout you enter, because a logged session's time includes rests between sets, so it can read lower for the same length. It's a general average, not a measurement. A workout counts for at most ^[\(hours) hour](inflect: true). Resting is what your body would burn in that time anyway, from your age, height, weight and sex (or a midpoint if you haven't set it). Active is the rest. Workout energy doesn't change your daily energy target.",
                   comment: "Workout summary › How we count, when the summary shows Resting and Active. The MET is a number such as 3.5; the hours are 4.")
            : Text("An estimate from your workout's length, a typical value for resistance training (MET \(met)) and your body weight. The rate is lighter than for a workout you enter, because a logged session's time includes rests between sets, so it can read lower for the same length. It's a general average, not a measurement. A workout counts for at most ^[\(hours) hour](inflect: true). Workout energy doesn't change your daily energy target.",
                   comment: "Workout summary › How we count, when the summary shows one workout total (no Resting and Active). The MET is a number such as 3.5; the hours are 4.")
    }

    /// "3.5": the MET the estimate uses, from the same rule.
    private var met: String {
        VESSFormat.number(StrengthActivity.met, fractionLength: 1...1)
    }
}

#if DEBUG
#Preview("Summary") {
    let bench = SetEntry(index: 1, weightKg: 72.5, reps: 9, isDone: true)
    Color.clear
        .sheet(isPresented: .constant(true)) {
            StrengthSummarySheet(
                summary: WorkoutSummary(sessionId: UUID(), title: "Upper body", date: .now, duration: 52 * 60, totalVolumeKg: 1_812.5,
                                        setCount: 7, totalSetCount: 9,
                                        exercises: [.init(exerciseId: "bench-press", name: "Bench press", setCount: 3, bestSet: bench,
                                                          bestEstimatedOneRepMax: 94.25, isNewBest: true)]),
                display: StrengthDisplay(unit: nil)
            )
            .previewEnvironment(LocalStore.preview())
        }
        .preferredColorScheme(.dark)
}

#Preview("Summary, Light") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            StrengthSummarySheet(
                summary: WorkoutSummary(sessionId: UUID(), title: "Lower body", date: .now, duration: 20, totalVolumeKg: 0,
                                        setCount: 1, totalSetCount: 4,
                                        exercises: [.init(exerciseId: "pull-up", name: "Pull-up", setCount: 1,
                                                          bestSet: SetEntry(index: 0, reps: 8, isDone: true),
                                                          bestEstimatedOneRepMax: nil, isNewBest: false)]),
                display: StrengthDisplay(unit: .pounds)
            )
            .previewEnvironment(LocalStore.preview())
        }
        .preferredColorScheme(.light)
}
#endif

import SwiftUI

/// Finish (W01): the session just saved (`StrengthSessionEngine.finish()`),
/// in numbers. A header card with the name and four tiles, the exercises,
/// new bests and the energy estimate. It takes W01's place; Done closes it,
/// Share makes the card, the trash deletes the saved session.
struct StrengthSummarySheet: View {
    let summary: WorkoutSummary
    let display: StrengthDisplay

    @Environment(LocalStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var showShare = false
    @State private var confirmsDelete = false
    @State private var showInfo = false
    @State private var deleteFailed = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: VESSSpacing.section) {
                    StrengthSummaryHeaderCard(summary: summary, display: display)

                    if !summary.exercises.isEmpty {
                        VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                            VESSSectionHeader(title: "Exercises")
                            VESSRowGroup {
                                ForEach(summary.exercises, id: \.exerciseId) { line in
                                    VESSListRow(title: Text(verbatim: line.name), subtitle: exerciseDetail(line), showsChevron: false)
                                }
                            }
                            .vessHairlineBottom()
                        }
                        .accessibilityIdentifier("strength.summary.exercises")
                    }

                    if !summary.newBests.isEmpty {
                        VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                            VESSSectionHeader(title: "New bests")
                            VESSRowGroup {
                                ForEach(summary.newBests, id: \.exerciseId) { line in
                                    VESSListRow(title: Text(verbatim: line.name), subtitle: bestSet(line),
                                                value: line.bestEstimatedOneRepMax.map { Text("e1RM \(display.estimate($0))") },
                                                showsChevron: false)
                                }
                            }
                            .vessHairlineBottom()
                        }
                    }

                    if let kilocalories = StrengthActivity.estimatedKilocalories(duration: summary.duration,
                                                                                 weightKilograms: store.profile?.weightKilograms) {
                        StrengthSummaryEnergyCard(kilocalories: kilocalories) { showInfo = true }
                    }

                    // Step 4: "Save as template" goes here, above Done.
                }
                .padding(.horizontal, VESSSpacing.screenInset)
                .padding(.top, VESSSpacing.md)
                .padding(.bottom, VESSSpacing.huge)
            }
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
        .sheet(isPresented: $showInfo) { StrengthSummaryInfoSheet() }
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

    /// "3 sets · best 60 kg × 8"; only the count without a best set.
    private func exerciseDetail(_ line: WorkoutSummary.ExerciseLine) -> Text {
        let sets = Text("\(line.setCount) sets")
        guard let best = line.bestSet.flatMap(display.load) else { return sets }
        return Text("\(sets) · best \(best)", comment: "Workout summary: an exercise's done sets and its best set, such as 3 sets · best 60 kg × 8.")
    }

    private func bestSet(_ line: WorkoutSummary.ExerciseLine) -> Text? {
        guard let set = line.bestSet, let weight = set.weightKg else { return nil }
        return Text("\(display.weightWithUnit(weight)) × \(set.reps)")
    }
}

// MARK: - Header card

/// "Strength workout" (or the session's own name, such as "Upper body"),
/// the date line "Thursday, 10 Dec · 3:39 PM", and four tiles: duration,
/// start time, volume and sets. Two columns; one at accessibility sizes.
private struct StrengthSummaryHeaderCard: View {
    let summary: WorkoutSummary
    let display: StrengthDisplay

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VESSCard {
            VStack(alignment: .leading, spacing: VESSSpacing.lg) {
                VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                    title
                        .vessTextStyle(.titleL)
                        .foregroundStyle(VESSColor.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Text("\(summary.date.formatted(.dateTime.weekday(.wide).day().month(.abbreviated))) · \(VESSFormat.time(summary.date))",
                         comment: "Workout summary: the day and start time, such as Thursday, 10 Dec · 3:39 PM.")
                        .vessTextStyle(.bodyS)
                        .foregroundStyle(VESSColor.secondaryText)
                }
                .accessibilityElement(children: .combine)

                VESSHairline()

                Grid(alignment: .topLeading, horizontalSpacing: VESSSpacing.md, verticalSpacing: VESSSpacing.lg) {
                    if dynamicTypeSize.isAccessibilitySize {
                        ForEach(tiles) { tile in GridRow { tile } }
                    } else {
                        GridRow { tiles[0]; tiles[1] }
                        GridRow { tiles[2]; tiles[3] }
                    }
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
            StrengthSummaryTile(id: "duration", label: "Duration", value: StrengthDisplay.duration(summary.duration)),
            StrengthSummaryTile(id: "start", label: "Start time", value: VESSFormat.time(summary.date)),
            summary.isBodyweightOnlyWithoutWeight
                ? StrengthSummaryTile(id: "volume", label: "Volume", value: "—", caption: "Bodyweight")
                : StrengthSummaryTile(id: "volume", label: "Volume", value: display.volume(summary.totalVolumeKg)),
            StrengthSummaryTile(id: "sets", label: "Sets",
                                value: String(localized: "\(summary.setCount) of \(summary.totalSetCount)",
                                              comment: "Workout summary: done working sets of all working sets, such as 7 of 9.")),
        ]
    }
}

/// One number in the header card: a caps label over the value.
private struct StrengthSummaryTile: View, Identifiable {
    let id: String
    let label: LocalizedStringResource
    let value: String
    var caption: LocalizedStringResource?

    var body: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
            Text(label)
                .vessTextStyle(.labelCaps)
                .foregroundStyle(VESSColor.secondaryText)
            Text(verbatim: value)
                .vessTextStyle(.numberRow)
                .foregroundStyle(VESSColor.text)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if let caption {
                Text(caption)
                    .vessTextStyle(.caption)
                    .foregroundStyle(VESSColor.secondaryText)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("strength.summary.\(id)")
    }
}

// MARK: - Energy

/// "≈ 310 kcal · Estimate", from the same estimate as Activity. Only with a
/// body weight; the info button says how it's counted.
private struct StrengthSummaryEnergyCard: View {
    let kilocalories: Double
    let showInfo: () -> Void

    var body: some View {
        VESSCard {
            HStack(alignment: .center, spacing: VESSSpacing.md) {
                VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                    Text("Energy")
                        .vessTextStyle(.labelCaps)
                        .foregroundStyle(VESSColor.secondaryText)
                    Text(verbatim: "≈\u{00A0}\(value)\u{00A0}" + String(localized: "kcal"))
                        .vessTextStyle(.numberRow)
                        .foregroundStyle(VESSColor.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text("Estimate")
                        .vessTextStyle(.bodyS)
                        .foregroundStyle(VESSColor.secondaryText)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("Energy"))
                .accessibilityValue(Text("About \(value) kilocalories, an estimate",
                                         comment: "VoiceOver: the workout summary's energy estimate, such as About 310 kilocalories, an estimate."))
                Spacer(minLength: 0)
                VESSIconButton(systemImage: "info", label: "How we count", action: showInfo)
                    .accessibilityIdentifier("strength.summary.energy.info")
            }
        }
        .accessibilityIdentifier("strength.summary.energy")
    }

    private var value: String { VESSFormat.calories(kilocalories) }
}

/// What the energy number is, and isn't.
private struct StrengthSummaryInfoSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: VESSSpacing.lg) {
                    Text("How we count")
                        .vessTextStyle(.editorialM)
                        .foregroundStyle(VESSColor.text)
                        .accessibilityAddTraits(.isHeader)
                    Text("An estimate from your workout's length, a typical value for moderate strength training (MET \(met)), and your body weight. It's a general average, not a measurement.",
                         comment: "Workout summary › How we count. The MET is a number such as 5.0.")
                        .vessTextStyle(.bodyM)
                        .foregroundStyle(VESSColor.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(VESSSpacing.screenInset)
            }
            .background(VESSColor.card)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    VESSSheetCloseButton { dismiss() }
                }
                .vessSharedBackgroundHidden()
            }
        }
        .presentationDetents([.medium, .large])
        .presentationCornerRadius(VESSRadius.sheet)
    }

    /// "5.0": the MET the estimate uses, from the same rule.
    private var met: String {
        VESSFormat.number(WorkoutEnergy.met(for: .strength, effort: StrengthActivity.assumedEffort), fractionLength: 1...1)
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

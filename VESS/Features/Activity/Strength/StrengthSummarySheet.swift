import SwiftUI

/// Finish (W01): the session just saved (`StrengthSessionEngine.finish()`),
/// in numbers. The name and date, the duration, two tiles, the exercises
/// with their best sets (new bests tagged) and the energy estimate. It takes W01's place; Done closes it,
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
                                    VESSListRow(title: Text(verbatim: line.name), subtitle: exerciseDetail(line),
                                                value: line.bestSet.flatMap(display.load).map { Text(verbatim: $0) },
                                                showsChevron: false) {
                                        if line.isNewBest {
                                            VESSTag(text: Text("New best"), tone: .positive)
                                        }
                                    }
                                }
                            }
                            .vessHairlineBottom()
                        }
                        .accessibilityIdentifier("strength.summary.exercises")
                    }

                    if let kilocalories = StrengthActivity.estimatedKilocalories(duration: summary.duration,
                                                                                 weightKilograms: store.profile?.weightKilograms) {
                        StrengthSummaryEnergySection(kilocalories: kilocalories) { showInfo = true }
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
/// the date line "Thursday, 10 Dec · 3:39 PM", the duration as the one
/// headline number, and two tiles: volume and sets. Side by side; one
/// column at accessibility sizes.
private struct StrengthSummaryHeaderCard: View {
    let summary: WorkoutSummary
    let display: StrengthDisplay

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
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

                duration

                Grid(alignment: .topLeading, horizontalSpacing: VESSSpacing.xs, verticalSpacing: VESSSpacing.xs) {
                    if dynamicTypeSize.isAccessibilitySize {
                        ForEach(tiles) { tile in GridRow { tile } }
                    } else {
                        GridRow { tiles[0]; tiles[1] }
                    }
                }
        }
    }

    /// "52 min", the number large and the unit smaller, on one line at every size.
    private var duration: some View {
        let phrase = StrengthDisplay.duration(summary.duration)
        return VESSNumberWithUnit(phrase, numbers: phrase.matches(of: /\d+/).map { String($0.output) }, style: .displayL,
                                  stacksAtAccessibilitySizes: false)
            // Capped like W01's numbers, so at AX5 the tiles still start on the first screen.
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Duration"))
            .accessibilityValue(Text(verbatim: phrase))
            .accessibilityIdentifier("strength.summary.duration")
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
            summary.isBodyweightOnlyWithoutWeight
                ? StrengthSummaryTile(id: "volume", label: "Volume", value: "—", caption: "Bodyweight")
                : StrengthSummaryTile(id: "volume", label: "Volume", value: display.volume(summary.totalVolumeKg)),
            StrengthSummaryTile(id: "sets", label: "Sets",
                                value: String(localized: "\(summary.setCount) of \(summary.totalSetCount)",
                                              comment: "Workout summary: done working sets of all working sets, such as 7 of 9.")),
        ]
    }
}

/// One of the two tiles: its own card, a caps label over a large rounded
/// value (as W01's tiles and hero clock).
private struct StrengthSummaryTile: View, Identifiable {
    let id: String
    let label: LocalizedStringResource
    let value: String
    var caption: LocalizedStringResource?

    var body: some View {
        VESSCard(padding: VESSSpacing.md) {
            VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                Text(label)
                    .vessTextStyle(.labelCaps)
                    .foregroundStyle(VESSColor.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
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

/// The "Energy" header with "How we count" on its right, over the card
/// "≈ 310 kcal · Estimate", from the same estimate as Activity. Only with a
/// body weight.
private struct StrengthSummaryEnergySection: View {
    let kilocalories: Double
    let showInfo: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
            // At accessibility sizes the link goes under the title, as in
            // VESSSectionHeader, so neither breaks mid-word.
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
                : AnyLayout(HStackLayout(alignment: .center, spacing: VESSSpacing.md))
            layout {
                VESSSectionHeader(title: "Energy")
                Button("How we count", action: showInfo)
                    .buttonStyle(.vessQuiet)
                    .layoutPriority(1)
                    .accessibilityIdentifier("strength.summary.energy.info")
            }
            card
        }
    }

    private var card: some View {
        VESSCard {
            VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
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
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityIdentifier("strength.summary.energy")
    }

    private var value: String { VESSFormat.calories(kilocalories) }
}

/// What the energy number is, and isn't. The standard sheet header (✕ and
/// the caps title), sized to its text.
private struct StrengthSummaryInfoSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var textHeight: CGFloat = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                Text("An estimate from your workout's length, a typical value for moderate strength training (MET \(met)), and your body weight. It's a general average, not a measurement.",
                     comment: "Workout summary › How we count. The MET is a number such as 5.0.")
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

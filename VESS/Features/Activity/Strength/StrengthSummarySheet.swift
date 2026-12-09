import SwiftUI

/// Finish (W01): duration, sets, volume, each exercise and new bests of the session just
/// saved (`StrengthSessionEngine.finish()`). It takes W01's place; Done closes it.
struct StrengthSummarySheet: View {
    let summary: WorkoutSummary
    let display: StrengthDisplay

    @Environment(\.dismiss) private var dismiss
    @State private var showShare = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: VESSSpacing.section) {
                    Text(verbatim: summary.title)
                        .vessTextStyle(.editorialL)
                        .foregroundStyle(VESSColor.text)
                        .accessibilityAddTraits(.isHeader)

                    VESSRowGroup {
                        VESSListRow(title: Text("Duration"),
                                    value: Text(verbatim: StrengthDisplay.duration(summary.duration)),
                                    showsChevron: false)
                        VESSListRow(title: Text("Sets"), value: Text(verbatim: "\(summary.setCount)"), showsChevron: false)
                        VESSListRow(title: Text("Volume"), value: Text(verbatim: volume), showsChevron: false)
                    }
                    .vessHairlineBottom()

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
            .vessSheetHeader("Workout", leading: .close { dismiss() },
                             trailing: AnyView(VESSSheetHeaderAction(title: "Share") { showShare = true }
                                 .accessibilityIdentifier("strength.summary.share")))
        }
        .sheet(isPresented: $showShare) {
            StrengthShareSheet(content: ShareCardContent(summary: summary, unit: display.unit))
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(VESSRadius.sheet)
    }

    /// "4 820 kg": warm-ups and bodyweight sets add nothing.
    private var volume: String {
        display.volume(summary.totalVolumeKg)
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

#if DEBUG
#Preview("Summary") {
    let bench = SetEntry(index: 1, weightKg: 72.5, reps: 9, isDone: true)
    Color.clear
        .sheet(isPresented: .constant(true)) {
            StrengthSummarySheet(
                summary: WorkoutSummary(title: "Upper body", date: .now, duration: 52 * 60, totalVolumeKg: 1_812.5, setCount: 7,
                                        exercises: [.init(exerciseId: "bench-press", name: "Bench press", setCount: 3, bestSet: bench,
                                                          bestEstimatedOneRepMax: 94.25, isNewBest: true)]),
                display: StrengthDisplay(unit: nil)
            )
        }
        .preferredColorScheme(.dark)
}
#endif

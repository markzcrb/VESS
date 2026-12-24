import SwiftUI

/// Picks an exercise for W01 (Add exercise, and the menu's Replace): a
/// search field over the library and the user's own exercises, grouped by
/// muscle group in card rows.
struct StrengthExercisePicker: View {
    let title: LocalizedStringResource
    let onPick: (StrengthExercise) -> Void

    @Environment(LocalStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var detail: StrengthExerciseRoute?
    /// The store's list, read once: the picker adds no exercises, and a
    /// fetch and sort on every keystroke isn't needed.
    @State private var exercises: [StrengthExercise]?

    var body: some View {
        let all = exercises ?? store.strengthExercises
        let groups = Self.grouped(all, query: query)

        NavigationStack {
            ScrollView {
                // Lazy: only the groups on screen are built for the first
                // frame. Eager, all 124 rows were, and the sheet's slide was
                // half over by the time that frame landed.
                LazyVStack(alignment: .leading, spacing: VESSSpacing.xl) {
                    VESSSearchField(prompt: "Search exercises", text: $query)
                        .accessibilityIdentifier("strength.picker.search")
                    if groups.isEmpty {
                        Text("No exercise matches “\(query)”.")
                            .vessTextStyle(.bodyM)
                            .foregroundStyle(VESSColor.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    ForEach(groups, id: \.group) { section in
                        VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
                            VESSSectionHeader(title: section.group.title)
                            VESSRowGroup {
                                ForEach(section.exercises) { exercise in
                                    HStack(spacing: 0) {
                                        Button {
                                            onPick(exercise)
                                            dismiss()
                                        } label: {
                                            VESSListRow(title: Text(verbatim: exercise.name),
                                                        subtitle: exercise.isBodyweight ? Text("Bodyweight") : nil,
                                                        showsChevron: false)
                                                .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityIdentifier("strength.picker.\(exercise.id)")
                                        // Progress for this exercise, without picking it.
                                        Button {
                                            detail = StrengthExerciseRoute(id: exercise.id, name: exercise.name)
                                        } label: {
                                            Image(systemName: "chart.line.uptrend.xyaxis")
                                                .font(.body)
                                                .foregroundStyle(VESSColor.secondaryText)
                                                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                                                .frame(width: VESSHitTarget.minimum, height: VESSHitTarget.minimum)
                                                .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)
                                        // The glyph as far in from the card's edge as a chevron.
                                        .padding(.trailing, VESSRowCard.chevronInset - (VESSHitTarget.minimum - VESSSize.rowIcon) / 2)
                                        .accessibilityLabel(Text("History for \(exercise.name)"))
                                        .accessibilityIdentifier("strength.picker.history.\(exercise.id)")
                                    }
                                }
                            }
                        }
                        // Each exercise its own card, the header over them in
                        // sentence case (settings-rows.png); on the sheet's surface.
                        .vessRowStyle(.cards, onCardSurface: true)
                    }
                }
                .padding(.horizontal, VESSSpacing.screenInset)
                .padding(.bottom, VESSSpacing.huge)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(VESSColor.card)
            .vessSheetHeader(title, leading: .close { dismiss() })
        }
        .onAppear { if exercises == nil { exercises = all } }
        .sheet(item: $detail) { route in
            StrengthExerciseDetailSheet(exerciseId: route.id, exerciseName: route.name)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(VESSRadius.sheet)
    }

    struct Section {
        let group: MuscleGroup
        let exercises: [StrengthExercise]
    }

    /// By muscle group, in the enum's order; names already sorted by the store.
    static func grouped(_ exercises: [StrengthExercise], query: String) -> [Section] {
        let needle = query.trimmingCharacters(in: .whitespaces)
        let matching = needle.isEmpty ? exercises : exercises.filter {
            $0.name.localizedStandardContains(needle)
        }
        return MuscleGroup.allCases.compactMap { group in
            let inGroup = matching.filter { $0.muscleGroup == group }
            return inGroup.isEmpty ? nil : Section(group: group, exercises: inGroup)
        }
    }
}

#if DEBUG
#Preview("Exercise picker") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            StrengthExercisePicker(title: "Add exercise") { _ in }
        }
        .previewEnvironment(LocalStore.preview())
        .preferredColorScheme(.dark)
}
#endif

import SwiftUI

/// Picks an exercise for W01 (Add exercise, and the menu's Replace): a
/// search field over the library and the user's own exercises, grouped by
/// muscle group in hairline lists.
struct StrengthExercisePicker: View {
    let title: LocalizedStringResource
    let onPick: (StrengthExercise) -> Void

    @Environment(LocalStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    var body: some View {
        let groups = Self.grouped(store.strengthExercises, query: query)

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: VESSSpacing.xl) {
                    VESSSearchField(prompt: "Search exercises", text: $query)
                        .accessibilityIdentifier("strength.picker.search")
                    if groups.isEmpty {
                        Text("No exercise matches “\(query)”.")
                            .vessTextStyle(.bodyM)
                            .foregroundStyle(VESSColor.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    ForEach(groups, id: \.group) { section in
                        VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                            VESSSectionHeader(title: section.group.title)
                            VESSRowGroup {
                                ForEach(section.exercises) { exercise in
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
                                }
                            }
                            .vessHairlineBottom()
                        }
                    }
                }
                .padding(.horizontal, VESSSpacing.screenInset)
                .padding(.bottom, VESSSpacing.huge)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(VESSColor.card)
            .vessSheetHeader(title, leading: .close { dismiss() })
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

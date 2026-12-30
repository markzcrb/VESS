import SwiftUI

/// Add a template (Plan › Week, R07): a name, exercises from the picker and
/// target sets for each. There is no other template editor yet; this one
/// only creates. Saved with `LocalStore.save(_:)`.
struct StrengthTemplateEditor: View {
    @Environment(LocalStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.vessHaptics) private var haptics
    @State private var name = ""
    @State private var exercises: [TemplateExercise] = []
    @State private var showPicker = false
    @State private var showError = false

    static let setsRange = 1...10
    static let defaultSets = 3

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canSave: Bool { !trimmedName.isEmpty && !exercises.isEmpty }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: VESSSpacing.section) {
                    VESSTextField("Name", text: Binding(get: { name }, set: { name = InputLimits.clamp($0, to: InputLimits.itemName) }),
                                  prompt: Text("Upper body"))
                        .accessibilityIdentifier("strength.template.name")

                    VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
                        // The card-row header, over the exercise cards.
                        VESSSectionHeader(title: "Exercises")
                            .vessRowStyle(.cards)
                        if exercises.isEmpty {
                            Text("Add the exercises you do in this workout, and how many sets of each.")
                                .vessTextStyle(.bodyS)
                                .foregroundStyle(VESSColor.secondaryText)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.vertical, VESSSpacing.sm)
                        } else {
                            VESSRowGroup {
                                ForEach(exercises.indices, id: \.self) { index in
                                    exerciseRow(index)
                                }
                            }
                            // One card per exercise on the sheet's card surface.
                            .vessRowStyle(.cards, onCardSurface: true)
                        }
                    }

                    Button { showPicker = true } label: {
                        Label("Add exercise", systemImage: "plus")
                    }
                    .buttonStyle(.vessSecondary)
                    .accessibilityIdentifier("strength.template.addExercise")
                }
                .padding(.horizontal, VESSSpacing.screenInset)
                .padding(.top, VESSSpacing.md)
                .padding(.bottom, VESSSpacing.huge)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(VESSColor.card)
            .vessBottomAction {
                Button("Save", action: save)
                    .buttonStyle(.vessPrimary)
                    .disabled(!canSave)
                    .accessibilityIdentifier("strength.template.save")
            }
            .vessSheetHeader("New template", leading: .close { dismiss() })
            .vessErrorAlert(isPresented: $showError)
        }
        .sheet(isPresented: $showPicker) {
            StrengthExercisePicker(title: "Add exercise") { exercise in
                exercises.append(TemplateExercise(exerciseId: exercise.id, exerciseName: exercise.name, isBodyweight: exercise.isBodyweight,
                                                  targetSets: Self.defaultSets, restSeconds: WorkoutExercise.defaultRestSeconds))
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(VESSRadius.sheet)
    }

    private func exerciseRow(_ index: Int) -> some View {
        let exercise = exercises[index]
        return HStack(spacing: VESSSpacing.sm) {
            Stepper(value: Binding(get: { exercises[index].targetSets }, set: { exercises[index].targetSets = $0 }),
                    in: Self.setsRange) {
                VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                    Text(verbatim: exercise.exerciseName)
                        .vessTextStyle(.bodyMStrong)
                        .foregroundStyle(VESSColor.text)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("\(exercise.targetSets) sets")
                        .vessTextStyle(.bodyS)
                        .monospacedDigit()
                        .foregroundStyle(VESSColor.secondaryText)
                }
            }
            .accessibilityLabel(Text(verbatim: exercise.exerciseName))
            .accessibilityValue(Text("\(exercise.targetSets) sets"))
            Button {
                exercises.remove(at: index)
            } label: {
                Image(systemName: "minus.circle")
                    .font(.body)
                    .foregroundStyle(VESSColor.secondaryText)
                    .frame(width: VESSHitTarget.minimum, height: VESSHitTarget.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Remove \(exercise.exerciseName)"))
        }
        .padding(.vertical, VESSSpacing.xs)
        .frame(minHeight: VESSSize.rowHeight)
        .vessRowCardInsets(hasSubtitle: true)
    }

    private func save() {
        guard canSave else { return }
        do {
            try store.save(WorkoutTemplate(name: trimmedName, exercises: exercises, createdAt: AppClock.now))
            haptics.play(.success)
            dismiss()
        } catch {
            showError = true
        }
    }
}

#if DEBUG
#Preview("New template") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            StrengthTemplateEditor()
        }
        .previewEnvironment(LocalStore.preview())
        .preferredColorScheme(.dark)
}
#endif

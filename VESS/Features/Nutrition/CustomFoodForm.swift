import SwiftUI

/// Create your own food. Saved on this device and searchable afterwards;
/// opens the food so a portion can be logged right away.
struct CustomFoodForm: View {
    @Environment(LocalStore.self) private var store
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// A scanned code Open Food Facts didn't know. Saved with the food, so
    /// scanning it again finds this food.
    var barcode: String? = nil
    let onSaved: (Food) -> Void

    @State private var name = ""
    @State private var brand = ""
    @State private var basisAmount = "100"
    @State private var basisUnit: QuantityUnit = .gram
    @State private var calories = ""
    @State private var protein = ""
    @State private var carbs = ""
    @State private var fat = ""
    @State private var showError = false

    private let units: [QuantityUnit] = [.gram, .milliliter, .serving]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: VESSSpacing.xl) {
                Text("Your own food, saved on this iPhone.")
                    .vessTextStyle(.editorialL)
                    .foregroundStyle(VESSColor.text)
                    .fixedSize(horizontal: false, vertical: true)

                // The first fields' titles sit on the band's strong part.
                VESSTextField("Name", text: $name, prompt: "For example, overnight oats")
                    .vessTitleOnBand()
                    .textInputAutocapitalization(.sentences)
                    .accessibilityIdentifier("customFood.name")
                VESSTextField("Brand", text: $brand, prompt: "Optional")
                    .vessTitleOnBand()
                if let barcode {
                    VESSRowGroup {
                        VESSListRow(title: Text("Barcode"), value: Text(verbatim: barcode), showsChevron: false)
                            .accessibilityIdentifier("customFood.barcode")
                    }
                    .vessRowStyle(.cards)
                }

                VStack(alignment: .leading, spacing: VESSSpacing.xs) {
                    VESSSectionHeader(title: "Nutrition per")
                    // The unit control has its own full-width row, above the
                    // amount, so "serving" never truncates and the control
                    // stays put when serving hides the amount.
                    VESSSegmented(selection: $basisUnit,
                                  options: units.map { ($0, $0 == .serving ? "serving" : $0.abbreviation) })
                        .accessibilityElement(children: .contain)
                        .accessibilityLabel("Unit")
                        .frame(minHeight: VESSHitTarget.control)
                    if basisUnit != .serving {
                        VESSTextField("Amount", text: $basisAmount)
                            .keyboardType(.decimalPad)
                            .padding(.top, VESSSpacing.xs)
                    }
                }

                VESSTextField("Calories", text: $calories, unit: "kcal")
                    .keyboardType(.numberPad)
                    .accessibilityIdentifier("customFood.calories")
                macroFields

                Text("Leave a macro empty if the label doesn't list it.")
                    .vessTextStyle(.caption)
                    .foregroundStyle(VESSColor.tertiaryText)
            }
            .padding(.horizontal, VESSSpacing.screenInset)
            .padding(.bottom, VESSSpacing.xl)
        }
        .scrollDismissesKeyboard(.interactively)
        .vessScreenBackground()
        .vessBottomAction(background: VESSColor.background) {
            Button("Save food", action: save)
                .buttonStyle(.vessPrimary)
                .disabled(food == nil)
                .accessibilityIdentifier("customFood.save")
        }
        .vessDetailTitle("Create a food")
        .vessErrorAlert(isPresented: $showError, retry: save)
        .vessKeyboardDoneButton()
    }

    private var macroFields: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: VESSSpacing.md))
            : AnyLayout(HStackLayout(spacing: VESSSpacing.sm))
        return layout {
            VESSTextField("Protein", text: $protein, unit: "g").keyboardType(.decimalPad)
            VESSTextField("Carbs", text: $carbs, unit: "g").keyboardType(.decimalPad)
            VESSTextField("Fat", text: $fat, unit: "g").keyboardType(.decimalPad)
        }
    }

    private var food: Food? {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let amount = basisUnit == .serving ? 1 : VESSFormat.number(from: basisAmount)
        guard !trimmedName.isEmpty,
              let amount, amount > 0, amount <= 10_000,
              let kcal = VESSFormat.number(from: calories), (0...10_000).contains(kcal),
              let proteinGrams = NutrientInput.grams(protein),
              let carbGrams = NutrientInput.grams(carbs),
              let fatGrams = NutrientInput.grams(fat)
        else { return nil }

        let trimmedBrand = brand.trimmingCharacters(in: .whitespacesAndNewlines)
        return Food(
            id: UUID(),
            name: trimmedName,
            brand: trimmedBrand.isEmpty ? nil : trimmedBrand,
            barcode: barcode,
            servingSize: amount,
            servingUnit: basisUnit,
            nutrition: NutrientInput.facts(calories: kcal, protein: proteinGrams, carbs: carbGrams, fat: fatGrams),
            ingredients: [],
            allergens: [],
            quality: nil,
            source: .userCreated,
            createdAt: AppClock.now,
            updatedAt: AppClock.now
        )
    }

    private func save() {
        guard let food else { return }
        do {
            try store.save(food)
            onSaved(food)
        } catch {
            showError = true
        }
    }
}

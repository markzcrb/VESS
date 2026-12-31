import PhotosUI
import SwiftUI
import UIKit

/// R03: a new recipe, or changes to one of the user's own (or an AI draft).
/// Nutrition per serving is calculated live from the ingredients; diet tags
/// and allergens are worked out from them. The photo stays on this iPhone.
struct RecipeEditorView: View {
    /// `nil` for a new recipe.
    let recipe: Recipe?
    /// Set for an AI draft (R07): the changed draft comes back here instead
    /// of being saved.
    var onDone: ((Recipe) -> Void)?

    @Environment(LocalStore.self) private var store
    @Environment(GenericFoodDatabase.self) private var foods
    @Environment(\.dismiss) private var dismiss
    @Environment(FoodLogUndo.self) private var undo

    @State private var name: String
    @State private var category: RecipeCategory
    @State private var servings: Int
    @State private var minutes: Int
    @State private var ingredients: [Recipe.Ingredient]
    /// One per ingredient, in step with `ingredients`: the rows' identity,
    /// so a swiped row's state never moves to the next ingredient.
    @State private var ingredientIDs: [UUID]
    /// The open "Removed …" toast, taken down when the editor closes.
    @State private var ingredientUndo: FoodLogUndo.Item.ID?
    @State private var steps: [String]
    /// The step number's circle grows with the text.
    @ScaledMetric(relativeTo: .subheadline) private var stepCircle: CGFloat = 28
    @State private var extraAllergens: Set<Allergen> = []
    @State private var photo: Data?
    @State private var removesPhoto = false

    @State private var addsIngredient = false
    @State private var editingIndex: Int?
    @State private var editsServings = false
    @State private var editsTime = false
    @State private var takesPhoto = false
    @State private var pickerItem: PhotosPickerItem?
    @State private var confirmsDiscard = false
    @State private var showError = false
    @State private var keyboardShown = false

    private let calendar = Calendar.current

    init(recipe: Recipe?, onDone: ((Recipe) -> Void)? = nil) {
        self.recipe = recipe
        self.onDone = onDone
        _name = State(initialValue: recipe?.name ?? "")
        _category = State(initialValue: recipe?.category ?? .dinner)
        _servings = State(initialValue: recipe?.servings ?? 2)
        _minutes = State(initialValue: recipe?.minutes ?? 20)
        _ingredients = State(initialValue: recipe?.ingredients ?? [])
        _ingredientIDs = State(initialValue: (recipe?.ingredients ?? []).map { _ in UUID() })
        _steps = State(initialValue: recipe?.steps ?? [""])
    }

    var body: some View {
        let draft = completed()
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: VESSSpacing.xl) {
                    photoBox

                    VESSTextField("Name", text: $name, prompt: "Recipe name")
                        .accessibilityIdentifier("editor.name")

                    VStack(alignment: .leading, spacing: VESSSpacing.sm) {
                        VESSSectionHeader(title: "Meal")
                        VESSBleedingRow {
                            HStack(spacing: VESSSpacing.xs) {
                                ForEach(RecipeCategory.allCases, id: \.self) { option in
                                    VESSChip(title: option.title, isSelected: category == option) { category = option }
                                }
                            }
                        }
                    }

                    VESSRowGroup {
                        Button { editsServings = true } label: {
                            VESSListRow(systemImage: "person.2", title: Text("Servings"), value: Text("\(servings)"))
                        }
                        .buttonStyle(.plain)
                        Button { editsTime = true } label: {
                            VESSListRow(systemImage: "clock", title: Text("Time"), value: Text("\(minutes)\u{00A0}min"))
                        }
                        .buttonStyle(.plain)
                    }
                    .vessRowStyle(.cards)

                    ingredientList

                    methodList

                    nutritionCard(draft)
                }
                .padding(.horizontal, VESSSpacing.screenInset)
                .padding(.top, VESSSpacing.xs)
                .padding(.bottom, VESSSpacing.huge)
                // Meal, Ingredients and Method in sentence case; the
                // ingredients are card rows, the steps stay as they are.
                .vessSentenceCaseHeaders()
            }
            .scrollDismissesKeyboard(.interactively)
            #if DEBUG
            .defaultScrollAnchor(CaptureFlags.recipeEditorAnchor)
            #endif
            // On the scroll view itself, so the header sees it scroll and gets
            // the bar material once content (Method, the card) goes under it.
            .vessSheetHeader(recipe == nil ? "New recipe" : "Edit recipe", leading: .close {
                if hasChanges { confirmsDiscard = true } else { dismiss() }
            })
            .vessScreenBackground(nil, clipsUnderBar: false)
            .vessSwipeActionsGroup()
            // Above Save: a removed ingredient can be put back for 4 s.
            .vessFoodUndoToast()
            .safeAreaInset(edge: .bottom) {
                // Hidden while typing, so it never covers what's being edited.
                if !keyboardShown {
                Button(onDone == nil ? "Save recipe" : "Done") {
                    // A swiped ingredient still collapsing is removed first
                    // (its delete runs after the collapse), then the draft
                    // is read again.
                    VESSSwipePendingActions.shared.flush()
                    // The flush may have removed the last ingredient.
                    guard canSave else { return }
                    save(completed().recipe)
                }
                    .buttonStyle(.vessPrimary)
                    .disabled(!canSave)
                    .padding(.horizontal, VESSSpacing.screenInset)
                    .padding(.vertical, VESSSpacing.sm)
                    .background(VESSColor.background)
                    .accessibilityIdentifier("editor.save")
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in keyboardShown = true }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in keyboardShown = false }
            .confirmationDialog("Discard your changes?", isPresented: $confirmsDiscard, titleVisibility: .visible) {
                Button("Discard", role: .destructive) { dismiss() }
                Button("Keep editing", role: .cancel) {}
            }
            .sheet(isPresented: $addsIngredient) {
                AddIngredientSheet {
                    ingredients.append($0)
                    ingredientIDs.append(UUID())
                }
            }
            .sheet(item: Binding(get: { editingIndex.map(EditingIndex.init) }, set: { editingIndex = $0?.index })) { editing in
                AddIngredientSheet(existing: ingredients[editing.index]) { changed in
                    if ingredients.indices.contains(editing.index) { ingredients[editing.index] = changed }
                }
            }
            .sheet(isPresented: $editsServings) {
                NumberEditSheet(title: "Servings", unit: "", value: Double(servings), range: 1...12, step: 1) { servings = Int($0) }
            }
            .sheet(isPresented: $editsTime) {
                NumberEditSheet(title: "Time", unit: "min", value: Double(minutes), range: 5...240, step: 5) { minutes = Int($0) }
            }
            .fullScreenCover(isPresented: $takesPhoto) {
                CameraPicker { data in
                    takesPhoto = false
                    if let data { setPhoto(data) }
                }
                .ignoresSafeArea()
            }
            .onChange(of: pickerItem) { _, item in
                Task {
                    if let data = try? await item?.loadTransferable(type: Data.self) { setPhoto(data) }
                    pickerItem = nil
                }
            }
            .task { await foods.load() }
            // The draft goes with the editor: its Undo can't fire after.
            // Close mid-collapse: run the pending removal while the draft is
            // still here, then take its Undo down with the editor.
            .onDisappear {
                VESSSwipePendingActions.shared.flush()
                withdrawIngredientUndo()
            }
            .vessErrorAlert(isPresented: $showError)
        }
    }

    // MARK: Photo

    @ViewBuilder
    private var photoBox: some View {
        let shape = RoundedRectangle(cornerRadius: VESSRadius.large, style: .continuous)
        if let image = currentPhoto {
            VStack(spacing: VESSSpacing.sm) {
                Color.clear
                    .frame(maxWidth: .infinity)
                    .frame(height: 200)
                    .overlay { image.resizable().scaledToFill() }
                    .clipShape(shape)
                    .accessibilityHidden(true)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: VESSSpacing.sm) { changeButtons }
                    VStack(spacing: VESSSpacing.sm) { changeButtons }
                }
            }
        } else {
            VStack(spacing: VESSSpacing.sm) {
                Image(systemName: "camera")
                    .font(.title3)
                    .foregroundStyle(VESSColor.secondaryText)
                    .accessibilityHidden(true)
                Text("Add a photo")
                    .vessTextStyle(.bodyMStrong)
                    .foregroundStyle(VESSColor.text)
                Text("Optional. Stays on this iPhone.")
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
                // Side by side, or stacked at large text sizes.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: VESSSpacing.sm) { photoButtons(changeTitle: nil) }
                    VStack(spacing: VESSSpacing.sm) { photoButtons(changeTitle: nil) }
                }
                .padding(.top, VESSSpacing.xs)
            }
            .padding(VESSSpacing.lg)
            .frame(maxWidth: .infinity)
            .background(VESSColor.card, in: shape)
            .overlay(shape.strokeBorder(VESSColor.borderStrong, style: StrokeStyle(lineWidth: 1, dash: [5, 4])))
        }
    }

    @ViewBuilder
    private var changeButtons: some View {
        photoButtons(changeTitle: "Change")
        Button("Remove") { photo = nil; removesPhoto = true }
            .buttonStyle(.vessSecondary)
    }

    @ViewBuilder
    private func photoButtons(changeTitle: LocalizedStringResource?) -> some View {
        if UIImagePickerController.isSourceTypeAvailable(.camera) {
            Button("Camera") { takesPhoto = true }
                .buttonStyle(.vessSecondary)
        }
        PhotosPicker(selection: $pickerItem, matching: .images, photoLibrary: .shared()) {
            Text(changeTitle ?? "Library")
        }
        .buttonStyle(.vessSecondary)
        .accessibilityIdentifier("editor.library")
    }

    private var currentPhoto: Image? {
        if let photo, let image = UIImage(data: photo) { return Image(uiImage: image) }
        if !removesPhoto, let recipe { return recipe.photoImage(store: store) }
        return nil
    }

    /// Smaller, without location or camera details, before it's kept.
    private func setPhoto(_ data: Data) {
        photo = PhotoPreparation.jpeg(from: data) ?? data
        removesPhoto = false
    }

    // MARK: Ingredients

    private var ingredientList: some View {
        VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
            VESSSectionHeader(title: "Ingredients · \(ingredients.count)")
            VESSRowGroup {
                ForEach(Array(zip(ingredientIDs, ingredients).enumerated()), id: \.element.0) { index, row in
                    let ingredient = row.1
                    VESSSwipeActions(onTap: { editingIndex = index }, actions: [.delete { removeIngredient(id: row.0) }]) {
                        VESSListRow(title: Text(ingredient.name), subtitle: sourceLine(ingredient), value: Text(ingredient.amountText() ?? ""))
                    }
                    .accessibilityHint("Change, or delete")
                }
                Button { addsIngredient = true } label: {
                    VESSListRow(systemImage: "plus", title: Text("Add ingredient"), showsChevron: false)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("editor.addIngredient")
            }
            .vessListChanges(ingredients.count)
        }
        // One card per ingredient, and Add ingredient as the last card.
        .vessRowStyle(.cards)
    }

    /// Removes it from the draft, with Undo putting it back at the same
    /// index. Only the draft changes; nothing is saved until Save. By ID,
    /// not index: a swipe runs its delete after the collapse, by when an
    /// earlier swipe may have shifted the rows.
    private func removeIngredient(id rowID: UUID) {
        guard let index = ingredientIDs.firstIndex(of: rowID), ingredients.indices.contains(index) else { return }
        let ingredient = ingredients.remove(at: index)
        let id = ingredientIDs.remove(at: index)
        ingredientUndo = undo.showDeleted(Text("Removed \(ingredient.name)")) { _ in
            let at = min(index, ingredients.count)
            ingredients.insert(ingredient, at: at)
            ingredientIDs.insert(id, at: at)
        }
    }

    private func withdrawIngredientUndo() {
        if let ingredientUndo { undo.withdraw(ingredientUndo) }
        ingredientUndo = nil
    }

    /// "USDA · generic", "From your pantry · use by Thu", "Open Food Facts".
    private func sourceLine(_ ingredient: Recipe.Ingredient) -> Text {
        let now = AppClock.now
        // Missing nutrition wins over where it's from: the total leaves it out.
        if missingNutrition.contains(ingredient) {
            return Text("No nutrition data · Choose food")
        }
        if let item = store.inventory.first(where: { $0.status == .available && IngredientMatcher.pantryName($0.name, matches: ingredient) }) {
            if item.expirationStatus(now: now, calendar: calendar).needsAttention {
                return Text("From your pantry · \(RecipeText.useBy(item, now: now, calendar: calendar))")
            }
            if ingredient.key == item.name.lowercased() { return Text("From your pantry") }
        }
        switch ingredient.source {
        case .usda: return Text("USDA · generic")
        case .openFoodFacts: return Text("Open Food Facts")
        case .label: return Text("Label values")
        case .user: return Text("Your values")
        case nil: return Text("No nutrition data · Choose food")
        }
    }

    // MARK: Method

    private var methodList: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.md) {
            VESSSectionHeader(title: "Method")
            ForEach(steps.indices, id: \.self) { index in
                HStack(alignment: .center, spacing: VESSSpacing.md) {
                    Text("\(index + 1)")
                        .vessTextStyle(.numberS)
                        .foregroundStyle(VESSColor.text)
                        .frame(width: stepCircle, height: stepCircle)
                        .overlay(Circle().strokeBorder(VESSColor.divider))
                        .accessibilityHidden(true)
                    // The shared input style: a multiline field is the
                    // large rounded rectangle (wave 6), the prompt drawn
                    // at a readable contrast.
                    TextField("Step \(index + 1)", text: $steps[index],
                              prompt: Text("Step \(index + 1)").foregroundStyle(VESSColor.tertiaryText),
                              axis: .vertical)
                        .vessTextStyle(.bodyM)
                        .foregroundStyle(VESSColor.text)
                        .padding(VESSSpacing.md)
                        .vessInputSurface(in: RoundedRectangle(cornerRadius: VESSInput.multilineRadius, style: .continuous))
                        .accessibilityLabel(Text("Step \(index + 1)"))
                    if steps.count > 1 {
                        Button { steps.remove(at: index) } label: {
                            Image(systemName: "minus.circle")
                                .foregroundStyle(VESSColor.tertiaryText)
                                .frame(width: VESSHitTarget.minimum, height: VESSHitTarget.minimum)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("Remove step \(index + 1)"))
                    }
                }
            }
            Button("Add step") { steps.append("") }
                .buttonStyle(.vessSecondary)
                .accessibilityIdentifier("editor.addStep")
        }
        .vessListChanges(steps.count)
    }

    // MARK: Nutrition

    private func nutritionCard(_ draft: (recipe: Recipe, isPartial: Bool)) -> some View {
        let recipe = draft.recipe
        let nutrition = recipe.nutrition
        return VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            // One line, or two at large sizes, never starting with "·".
            ViewThatFits(in: .horizontal) {
                Text(draft.isPartial ? "Per serving · calculated · partial" : "Per serving · calculated")
                VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                    Text("Per serving")
                    Text(draft.isPartial ? "Calculated · partial" : "Calculated")
                }
            }
            .vessTextStyle(.labelCaps)
            .foregroundStyle(VESSColor.secondaryText)
            VStack(alignment: .leading, spacing: VESSSpacing.md) {
                if ingredients.isEmpty {
                    // Not rows of zeros: there's nothing to add up yet.
                    Text("Add ingredients to see nutrition")
                        .vessTextStyle(.bodyM)
                        .foregroundStyle(VESSColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("editor.noNutrition")
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: VESSSpacing.xs) {
                        Text(VESSFormat.calories(nutrition.calories))
                            .vessTextStyle(.displayM)
                            .foregroundStyle(VESSColor.text)
                        Text("kcal")
                            .vessTextStyle(.bodyM)
                            .foregroundStyle(VESSColor.secondaryText)
                    }
                    RecipeMacroKey(nutrition: nutrition)
                    if let fiber = nutrition.fiberGrams {
                        HStack(spacing: VESSSpacing.xs) {
                            Circle().fill(VESSColor.secondaryText).frame(width: 6, height: 6).accessibilityHidden(true)
                            Text("\(VESSFormat.grams(fiber))\u{00A0}g fibre")
                                .vessTextStyle(.bodyS)
                                .foregroundStyle(VESSColor.secondaryText)
                        }
                    }
                }
                if !missingNutrition.isEmpty {
                    // Never a silent 0 kcal: which ingredients aren't counted.
                    let names = missingNutrition.map(\.name).formatted(.list(type: .and))
                    Text("Not in the total: \(names), with no nutrition data. Tap an ingredient to choose its food.")
                        .vessTextStyle(.bodyS)
                        .foregroundStyle(VESSColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("editor.missingNutrition")
                }
                if !ingredients.isEmpty {
                    tags(title: "Fits", items: fits(recipe), tone: .positive)
                    allergenTags(recipe)
                }
                Text("Estimates from USDA FoodData Central and Open Food Facts. Diet tags and allergens are worked out from the ingredients.")
                    .vessTextStyle(.caption)
                    .foregroundStyle(VESSColor.tertiaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(VESSSpacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(VESSColor.card, in: RoundedRectangle(cornerRadius: VESSRadius.large, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: VESSRadius.large, style: .continuous).strokeBorder(VESSColor.divider))
        }
    }

    private func fits(_ recipe: Recipe) -> [Text] {
        var items: [Text] = []
        if recipe.dietTags.contains(.vegan) { items.append(Text("Vegan")) }
        if !recipe.dietTags.isDisjoint(with: [.vegan, .vegetarian]) { items.append(Text("Vegetarian")) }
        if recipe.diets.contains(.pescatarian) { items.append(Text("Pescatarian")) }
        if recipe.dietTags.contains(.glutenFree) { items.append(Text("Gluten-free")) }
        if recipe.dietTags.contains(.dairyFree) { items.append(Text("Dairy-free")) }
        return items
    }

    @ViewBuilder
    private func tags(title: LocalizedStringResource, items: [Text], tone: VESSTag.Tone) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: VESSSpacing.xs) {
                Text(title)
                    .vessTextStyle(.labelCapsS)
                    .foregroundStyle(VESSColor.tertiaryText)
                VESSChipFlow(spacing: VESSSpacing.xs) {
                    ForEach(items.indices, id: \.self) { VESSTag(text: items[$0], tone: tone) }
                }
            }
        }
    }

    /// Allergens from the ingredients can't be removed; the user can add
    /// others (traces, a sauce's allergens) and remove those again.
    private func allergenTags(_ recipe: Recipe) -> some View {
        let fromIngredients = RecipeDerivation.allergens(of: ingredients)
        return VStack(alignment: .leading, spacing: VESSSpacing.xs) {
            Text("Contains")
                .vessTextStyle(.labelCapsS)
                .foregroundStyle(VESSColor.tertiaryText)
            if recipe.allergens.isEmpty {
                Text("None of the 14 allergens")
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
            }
            VESSChipFlow(spacing: VESSSpacing.xs) {
                ForEach(Allergen.allCases.filter { recipe.allergens.contains($0) }, id: \.self) { allergen in
                    if fromIngredients.contains(allergen) {
                        VESSTag(text: Text(allergen.title), tone: .warning)
                    } else {
                        Button { extraAllergens.remove(allergen) } label: {
                            VESSTag(text: Text("\(Text(allergen.title)) ×"), tone: .warning)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("Remove \(Text(allergen.title))"))
                    }
                }
                Menu {
                    ForEach(Allergen.allCases.filter { !recipe.allergens.contains($0) }, id: \.self) { allergen in
                        Button { extraAllergens.insert(allergen) } label: { Text(allergen.title) }
                    }
                } label: {
                    // One more item of the flow: a tag's own size and centre
                    // (a hidden tag lays it out), in the link style, with a
                    // 44 pt target around it.
                    VESSTag(text: Text("Add allergen"), tone: .neutral)
                        .hidden()
                        .overlay {
                            Text("Add allergen")
                                .vessTextStyle(.labelCapsLink)
                                .foregroundStyle(VESSColor.accent)
                                .fixedSize()
                        }
                        .contentShape(Rectangle().inset(by: -11))
                }
                .accessibilityIdentifier("editor.addAllergen")
            }
        }
    }

    // MARK: Saving

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && !ingredients.isEmpty
    }

    private var hasChanges: Bool {
        photo != nil || removesPhoto || !extraAllergens.isEmpty
            || name != (recipe?.name ?? "") || category != (recipe?.category ?? .dinner) || servings != (recipe?.servings ?? 2)
            || minutes != (recipe?.minutes ?? 20) || ingredients != (recipe?.ingredients ?? []) || steps != (recipe?.steps ?? [""])
    }

    /// Ingredients the per-serving total leaves out (no nutrition data).
    private var missingNutrition: [Recipe.Ingredient] {
        RecipeNutritionCalculator.missing(in: ingredients) { foods.food(ndb: $0)?.per100g }
    }

    /// The recipe as it stands, with nutrition, tags and allergens worked out.
    private func completed() -> (recipe: Recipe, isPartial: Bool) {
        let base = Recipe(
            id: recipe?.id ?? UUID().uuidString,
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            category: category, minutes: minutes, extraTime: recipe?.extraTime, servings: servings,
            nutrition: .zero, ingredients: ingredients,
            steps: steps.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty },
            tip: recipe?.tip, dietTags: [], tags: recipe?.tags ?? [], highProtein: false, contains: [], allergens: [],
            photo: nil, origin: recipe?.origin == .ai ? .ai : .user, createdAt: recipe?.createdAt ?? AppClock.now
        )
        let extra = extraAllergens.union((recipe?.allergens ?? []).subtracting(RecipeDerivation.allergens(of: recipe?.ingredients ?? [])))
        return RecipeDerivation.complete(base, extraAllergens: extra) { foods.food(ndb: $0)?.per100g }
    }

    private func save(_ recipe: Recipe) {
        withdrawIngredientUndo()
        if let onDone {
            onDone(recipe)
            dismiss()
            return
        }
        do {
            try store.save(recipe, photo: photo, removePhoto: removesPhoto)
            dismiss()
        } catch {
            showError = true
        }
    }
}

private struct EditingIndex: Identifiable {
    let index: Int
    var id: Int { index }
}

/// The camera, for a recipe photo.
struct CameraPicker: UIViewControllerRepresentable {
    let onFinish: (Data?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ picker: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onFinish: (Data?) -> Void

        init(onFinish: @escaping (Data?) -> Void) { self.onFinish = onFinish }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            onFinish((info[.originalImage] as? UIImage)?.jpegData(compressionQuality: 0.9))
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onFinish(nil)
        }
    }
}

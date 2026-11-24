import SwiftUI

/// R02: the user's own recipes and those saved from AI Chef. Recently
/// cooked first, then the rest in the chosen order. Stays on this iPhone.
struct MyRecipesContent: View {
    @Environment(LocalStore.self) private var store
    @Environment(FoodLogUndo.self) private var undo
    @Environment(\.vessHaptics) private var haptics

    enum Sort: CaseIterable {
        case name, recentlyAdded, quickest

        var title: LocalizedStringResource {
            switch self {
            case .name: "A–Z"
            case .recentlyAdded: "Recently added"
            case .quickest: "Quickest"
            }
        }
    }

    @State private var sort: Sort = .name
    @State private var showsEditor = false
    /// The recipe opened from its row (R04).
    @State private var opened: Recipe?
    @State private var showError = false

    /// How many recently cooked recipes are shown first.
    static let recentCount = 3

    var body: some View {
        let recipes = store.userRecipes
        let cooked = store.cookedRecipes
        let recent = recipes
            .filter { cooked[$0.id] != nil }
            .sorted { (cooked[$0.id]?.last ?? .distantPast) > (cooked[$1.id]?.last ?? .distantPast) }
            .prefix(Self.recentCount)
        let rest = sorted(recipes)
        let fromAI = recipes.count { $0.origin == .ai }

        VStack(alignment: .leading, spacing: VESSSpacing.xl) {
            VStack(alignment: .leading, spacing: VESSSpacing.xs) {
                Text("Your kitchen.")
                    .vessTextStyle(.editorialL)
                    .foregroundStyle(VESSColor.text)
                    .accessibilityAddTraits(.isHeader)
                Text(recipes.isEmpty
                     ? "Your own recipes and the ones you save from AI Chef live here."
                     : fromAI == 0 ? "^[\(recipes.count) recipe](inflect: true)" : "^[\(recipes.count) recipe](inflect: true) · \(fromAI) saved from AI Chef")
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button { showsEditor = true } label: {
                Label("New recipe", systemImage: "plus")
            }
            .buttonStyle(.vessPrimary)
            .accessibilityIdentifier("myRecipes.new")

            if !recent.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    VESSSectionHeader(title: "Recently cooked")
                    rows(Array(recent), cooked: cooked, showsCooked: true)
                }
                .vessSwipeListTransition()
            }

            if !rest.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text("All · \(Text(sort.title))")
                            .vessTextStyle(.labelCaps)
                            .foregroundStyle(VESSColor.secondaryText)
                        Spacer()
                        Menu {
                            Picker("Sort", selection: $sort) {
                                ForEach(Sort.allCases, id: \.self) { Text($0.title).tag($0) }
                            }
                        } label: {
                            HStack(spacing: VESSSpacing.xxs) {
                                Text("Sort")
                                Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                            }
                            .vessTextStyle(.bodyS)
                            .foregroundStyle(VESSColor.secondaryText)
                            .frame(minHeight: VESSHitTarget.minimum)
                            .contentShape(Rectangle())
                        }
                        .accessibilityIdentifier("myRecipes.sort")
                    }
                    rows(rest, cooked: cooked, showsCooked: false)
                }
                .vessSwipeListTransition()
            }

            Text("Recipes you create stay on this iPhone. Nutrition is calculated from USDA FoodData Central and Open Food Facts.")
                .vessTextStyle(.caption)
                .foregroundStyle(VESSColor.tertiaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .vessSwipeActionsGroup()
        .fullScreenCover(isPresented: $showsEditor) { RecipeEditorView(recipe: nil) }
        .navigationDestination(item: $opened) { RecipeView(recipe: $0) }
        .vessErrorAlert(isPresented: $showError)
    }

    /// What the recipe's Delete does, without its confirmation: Undo (4 s)
    /// restores it exactly, photo included. Meals logged from it stay either way.
    private func delete(_ recipe: Recipe) {
        guard let snapshot = store.recipeSnapshot(id: recipe.id) else { return }
        do {
            try store.deleteRecipe(id: recipe.id)
            haptics.play(.warning)
            undo.showDeleted(Text("Deleted \(recipe.name)")) { store in
                try store.restore(snapshot)
            }
        } catch {
            showError = true
        }
    }

    private func sorted(_ recipes: [Recipe]) -> [Recipe] {
        switch sort {
        case .name: recipes.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        case .recentlyAdded: recipes.sorted { ($0.createdAt ?? .distantPast) > ($1.createdAt ?? .distantPast) }
        case .quickest: recipes.sorted { $0.minutes != $1.minutes ? $0.minutes < $1.minutes : $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }
    }

    private func rows(_ recipes: [Recipe], cooked: [String: (count: Int, last: Date)], showsCooked: Bool) -> some View {
        VESSRowGroup {
            ForEach(recipes) { recipe in
                VESSSwipeActions(onTap: { opened = recipe }, actions: [.delete { delete(recipe) }]) {
                    VESSRecipeCard(
                        size: .row,
                        photo: recipe.photoImage(store: store),
                        kicker: recipe.kicker,
                        title: Text(recipe.name),
                        meta: Text("\(recipe.minutes)\u{00A0}min · ^[\(recipe.servings) serving](inflect: true) · \(VESSFormat.calories(recipe.nutrition.calories))\u{00A0}kcal"),
                        badges: badges(recipe, cookedCount: showsCooked ? cooked[recipe.id]?.count ?? 0 : 0, showsProtein: showsCooked)
                    )
                }
                .accessibilityIdentifier("myRecipes.row.\(recipe.id)")
            }
        }
        .vessHairlineBottom()
    }

    /// One tag: saved from AI, else cooked more than once, else protein.
    private func badges(_ recipe: Recipe, cookedCount: Int, showsProtein: Bool) -> [VESSRecipeBadge] {
        if recipe.origin == .ai { return [.init(text: Text("AI · Checked by you"))] }
        if cookedCount >= 2 { return [.init(text: Text("Cooked \(cookedCount)×"))] }
        if showsProtein, recipe.highProtein {
            return [.init(text: Text("\(VESSFormat.grams(recipe.nutrition.proteinGrams))\u{00A0}g protein"), tone: .positive)]
        }
        return []
    }
}

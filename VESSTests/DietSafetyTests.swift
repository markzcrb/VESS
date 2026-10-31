import Foundation
import Testing
@testable import VESS

/// Every place that suggests recipes or foods keeps to the diet and never
/// shows an allergen: Discover (featured, lists, collections, search), Plan
/// suggestions, AI Chef picks and requests, and menu scans.
@MainActor
@Suite("Diet and allergens everywhere")
struct DietSafetyTests {
    private let calendar = TestClock.utc
    private let now: Date
    private let recipes: [Recipe]
    private let base: UserProfile

    init() throws {
        now = try TestClock.date(2026, 3, 10, 14)
        recipes = try RecipeCatalog.bundled()
        base = MockData(now: now, calendar: TestClock.utc).profile
    }

    private func profile(_ diet: Diet, avoid: [String] = [], allergies: Set<Allergen> = [], showNonFitting: Bool = false) -> UserProfile {
        var profile = base
        profile.allergies = allergies
        profile.nutritionPreferences = NutritionPreferences(diet: diet, avoidIngredients: avoid, showNonFittingRecipes: showNonFitting)
        return profile
    }

    /// Every recipe each surface would show or suggest for this profile.
    private func suggested(_ profile: UserProfile) -> [Recipe] {
        let preferences = profile.preferences
        let items = RecipeDiscover.items(recipes, preferences: preferences, allergies: profile.allergies)
        var shown = RecipeDiscover.listed(items, meal: .all, preferences: preferences).map(\.recipe)
        for offset in 0..<7 {
            let day = calendar.date(byAdding: .day, value: offset, to: now) ?? now
            for meal in MealType.allCases {
                if let featured = RecipeDiscover.featured(items, meal: meal, day: day, preferences: preferences, calendar: calendar) {
                    shown.append(featured)
                }
            }
        }
        for query in ["pork", "chicken", "beef", "lamb", "salmon", "cod", "prawn", "sesame", "tahini", "rice", "salad"] {
            shown += RecipeDiscover.search(query, in: items, preferences: preferences).map(\.recipe)
        }
        shown += AIChef.rank(recipes, preferences: preferences, allergies: profile.allergies, pantry: pantry,
                             remaining: .init(proteinGrams: 40, calories: 700), now: now, calendar: calendar).map(\.recipe)
        return shown
    }

    /// AI Chef's swaps ("swap cod for chicken"), from a pantry that has
    /// meat, fish and dairy at home.
    private var pantry: [InventoryItem] {
        ["Chicken breast", "Turkey breast", "Cod", "Tofu", "Skyr"].map { name in
            InventoryItem(id: UUID(), name: name, quantity: 1, unit: .piece, purchaseDate: nil, expirationDate: nil,
                          category: .other, location: .fridge, notes: nil, status: .available)
        }
    }

    private func swaps(_ profile: UserProfile) -> [String] {
        AIChef.rank(recipes, preferences: profile.preferences, allergies: profile.allergies, pantry: pantry,
                    remaining: .init(proteinGrams: 40, calories: 700), now: now, calendar: calendar)
            .flatMap(\.swaps).map { $0.replacement.lowercased() }
    }

    /// Plan's suggestions for every slot, from recipes and from logged meals.
    private func planSuggestions(_ profile: UserProfile, extra: [MealSuggestions.Candidate] = []) -> [MealSuggestions.Candidate] {
        let catalog = RecipeCatalog(recipes: recipes)
        let candidates = PlanCandidates.recipes(catalog, profile: profile) + extra
        return MealType.allCases.flatMap { meal in
            MealSuggestions.ranked(for: meal, on: now, candidates: candidates, pantry: [], profile: profile, now: now, calendar: calendar)
        }
    }

    private func loggedMeal(_ names: [String], allergens: Set<Allergen> = []) -> MealSuggestions.Candidate {
        let nutrition = NutritionFacts(calories: 500, proteinGrams: 40, carbohydrateGrams: 40, fatGrams: 15)
        return MealSuggestions.Candidate(
            name: MealSuggestions.Candidate.mealName(names), mealType: nil, nutrition: nutrition,
            items: names.map { PlannedMeal.Item(name: $0, quantity: 1, unit: .serving, foodID: UUID(), nutrition: nutrition) },
            source: .foods, diets: nil, allergens: allergens
        )
    }

    private static let meat: Set<Recipe.Content> = [.meat, .poultry, .pork]
    private static let fish: Set<Recipe.Content> = [.fish, .shellfish, .molluscs]

    @Test("A pescatarian never gets meat, poultry or pork recipes, anywhere")
    func pescatarian() {
        let user = profile(.pescatarian)
        let shown = suggested(user)
        #expect(!shown.isEmpty)
        #expect(shown.filter { !$0.contains.isDisjoint(with: Self.meat) }.map(\.name) == [])
        #expect(!shown.contains { $0.ingredients.contains { ContentKeywords.matches($0.name, .meat) || ContentKeywords.matches($0.name, .poultry) } })
        #expect(!swaps(user).contains { $0.contains("chicken") || $0.contains("turkey") }, "AI Chef never swaps in meat")
        let plan = planSuggestions(user, extra: [loggedMeal(["Chicken breast", "Rice"]), loggedMeal(["Pork chop"]), loggedMeal(["Salmon", "Potatoes"])])
        #expect(!plan.isEmpty)
        #expect(!plan.contains { $0.name.localizedCaseInsensitiveContains("chicken") || $0.name.localizedCaseInsensitiveContains("pork") },
                "Logged meals with meat aren't suggested either")
        #expect(plan.contains { $0.name.hasPrefix("Salmon") }, "Fish meals still are")
        #expect(MealSuggestions.ranked(for: .dinner, on: now, candidates: [loggedMeal(["Chicken breast"])], pantry: [], profile: user, now: now, calendar: calendar).isEmpty)
    }

    @Test("A vegetarian never gets meat or fish, anywhere")
    func vegetarian() {
        let user = profile(.vegetarian)
        let shown = suggested(user)
        #expect(!shown.isEmpty)
        #expect(shown.filter { !$0.contains.isDisjoint(with: Self.meat.union(Self.fish)) }.map(\.name) == [])
        #expect(!swaps(user).contains { ["chicken", "turkey", "cod"].contains(where: $0.contains) }, "AI Chef never swaps in meat or fish")
        let plan = planSuggestions(user, extra: [loggedMeal(["Tuna", "Pasta"]), loggedMeal(["Prawns"]), loggedMeal(["Halloumi", "Salad"])])
        #expect(!plan.contains { ["tuna", "prawns"].contains(where: $0.name.lowercased().contains) })
        #expect(plan.contains { $0.name.hasPrefix("Halloumi") })
    }

    @Test("An allergen in the don't-eat list never appears anywhere, even with 'Show recipes that don't fit' on")
    func avoidedAllergen() throws {
        #expect(recipes.contains { $0.allergens.contains(.sesame) }, "The catalog has sesame recipes to hide")
        let user = profile(.noRestrictions, avoid: ["Sesame"], showNonFitting: true)
        #expect(user.preferences.avoidedAllergens == [.sesame])
        #expect(suggested(user).filter { $0.allergens.contains(.sesame) }.map(\.name) == [])
        #expect(!planSuggestions(user, extra: [loggedMeal(["Hummus with tahini"])]).contains { $0.name.lowercased().contains("tahini") })
        #expect(!planSuggestions(user).contains { $0.allergens.contains(.sesame) })

        // Menu scan: a sesame dish is an allergen, not a suggestion.
        let json = #"{"name":"Sesame noodles","section":"Mains","menu_text":"Sesame noodles","portion_g":300,"kcal":600,"protein_g":20,"carbs_g":80,"fat_g":20,"ingredients":["noodles","sesame"],"allergens":["sesame","gluten"],"contains":[],"confidence":"medium"}"#
        let dish = MenuDish(id: 1, try JSONDecoder().decode(MenuScanResponse.Dish.self, from: Data(json.utf8)))
        let row = MenuRules.rows([dish], preferences: user.preferences, allergies: user.allergies)
        #expect(row.first?.fit.allergens == Set<Allergen>([.sesame]))
        #expect(MenuRules.list(row, filter: .best, caloriesLeft: 900, proteinLeft: 40, energyTarget: 2000).isEmpty)

        // AI Chef is told, and its draft is checked on the device.
        let request = ChefRequest.make(pantry: [], mustUse: [], meal: .dinner, goal: nil, servings: 2, onlyWhatIHave: false,
                                       preferences: user.preferences, allergies: user.allergies, proteinGapGrams: nil,
                                       locale: "en", now: now, calendar: calendar)
        #expect(request.allergens == ["sesame"])

        // Other spellings of allergens count; a plain ingredient doesn't.
        #expect(Allergen.named("Dairy") == .milk && Allergen.named("sulfites") == .sulphites && Allergen.named("tree nuts") == .nuts)
        #expect(Allergen.named("walnuts") == nil)
    }

    @Test("Changing the diet updates Discover at once")
    func dietChange() throws {
        let store = try LocalStore.inMemory()
        try store.saveProfile(profile(.noRestrictions))
        func discover() throws -> [Recipe] {
            let saved = try #require(store.profile)
            let items = RecipeDiscover.items(recipes, preferences: saved.preferences, allergies: saved.allergies)
            return RecipeDiscover.listed(items, meal: .all, preferences: saved.preferences).map(\.recipe)
        }
        #expect(try discover().contains { $0.contains.contains(.pork) })
        var edited = try #require(store.profile)
        edited.nutritionPreferences?.diet = .pescatarian
        try store.saveProfile(edited)
        let after = try discover()
        #expect(!after.isEmpty)
        #expect(!after.contains { !$0.contains.isDisjoint(with: Self.meat) })
    }
}

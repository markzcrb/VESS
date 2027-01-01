import SwiftUI

/// The pushes Nutrition's own screens share, by value on its stack's path.
enum NutritionRoute: Hashable {
    case favourites
    case myFoods
}

extension View {
    /// Registers Nutrition › Favourites and My foods for `day`.
    func nutritionDestinations(day: Date) -> some View {
        navigationDestination(for: NutritionRoute.self) { route in
            switch route {
            case .favourites: FavouritesView(day: day)
            case .myFoods: MyFoodsView(day: day)
            }
        }
    }
}

/// Nutrition › Favourites: the foods with a heart, as the Add sheet lists
/// them. Tapping one opens it in the Add sheet for the likely meal of now on
/// `day`; swipe left to take it out of Favourites (the heart does the same),
/// with Undo.
struct FavouritesView: View {
    let day: Date

    @Environment(LocalStore.self) private var store
    @Environment(FoodLogUndo.self) private var undo
    @State private var showError = false

    var body: some View {
        SavedFoodsList(collection: .favorites, day: day, title: "Foods you come back to.",
                       count: { Text("\($0) saved. Tap one to log it.") },
                       empty: Text("Tap the heart on a food to keep it here."), listIdentifier: "favourites.list",
                       emptyAction: (title: "Search foods", route: nil)) { food, open in
            VESSSwipeActions(onTap: open, actions: [
                VESSSwipeAction(title: "Remove", systemImage: "heart.slash", removesRow: true) { unfavourite(food) },
            ]) {
                SavedFoodRowLabel(food: food)
            }
            .accessibilityIdentifier("favourites.row.\(food.name)")
        }
        .vessDetailTitle("Favourites")
        .vessErrorAlert(isPresented: $showError)
    }

    /// Nothing is deleted: the food keeps its data, and Undo puts the heart
    /// back (Favourites sort by name, so it returns to its place).
    private func unfavourite(_ food: Food) {
        do {
            try store.setFavorite(false, for: food)
            undo.showDeleted(Text("Removed \(food.name) from Favourites")) { store in
                try store.setFavorite(true, for: food)
            }
        } catch {
            showError = true
        }
    }
}

/// Nutrition › My foods: the foods the user created, as the Add sheet lists
/// them. Tapping one opens it in the Add sheet; with none yet, Create a food
/// opens the sheet's create form. Foods can't be deleted anywhere yet, so
/// there's no swipe here.
struct MyFoodsView: View {
    let day: Date

    var body: some View {
        SavedFoodsList(collection: .mine, day: day, title: "Your own foods.",
                       count: { Text("\($0) foods. They stay on this iPhone.") },
                       empty: Text("Foods you create appear here."), listIdentifier: "myFoods.list",
                       emptyAction: (title: "Create a food", route: .createFood(barcode: nil)),
                       listAction: (title: "Create a food", route: .createFood(barcode: nil))) { food, open in
            Button(action: open) {
                SavedFoodRowLabel(food: food)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("myFoods.row.\(food.name)")
        }
        .vessDetailTitle("My foods")
    }
}

/// One saved collection as a pushed screen: the editorial title and the
/// count, then its foods as card rows (they fade and rise in), or the
/// empty state with its action, as Pantry's.
private struct SavedFoodsList<Row: View>: View {
    typealias Action = (title: LocalizedStringResource, route: FoodRoute?)

    let collection: FoodCollection
    let day: Date
    let title: LocalizedStringResource
    /// "3 saved. …", for the list's count; hidden when it's empty.
    let count: (Int) -> Text
    let empty: Text
    let listIdentifier: String
    /// The empty state's button; `nil` route opens the Add sheet on search.
    var emptyAction: Action?
    /// A secondary button below the list.
    var listAction: Action?
    /// A food's row; call `open` to open it in the Add sheet.
    @ViewBuilder let row: (Food, @escaping () -> Void) -> Row

    @Environment(LocalStore.self) private var store
    @State private var addFood: AddFoodRequest?

    private let calendar = Calendar.current

    var body: some View {
        let foods = collection.foods(in: store)
        ScrollView {
            VStack(alignment: .leading, spacing: VESSSpacing.section) {
                if foods.isEmpty {
                    // Pantry's empty state: the title, what goes here, the way to add.
                    VStack(alignment: .leading, spacing: VESSSpacing.lg) {
                        heading
                        empty
                            .vessTextStyle(.bodyM)
                            .foregroundStyle(VESSColor.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                        if let emptyAction {
                            Button(emptyAction.title) { open(emptyAction.route) }
                                .buttonStyle(.vessPrimary)
                                .padding(.top, VESSSpacing.xs)
                                .accessibilityIdentifier("\(listIdentifier).emptyAction")
                        }
                    }
                    .padding(.top, VESSSpacing.huge * 2)
                    // On the band's strong part, as the intro below.
                    .vessOnBand()
                    .vessRowAppear(index: 0)
                } else {
                    // One section, so Undo of the last food opens it as a row.
                    VStack(alignment: .leading, spacing: VESSSpacing.section) {
                        // The Health hub's intro: the title and the count under it.
                        VStack(alignment: .leading, spacing: VESSSpacing.md) {
                            heading
                            count(foods.count)
                                .vessTextStyle(.bodyM)
                                .foregroundStyle(VESSColor.secondaryText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        // The title and count sit on the band's strong part.
                        .vessOnBand()
                        .vessRowAppear(index: 0)
                        VStack(spacing: VESSSpacing.lg) {
                            // Each food its own card, as in the diary.
                            VESSRowGroup(staggered: true) {
                                ForEach(foods) { food in
                                    row(food) { open(.food(food)) }
                                }
                            }
                            .vessRowStyle(.cards)
                            if let listAction {
                                Button(listAction.title) { open(listAction.route) }
                                    .buttonStyle(.vessSecondary)
                                    .padding(.top, VESSSpacing.xs)
                                    .accessibilityIdentifier("\(listIdentifier).action")
                            }
                        }
                    }
                    .vessSwipeListTransition()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, VESSSpacing.screenInset)
            .padding(.top, VESSSpacing.md)
            .padding(.bottom, VESSSpacing.huge)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(listIdentifier)
        }
        .vessSwipeActionsGroup()
        .vessScreenBackground()
        .vessHidesTabBar()
        .sheet(item: $addFood) { request in
            AddSheet(request: request)
        }
    }

    private var heading: some View {
        Text(title)
            .vessTextStyle(.editorialL)
            .foregroundStyle(VESSColor.text)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    /// The Add sheet on Food for the likely meal of now on `day`, with
    /// `route` open on top of it (on search when there's none).
    private func open(_ route: FoodRoute?) {
        addFood = AddFoodRequest(meal: .likely(at: AppClock.now, calendar: calendar), day: day, type: .food, route: route)
    }
}

#if DEBUG
#Preview("Favourites") {
    NavigationStack { FavouritesView(day: AppClock.now) }
        .previewEnvironment(LocalStore.preview())
}

#Preview("My foods, empty") {
    NavigationStack { MyFoodsView(day: AppClock.now) }
        .previewEnvironment(LocalStore.preview(.profileOnly))
        .preferredColorScheme(.dark)
}
#endif

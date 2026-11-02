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
/// `day`; swipe left to take it out of Favourites (the heart does the same).
struct FavouritesView: View {
    let day: Date

    @Environment(LocalStore.self) private var store
    @State private var showError = false

    var body: some View {
        SavedFoodsList(collection: .favorites, day: day, empty: Text("Foods you star appear here."), listIdentifier: "favourites.list") { food, open in
            VESSSwipeToDelete(onTap: open, actionTitle: "Remove", onDelete: { unfavourite(food) }) {
                SavedFoodRowLabel(food: food)
            }
            .accessibilityIdentifier("favourites.row.\(food.name)")
        }
        .vessDetailTitle("Favourites")
        .vessErrorAlert(isPresented: $showError)
    }

    private func unfavourite(_ food: Food) {
        do { try store.setFavorite(false, for: food) } catch { showError = true }
    }
}

/// Nutrition › My foods: the foods the user created, as the Add sheet lists
/// them. Tapping one opens it in the Add sheet; with none yet, Create a food
/// opens the sheet's create form. Foods can't be deleted anywhere yet, so
/// there's no swipe here.
struct MyFoodsView: View {
    let day: Date

    var body: some View {
        SavedFoodsList(collection: .mine, day: day, empty: Text("Foods you create appear here."), listIdentifier: "myFoods.list",
                       emptyAction: (title: "Create a food", route: .createFood(barcode: nil))) { food, open in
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

/// One saved collection as a pushed screen: the hairline list of its foods
/// (rows fade and rise in), or the empty line with an optional action.
private struct SavedFoodsList<Row: View>: View {
    let collection: FoodCollection
    let day: Date
    let empty: Text
    let listIdentifier: String
    var emptyAction: (title: LocalizedStringResource, route: FoodRoute)?
    /// A food's row; call `open` to open it in the Add sheet.
    @ViewBuilder let row: (Food, @escaping () -> Void) -> Row

    @Environment(LocalStore.self) private var store
    @State private var addFood: AddFoodRequest?

    private let calendar = Calendar.current

    var body: some View {
        let foods = collection.foods(in: store)
        ScrollView {
            VStack(alignment: .leading, spacing: VESSSpacing.xl) {
                if foods.isEmpty {
                    VStack(alignment: .leading, spacing: VESSSpacing.lg) {
                        empty
                            .vessTextStyle(.bodyS)
                            .foregroundStyle(VESSColor.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                        if let emptyAction {
                            Button(String(localized: emptyAction.title)) { open(emptyAction.route) }
                                .buttonStyle(.vessSecondary)
                                .accessibilityIdentifier("myFoods.create")
                        }
                    }
                } else {
                    VESSRowGroup(staggered: true) {
                        ForEach(foods) { food in
                            row(food) { open(.food(food)) }
                        }
                    }
                    .vessHairlineBottom()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, VESSSpacing.screenInset)
            .padding(.top, VESSSpacing.md)
            .padding(.bottom, VESSSpacing.huge)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(listIdentifier)
        }
        .vessScreenBackground()
        .vessHidesTabBar()
        .sheet(item: $addFood) { request in
            AddSheet(request: request)
        }
    }

    /// The Add sheet on Food for the likely meal of now on `day`, with
    /// `route` open on top of it.
    private func open(_ route: FoodRoute) {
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

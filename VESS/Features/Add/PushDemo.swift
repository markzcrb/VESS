import SwiftUI

#if DEBUG
/// `-pushDemo`: opens Add and pushes and pops Create a food, a recent food,
/// Drinks › all drinks and Custom amount on a timer, the same pushes a tap
/// makes, so the simulator can be recorded frame by frame without UI test
/// automation in the picture.
enum PushDemo {
    static var isOn: Bool { ProcessInfo.processInfo.arguments.contains("-pushDemo") }

    /// Each sequence runs once per launch, in a task of its own: a `.task`
    /// on a view that disappears during a push would be cancelled (and its
    /// sleeps would return at once).
    static var startedFood = false
    static var startedDrink = false

    static func wait(_ seconds: Double = 1.5) async {
        try? await Task.sleep(for: .seconds(seconds))
    }

    /// `-openDrinksDay`: opens Add on Drink and pushes Today's drinks, so
    /// the page can be sampled with no UI test attached.
    static var opensDrinksDay: Bool { ProcessInfo.processInfo.arguments.contains("-openDrinksDay") }
    static var openedDrinksDay = false

    /// `-openMoreDrinks`: opens Add on Drink and pushes Drinks (More…).
    static var opensMoreDrinks: Bool { ProcessInfo.processInfo.arguments.contains("-openMoreDrinks") }
    static var openedMoreDrinks = false
}

/// Card-row captures: arguments that open a screen or fill a search field.
enum CaptureFlags {
    /// `-captureQuery <text>`: the Add sheet's food search and Add
    /// ingredient start with this query.
    static var query: String {
        value(after: "-captureQuery") ?? ""
    }

    /// `-captureAddType <type>`: opens Add on that type (`supplements`).
    static var addType: AddType? {
        value(after: "-captureAddType").flatMap(AddType.init(rawValue:))
    }

    /// `-captureEditDrink` with `-captureAddType drink -openDrinksDay`:
    /// Today's drinks opens Edit drink on its newest drink.
    static var opensEditDrink: Bool { ProcessInfo.processInfo.arguments.contains("-captureEditDrink") }
    static var openedEditDrink = false

    /// `-captureNutritionRoute favourites|myFoods`: Nutrition › that screen.
    static var nutritionRoute: NutritionRoute? {
        switch value(after: "-captureNutritionRoute") {
        case "favourites": .favourites
        case "myFoods": .myFoods
        default: nil
        }
    }

    /// `-captureCreateFood` with `-captureAdd`: the Add sheet pushes Create a food.
    static var opensCreateFood: Bool { ProcessInfo.processInfo.arguments.contains("-captureCreateFood") }
    static var openedCreateFood = false

    /// `-captureNewDrink` with `-captureAddType drink -openMoreDrinks`:
    /// Drinks pushes New drink with Save as my drink on (its name field).
    static var opensNewDrink: Bool { ProcessInfo.processInfo.arguments.contains("-captureNewDrink") }

    /// `-captureAddIngredient`: Add ingredient over the app.
    static var opensAddIngredient: Bool { ProcessInfo.processInfo.arguments.contains("-captureAddIngredient") }
    /// `-captureAddToSlot`: Plan's Add to dinner over the app.
    static var opensAddToSlot: Bool { ProcessInfo.processInfo.arguments.contains("-captureAddToSlot") }

    /// `-capturePickIngredient` with `-captureSheet addIngredient
    /// -captureQuery <text>`: Add ingredient picks the first generic food
    /// found, so its amount card shows. Nothing is added.
    static var picksIngredient: Bool { ProcessInfo.processInfo.arguments.contains("-capturePickIngredient") }

    /// `-captureRecipeNew` with `-captureRecipeEditor`: the editor on a new,
    /// empty recipe. Nothing is saved unless Save is tapped.
    static var opensNewRecipe: Bool { ProcessInfo.processInfo.arguments.contains("-captureRecipeNew") }
    /// `-captureRecipeEditorBottom`: the recipe editor opens scrolled to
    /// its end (Method and the per-serving card).
    static var recipeEditorAnchor: UnitPoint? {
        ProcessInfo.processInfo.arguments.contains("-captureRecipeEditorBottom") ? .bottom : nil
    }

    private static func value(after flag: String) -> String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: flag), index + 1 < arguments.count else { return nil }
        return arguments[index + 1]
    }
}

/// `-headerTrace`: every sheet header appends its title and its top edge
/// (global, in points) to `path` on every layout pass, from its first
/// frame through the push to its last, so a UI test can check the header
/// never moves.
struct VESSHeaderTrace: ViewModifier {
    static let path = "/tmp/vess-header-trace.txt"
    static var isOn: Bool { ProcessInfo.processInfo.arguments.contains("-headerTrace") }

    let title: LocalizedStringResource

    func body(content: Content) -> some View {
        if Self.isOn {
            content.onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { y in
                Self.append("\(String(localized: title))\t\(y)\n")
            }
        } else {
            content
        }
    }

    private static func append(_ line: String) {
        let url = URL(fileURLWithPath: path)
        if let handle = try? FileHandle(forWritingTo: url) {
            handle.seekToEndOfFile()
            handle.write(Data(line.utf8))
            try? handle.close()
        } else {
            try? Data(line.utf8).write(to: url)
        }
    }
}
#endif

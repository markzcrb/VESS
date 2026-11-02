#if DEBUG
import Foundation
import SwiftUI

/// `-siteCaptures`: what the scanner's camera area shows instead of a feed,
/// a soft, out-of-focus supermarket shelf of packs. Drawn, not a photo.
struct SiteCapturesShelfStill: View {
    /// Pack colours, muted, left to right.
    private static let packs: [Color] = [
        Color(red: 0.78, green: 0.52, blue: 0.30), Color(red: 0.86, green: 0.80, blue: 0.62),
        Color(red: 0.42, green: 0.30, blue: 0.24), Color(red: 0.90, green: 0.74, blue: 0.36),
        Color(red: 0.55, green: 0.62, blue: 0.48), Color(red: 0.82, green: 0.36, blue: 0.28),
        Color(red: 0.92, green: 0.88, blue: 0.80),
    ]

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width, height = proxy.size.height
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: [Color(white: 0.32), Color(white: 0.18)], startPoint: .top, endPoint: .bottom)
                // Two shelves of packs, the upper one partly out of frame.
                ForEach(0..<2, id: \.self) { row in
                    let shelfY = height * (row == 0 ? 0.38 : 0.92)
                    ForEach(0..<Self.packs.count, id: \.self) { index in
                        let packWidth = width / 5.2
                        let packHeight = height * (0.42 + 0.06 * Double((index + row) % 3))
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Self.packs[(index + row * 3) % Self.packs.count])
                            .frame(width: packWidth, height: packHeight)
                            .offset(x: -packWidth * 0.4 + Double(index) * packWidth * 1.05, y: shelfY - packHeight)
                    }
                    Rectangle().fill(Color(white: 0.85))
                        .frame(width: width, height: height * 0.035)
                        .offset(y: shelfY)
                }
            }
            .blur(radius: 14)
            .overlay(Color.black.opacity(0.18))
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

/// `-siteCaptures`: the umeva.app screenshots (VESSUITests/SiteCapturesUITests,
/// Redesign/Captures/site). Used together with `-seedSampleData -demoClock`,
/// it turns the sample data into one fictional persona, Alex, with a full
/// week: today's breakfast, lunch and a snack, a flat white and water, a
/// short walk, a 7 h 12 night; twelve days of meals before it (four dinners
/// later in the evening, before shorter nights, so Sleep's pattern card has
/// something real to find); a pantry; lunch and dinner planned for the week,
/// which also builds the grocery list; and an alcohol-free streak.
///
/// DEBUG only: scripts/check-release.py fails if "-siteCaptures" is in a
/// Release binary. No real people and no email addresses.
nonisolated enum SiteCaptures {
    static var isOn: Bool { ProcessInfo.processInfo.arguments.contains("-siteCaptures") }

    static let personaName = "Alex"

    /// Days whose dinner is at about 21:40 instead of about 19:30: the evenings
    /// before nights -6, -4, -3 and -1, which are the shorter ones in the
    /// demo sleep (6 h 55, 6 h 40, 7 h 10, 6 h 38).
    static let lateDinnerOffsets: Set<Int> = [-7, -5, -4, -2]

    /// The product check's product: Chocapic Cereals as Open Food Facts has
    /// it (fetched 2 November 2026, product 7613034626844), mapped by the
    /// app's own mapper, so the peek and the detail show a real product.
    static let product: ProductFacts? = OpenFoodFactsMapper.productFacts(from: [
        "code": "7613034626844",
        "product_name": "Céréales Chocapic", "product_name_en": "Chocapic Cereals",
        "brands": "Nestlé, Chocapic", "quantity": "430 g",
        "serving_size": "30 g", "serving_quantity": 30,
        "nutriscore_grade": "c", "nova_group": 4,
        "additives_tags": ["en:e322"],
        "allergens_tags": ["en:gluten"], "traces_tags": ["en:milk", "en:nuts"],
        "ingredients_analysis_tags": ["en:palm-oil", "en:maybe-vegan", "en:maybe-vegetarian"],
        "ingredients_text_en": "whole wheat 35.0%, chocolate powder 22.5% (cocoa powder), wheat flour 17.0%, cornmeal, glucose syrup, barley malt extract (barley, malted barley), contains sunflower and/or palm oil, emulsifier, natural flavours, iron, vitamins b3, b5, d, b6, b1, b2 and b9, may contain milk and nuts.",
        "categories_tags": ["en:plant-based-foods-and-beverages", "en:plant-based-foods", "en:breakfasts", "en:cereals-and-potatoes",
                            "en:cereals-and-their-products", "en:breakfast-cereals", "en:chocolate-cereals"],
        "countries_tags": ["en:france", "en:switzerland"],
        "nutriments": ["energy-kcal_100g": 388, "proteins_100g": 8.8, "carbohydrates_100g": 73.6, "fat_100g": 4.8,
                       "saturated-fat_100g": 2, "sugars_100g": 22.4, "fiber_100g": 7.5, "salt_100g": 0.22],
    ], code: nil, retrievedAt: AppClock.now)

    /// What the persona adds to `store.seed(data)`.
    static func seed(into store: LocalStore, data: MockData, now: Date, calendar: Calendar) throws {
        let today = calendar.startOfDay(for: now)
        func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: today) ?? today }
        func at(_ hour: Int, _ minute: Int, _ offset: Int = 0) -> Date {
            calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day(offset)) ?? day(offset)
        }
        guard let profile = store.profile else { return }

        // The morning coffee: a flat white at 08:20.
        let flatWhite = DrinkPreset.flatWhite.drink(name: "Flat white")
        try store.add(flatWhite.log(userID: profile.id, volumeMilliliters: 240, at: at(8, 20)))

        // Lunch and dinner from Monday to Sunday, recipes that suit Alex
        // (the app's own check), never the same one twice. Tonight's dinner
        // is already planned in the sample data.
        let week = calendar.dateInterval(of: .weekOfYear, for: today)?.start ?? today
        let candidates = MockData.catalogRecipes
            .sorted { $0.id < $1.id }
            .map(MealSuggestions.Candidate.init(recipe:))
            .filter { MealSuggestions.suits($0, profile: profile) }
        var used = Set(store.plannedMeals(from: week, to: week.addingTimeInterval(7 * 86_400)).map(\.name))
        for index in 0..<7 {
            let date = calendar.date(byAdding: .day, value: index, to: week) ?? week
            for meal in [MealType.lunch, .dinner] {
                if store.plannedMeals(from: date, to: date.addingTimeInterval(86_400)).contains(where: { $0.mealType == meal }) { continue }
                guard let pick = candidates.first(where: { ($0.mealType == nil || $0.mealType == meal) && !used.contains($0.name) }) else { continue }
                used.insert(pick.name)
                try store.save(PlannedMeal(candidate: pick, day: date, meal: meal, now: day(-2), calendar: calendar))
            }
        }

        // Alcohol-free for 23 days, aiming for 30, with daily check-ins.
        let tracker = SoberTracker(
            id: UUID(), kind: .alcohol, customName: nil, startDate: day(-23), goalDays: 30,
            costPerUnit: 4.5, unitName: "drink", baselinePerWeek: 6, reason: nil,
            checkInTime: DateComponents(hour: 21, minute: 0), createdAt: day(-23)
        )
        try store.save(tracker)
        let moods: [SoberEvent.Mood] = [.easy, .okay, .easy, .easy, .hard, .okay, .easy]
        for offset in -23 ... -1 {
            try store.save(SoberEvent(id: UUID(), trackerID: tracker.id, date: at(21, 5, offset), kind: .checkIn(moods[(-offset) % moods.count])))
        }
        try store.save(SoberEvent(id: UUID(), trackerID: tracker.id, date: at(19, 40, -9), kind: .craving(note: nil)))
    }
}
#endif

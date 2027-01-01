import SwiftUI

/// Nutrition › Nutrients: the day's vitamins, minerals and the rest of the
/// label, with % of the EU NRV and bars; the 7- and 30-day averages with
/// UMEVA+. Foods without data for a nutrient make it "partial", never 0.
struct NutrientsView: View {
    let day: Date

    @Environment(LocalStore.self) private var store
    @Environment(PlanStore.self) private var plan
    @Environment(GenericFoodDatabase.self) private var usda
    @State private var range: Range = .day
    @State private var showsPlus = false

    private let calendar = Calendar.current

    enum Range: Hashable {
        case day, week, month

        var days: Int {
            switch self {
            case .day: 1
            case .week: 7
            case .month: 30
            }
        }
    }

    var body: some View {
        let isLocked = range != .day && !plan.isPlus
        let (facts, days) = totals(range)
        ScrollView {
            VStack(alignment: .leading, spacing: VESSSpacing.xl) {
                VESSSegmented(selection: $range, options: [(.day, "Day"), (.week, "7 days"), (.month, "30 days")])
                    .accessibilityIdentifier("nutrients.range")
                // What sits right under the segments is on the band's strong part.
                if isLocked {
                    locked
                        .vessOnBand()
                } else if days == 0 {
                    Text(range == .day ? "Nothing logged on this day yet." : "Nothing logged in these days yet.")
                        .vessTextStyle(.bodyM)
                        .foregroundStyle(VESSColor.secondaryText)
                        .vessOnBand()
                } else {
                    NutritionFactsBasis(text: basis(days))
                        .vessOnBand()
                    NutritionFactsList(facts: facts, showsBars: true)
                    Text("From the foods and drinks you logged. Supplements not included. Estimates, not medical advice.")
                        .vessTextStyle(.caption)
                        .foregroundStyle(VESSColor.tertiaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HowItsCalculatedLink(anchor: .nutrients)
            }
            .padding(.horizontal, VESSSpacing.screenInset)
            .vessContentTop(VESSSpacing.md)
            .padding(.bottom, VESSSpacing.huge)
        }
        .vessScreenBackground()
        .vessDetailTitle("Nutrients")
        .vessHidesTabBar()
        .fullScreenCover(isPresented: $showsPlus) { VESSPlusView() }
        // Drinks' vitamins and minerals come from the USDA table.
        .task { await usda.load() }
    }

    /// "Today" / the day, or "Average per day, of 6 days with meals logged".
    private func basis(_ days: Int) -> Text {
        switch range {
        case .day: calendar.isDate(day, inSameDayAs: AppClock.now) ? Text("Today") : Text(day, format: .dateTime.weekday(.wide).day().month(.wide))
        default: Text("Average per day, of ^[\(days) day](inflect: true) with food or drinks logged")
        }
    }

    private var locked: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.md) {
            Text("7- and 30-day nutrient averages are part of UMEVA+.")
                .vessTextStyle(.bodyM)
                .foregroundStyle(VESSColor.text)
                .fixedSize(horizontal: false, vertical: true)
            Button("See UMEVA+") { showsPlus = true }
                .buttonStyle(.vessSecondary)
                .accessibilityIdentifier("nutrients.plus")
        }
    }

    /// The range's total (one day) or average per day with meals logged,
    /// and how many days with meals it covers.
    private func totals(_ range: Range) -> (NutritionFacts, Int) {
        let end = calendar.startOfDay(for: day)
        var items: [NutritionFacts] = []
        var days = 0
        for offset in 0..<range.days {
            guard let date = calendar.date(byAdding: .day, value: -offset, to: end) else { continue }
            let entries = store.foodEntries(on: date, calendar: calendar)
            // Drinks with nutrition data (milk, juice, smoothies…): energy and
            // sugars as logged, and vitamins and minerals from their USDA food.
            let drinks = store.hydrationLogs(on: date, calendar: calendar).compactMap { $0.nutrients(usda: usda.food(ndb:)) }
            guard !entries.isEmpty || !drinks.isEmpty else { continue }
            days += 1
            items += entries.map(\.nutrition)
            items += drinks
        }
        let total = NutrientTotals.total(items)
        return (range == .day ? total : NutrientTotals.average(total, days: days), days)
    }
}

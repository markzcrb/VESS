import SwiftUI

/// A food's details: where its data comes from, a portion to log, and the
/// resulting nutrition. Pushed inside `FoodSearchSheet`.
struct FoodDetailView: View {
    @Environment(LocalStore.self) private var store
    @Environment(FoodLookupService.self) private var lookup
    @Environment(FoodLogUndo.self) private var undo
    @Environment(PriceStore.self) private var prices

    let food: Food
    let day: Date
    @Binding var meal: MealType
    let onLogged: () -> Void
    /// A "Product check" row for foods with a barcode; off when this detail
    /// was opened from a check (Log it).
    var showsProductCheck = true

    @State private var option: ServingOption
    @State private var countText: String
    /// Counts − and + taps, for their selection tick (typing doesn't tick).
    @State private var amountSteps = 0
    @State private var showError = false
    @State private var productCheck: ProductCheckResult?
    @State private var isCheckingProduct = false
    @State private var checkError: FoodProviderError?
    @FocusState private var isAmountFocused: Bool

    private let calendar = Calendar.current

    init(food: Food, day: Date, meal: Binding<MealType>, onLogged: @escaping () -> Void, showsProductCheck: Bool = true) {
        self.food = food
        self.day = day
        self._meal = meal
        self.onLogged = onLogged
        self.showsProductCheck = showsProductCheck
        let portion = food.defaultPortion
        _option = State(initialValue: portion.option)
        _countText = State(initialValue: VESSFormat.quantity(portion.count))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: VESSSpacing.section) {
                // The brand, name, source and kcal sit on the band's strong part.
                header
                    .vessOnBand()
                // The bars' targets reach into the band's strong part too.
                macros
                    .vessOnBand()
                serving
                ProductPriceLine(item: priceItem, grams: priceGrams, amountText: amountText)
                details
                nutritionFacts
                if !food.allergens.isEmpty {
                    Text("Contains \(food.allergens.sorted { $0.rawValue < $1.rawValue }.map { String(localized: $0.title) }.formatted(.list(type: .and)))")
                        .vessTextStyle(.bodyS)
                        .foregroundStyle(VESSColor.secondaryText)
                }
                if food.source == .openFoodFacts {
                    attribution
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, VESSSpacing.screenInset)
            .padding(.top, VESSSpacing.xs)
            .padding(.bottom, VESSSpacing.xl)
        }
        .scrollDismissesKeyboard(.interactively)
        .vessScreenBackground()
        .vessBottomAction(background: VESSColor.background) { addBar }
        .vessDetailTitle("Food")
        .vessHeaderAccessory { favoriteButton }
        // Saved after the push settles: the write refreshes every view that
        // reads the store (Today and the root behind the sheet), which made
        // the push stutter. Leaving early saves it straight away.
        .task {
            try? await Task.sleep(for: .milliseconds(600))
            lookup.cache(food)
        }
        .task(id: priceGrams) { await prices.load([PriceLine(item: priceItem, grams: priceGrams)]) }
        .vessErrorAlert(isPresented: $showError, retry: add)
        .vessKeyboardDoneButton()
        .sheet(item: $productCheck) { result in
            ProductCheckView(result: result, day: day, meal: $meal, onLogged: onLogged)
        }
    }

    // MARK: Sections

    /// Brand kicker, name, where the data comes from, and the big kcal.
    private var header: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.lg) {
            VStack(alignment: .leading, spacing: VESSSpacing.xs) {
                if let brand = food.brand {
                    Text(brand)
                        .vessTextStyle(.labelCapsS)
                        .foregroundStyle(VESSColor.tertiaryText)
                }
                Text(verbatim: food.displayName)
                    .vessTextStyle(.titleL)
                    .foregroundStyle(VESSColor.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                // The honest source, never "verified".
                Text(food.provenanceText)
                    .vessTextStyle(.caption)
                    .foregroundStyle(VESSColor.tertiaryText)
            }
            if nutrition.isReported(.calories) {
                VESSMetric(
                    value: Text(VESSFormat.calories(nutrition.calories)),
                    context: Text("kcal · \(amountText)"),
                    style: .displayL,
                    contextStyle: .bodyM
                )
                .foregroundStyle(VESSColor.text)
                .vessNumericText(value: nutrition.calories)
                .accessibilityElement(children: .combine)
            } else {
                Text("Calories not reported")
                    .vessTextStyle(.bodyM)
                    .foregroundStyle(VESSColor.secondaryText)
            }
        }
    }

    /// Grey is what's logged on this day; the hue is what this portion adds.
    private var macros: some View {
        var logged = store.foodEntries(on: day, calendar: calendar).totalNutrition
        // Drinks linked to a USDA food (milk, juice…) count, as on Macros.
        let drinkMacros = store.hydrationLogs(on: day, calendar: calendar).macroTotals
        logged.proteinGrams += drinkMacros.protein
        logged.carbohydrateGrams += drinkMacros.carbs
        logged.fatGrams += drinkMacros.fat
        let targets = store.profile?.nutritionTargets
        return VStack(alignment: .leading, spacing: VESSSpacing.lg) {
            macroBar("Protein", .protein, adding: nutrition.proteinGrams, logged: logged.proteinGrams, target: targets?.proteinGrams ?? 0, metric: .protein)
            macroBar("Carbs", .carbohydrates, adding: nutrition.carbohydrateGrams, logged: logged.carbohydrateGrams, target: targets?.carbohydrateGrams ?? 0, metric: .carbs)
            macroBar("Fat", .fat, adding: nutrition.fatGrams, logged: logged.fatGrams, target: targets?.fatGrams ?? 0, metric: .fat)
            Text(calendar.isDate(day, inSameDayAs: AppClock.now)
                 ? "Grey is what you've logged today. Colour is what this adds."
                 : "Grey is what you logged that day. Colour is what this adds.")
                .vessTextStyle(.caption)
                .foregroundStyle(VESSColor.tertiaryText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, VESSSpacing.xs)
        }
    }

    private func macroBar(
        _ name: LocalizedStringResource,
        _ nutrient: CoreNutrient,
        adding: Double,
        logged: Double,
        target: Double,
        metric: VESSMetricKind
    ) -> some View {
        guard nutrition.isReported(nutrient) else {
            return VESSMacroBar(name: name, value: String(localized: "Not reported"), target: "", logged: target > 0 ? logged / target : 0, adding: 0, metric: metric)
        }
        let total = "\(VESSFormat.grams(logged + adding))"
        return VESSMacroBar(
            name: name,
            value: "+\(VESSFormat.grams(adding))\u{00A0}g",
            target: target > 0 ? "→\u{00A0}\(total) / \(VESSFormat.grams(target))\u{00A0}g" : "→\u{00A0}\(total)\u{00A0}g",
            logged: target > 0 ? logged / target : 0,
            adding: target > 0 ? adding / target : 0,
            metric: metric
        )
    }

    /// Serving chips, the amount with − and +, and its nutrition, in one
    /// card (`VESSAmountCard`).
    private var serving: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.md) {
            VESSSectionHeader(title: "Serving")
            VESSAmountCard(
                canDecrease: (portion?.count ?? 0) > stepSize,
                decrease: { step(by: -1) },
                increase: { step(by: 1) }
            ) {
                ForEach(servingChoices) { choice in
                    VESSChip(title: choice.title, isSelected: selectedChoice == choice) {
                        select(choice)
                    }
                }
                VESSChip(title: "Custom", isSelected: selectedChoice == nil) {
                    selectCustom()
                }
            } amount: {
                HStack(alignment: .firstTextBaseline, spacing: VESSSpacing.xxs) {
                    // No placeholder, so the field is as wide as the number.
                    TextField(text: $countText) { EmptyView() }
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.center)
                        .vessTextStyle(.displayM)
                        .foregroundStyle(VESSColor.text)
                        .fixedSize()
                        // At least 44 pt to tap, however short the number.
                        .frame(minWidth: VESSHitTarget.minimum, minHeight: VESSHitTarget.minimum)
                        .contentShape(Rectangle())
                        .focused($isAmountFocused)
                        .accessibilityLabel(Text("Amount in \(Text(unitLabel))"))
                        .accessibilityIdentifier("foodDetail.amount")
                    Text(unitLabel)
                        .vessTextStyle(.bodyM)
                        .foregroundStyle(VESSColor.secondaryText)
                }
            } footer: {
                // Lines only when they apply; with none the card has no footer gap.
                if let portion, !portion.option.isBaseUnit {
                    Text(portion.text(unit: food.servingUnit))
                        .vessTextStyle(.caption)
                        .foregroundStyle(VESSColor.tertiaryText)
                }
                if portion != nil, [CoreNutrient.calories, .protein, .carbohydrates, .fat].allSatisfy(nutrition.isReported) {
                    Text("\(VESSFormat.calories(nutrition.calories))\u{00A0}kcal · \(VESSFormat.grams(nutrition.proteinGrams))\u{00A0}g protein · \(VESSFormat.grams(nutrition.carbohydrateGrams))\u{00A0}g carbs · \(VESSFormat.grams(nutrition.fatGrams))\u{00A0}g fat")
                        .vessNumericText(value: nutrition.calories)
                }
            }
            .vessHaptic(.selection, trigger: amountSteps)
        }
    }

    /// "Logged as Dinner · 19:30", "Per 100 g", then any extra nutrients.
    private var details: some View {
        VESSRowGroup {
            Menu {
                Picker("Meal", selection: $meal) {
                    ForEach(MealType.dayOrder) { meal in
                        Text(meal.title).tag(meal)
                    }
                }
            } label: {
                VESSListRow(
                    systemImage: "clock",
                    title: Text("Logged as"),
                    value: Text("\(Text(meal.title)) · \(VESSFormat.time(logTime))")
                )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("mealPicker")

            if let per100 {
                VESSListRow(systemImage: "info.circle", title: Text(per100.title), value: per100.value, showsChevron: false)
            }

            if showsProductCheck, let barcode = food.barcode {
                Button { Task { await openProductCheck(barcode) } } label: {
                    VESSListRow(
                        systemImage: "barcode.viewfinder",
                        title: Text("Product check"),
                        subtitle: checkError.map { Text(BarcodeLookupView.message(for: $0)) },
                        subtitleLineLimit: 3
                    ) {
                        if isCheckingProduct { ProgressView() }
                    }
                }
                .buttonStyle(.plain)
                .disabled(isCheckingProduct)
                .accessibilityIdentifier("food.productCheck")
            }
        }
        // One card per row.
        .vessRowStyle(.cards)
    }

    /// The product check (C02) for this barcode: fresh, or the saved one
    /// offline; otherwise the existing message under the row.
    private func openProductCheck(_ barcode: String) async {
        isCheckingProduct = true
        checkError = nil
        switch await lookup.productCheck(barcode: barcode) {
        case .success(let check):
            productCheck = ProductCheckResult(check, barcode: barcode, profile: store.profile)
        case .failure(let error):
            checkError = error
        }
        isCheckingProduct = false
    }

    /// The full label for the amount above: fibre and sugars, the fats,
    /// cholesterol, salt and sodium, then vitamins and minerals (folded).
    private var nutritionFacts: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.md) {
            VESSSectionHeader(title: "Nutrition facts")
            NutritionFactsBasis(text: Text("For \(amountText)"))
            NutritionFactsList(facts: nutrition, folded: [.vitamins, .minerals])
        }
        // Bold and in sentence case, as the label's section headers.
        .vessSentenceCaseHeaders()
        .accessibilityIdentifier("food.nutritionFacts")
    }

    private var attribution: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
            Text(OpenFoodFactsClient.attribution)
                .vessTextStyle(.caption)
                .foregroundStyle(VESSColor.tertiaryText)
                .fixedSize(horizontal: false, vertical: true)
            if let url = food.sourceInfo?.url {
                Link("View or correct this product on Open Food Facts", destination: url)
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.accent)
            }
        }
    }

    private var addBar: some View {
        VStack(spacing: VESSSpacing.xs) {
            if !food.nutrition.canBeLogged {
                Text("This product doesn't list calories, so it can't be logged. Create it as your own food instead.")
                    .vessTextStyle(.caption)
                    .foregroundStyle(VESSColor.secondaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button(action: add) {
                if portion != nil, food.nutrition.canBeLogged {
                    Text("\(Text(meal.addTitle)) · \(VESSFormat.calories(nutrition.calories))\u{00A0}kcal")
                        .vessNumericText(value: nutrition.calories)
                } else {
                    Text(meal.addTitle)
                }
            }
            .buttonStyle(.vessPrimary)
            .disabled(portion == nil || !food.nutrition.canBeLogged)
            .accessibilityIdentifier("foodDetail.add")
        }
    }

    private var favoriteButton: some View {
        let isFavorite = store.favoriteFoodIDs().contains(food.id)
        return Button {
            try? store.setFavorite(!isFavorite, for: food)
        } label: {
            Image(systemName: isFavorite ? "heart.fill" : "heart")
                .foregroundStyle(VESSColor.text)
                .frame(width: VESSHitTarget.minimum, height: VESSHitTarget.minimum)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(isFavorite ? "Remove from favorites" : "Add to favorites")
        .accessibilityIdentifier("foodDetail.favorite")
        .vessHaptic(.selection, trigger: isFavorite)
    }

    // MARK: Values

    private var portion: Portion? {
        guard let count = VESSFormat.number(from: countText), count > 0, count <= 10_000 else { return nil }
        return Portion(option: option, count: count)
    }

    private var nutrition: NutritionFacts {
        food.nutrition(forQuantity: (portion ?? food.defaultPortion).baseAmount)
    }

    /// What prices price this food as: its barcode or USDA number.
    private var priceItem: PriceItem? { PriceRules.item(for: food) }

    /// The amount in grams (ml count as grams), for its price.
    private var priceGrams: Double? {
        switch food.servingUnit {
        case .gram, .milliliter: (portion ?? food.defaultPortion).baseAmount
        case .kilogram, .liter: (portion ?? food.defaultPortion).baseAmount * 1000
        default: nil
        }
    }

    /// "150 g" or "1 cup (198 g)": the amount the kcal refers to.
    private var amountText: String {
        (portion ?? food.defaultPortion).text(unit: food.servingUnit)
    }

    private var unitLabel: String {
        option.isBaseUnit
            ? String(localized: food.servingUnit.abbreviation)
            : "× \(option.label)"
    }

    /// One serving chip: a named portion ("1 fillet") or a round base amount ("100 g").
    private struct ServingChoice: Identifiable, Equatable {
        let option: ServingOption
        let count: Double
        let title: LocalizedStringResource
        var id: String { "\(option.id)|\(count)" }

        static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
    }

    private var servingChoices: [ServingChoice] {
        var choices = (food.servingOptions ?? []).map {
            ServingChoice(option: $0, count: 1, title: "\($0.label)")
        }
        // "100 g" for foods measured in grams or millilitres.
        if [.gram, .milliliter].contains(food.servingUnit) {
            let base = ServingOption.baseUnit(food.servingUnit)
            let abbreviation = String(localized: food.servingUnit.abbreviation)
            choices.insert(ServingChoice(option: base, count: 100, title: "100 \(abbreviation)"), at: 0)
            if food.servingOptions?.isEmpty ?? true, food.servingSize > 0, food.servingSize != 100 {
                choices.append(ServingChoice(option: base, count: food.servingSize, title: "\(VESSFormat.quantity(food.servingSize)) \(abbreviation)"))
            }
        }
        return choices
    }

    /// The chip matching the current amount, or `nil` for Custom.
    private var selectedChoice: ServingChoice? {
        guard let portion else { return nil }
        return servingChoices.first { $0.option == portion.option && $0.count == portion.count }
    }

    private func select(_ choice: ServingChoice) {
        option = choice.option
        countText = VESSFormat.quantity(choice.count)
        isAmountFocused = false
    }

    /// Custom: the amount in the base unit, ready to type.
    private func selectCustom() {
        let base = (portion ?? food.defaultPortion).baseAmount
        option = .baseUnit(food.servingUnit)
        countText = VESSFormat.quantity(base)
        isAmountFocused = true
    }

    /// 10 g or ml at a time, or half a named portion.
    private var stepSize: Double {
        option.isBaseUnit ? ([.gram, .milliliter].contains(food.servingUnit) ? 10 : 1) : 0.5
    }

    private func step(by direction: Double) {
        let current = portion?.count ?? 0
        let next = max(stepSize, (current / stepSize).rounded() * stepSize + direction * stepSize)
        countText = VESSFormat.quantity(min(next, 10_000))
        amountSteps += 1
    }

    /// Per 100 g or ml, for foods measured that way.
    private var per100: (title: LocalizedStringResource, value: Text)? {
        guard [.gram, .milliliter].contains(food.servingUnit), food.nutrition.isReported(.calories) else { return nil }
        let facts = food.nutrition(forQuantity: 100)
        let title: LocalizedStringResource = "Per 100 \(String(localized: food.servingUnit.abbreviation))"
        guard facts.isReported(.protein) else {
            return (title, Text("\(VESSFormat.calories(facts.calories))\u{00A0}kcal"))
        }
        return (title, Text("\(VESSFormat.calories(facts.calories))\u{00A0}kcal · \(VESSFormat.quantity(facts.proteinGrams))\u{00A0}g protein"))
    }

    private var logTime: Date {
        meal.logTime(on: day, calendar: calendar)
    }

    private func add() {
        guard let profile = store.profile, let portion, food.nutrition.canBeLogged else { return }
        // A drink product (coffee, beer, soda…) is logged as a drink.
        if let drink = food.drink, let milliliters = priceGrams {
            let log = drink.log(of: food, milliliters: milliliters, userID: profile.id, at: logTime)
            do {
                try store.add(log)
                lookup.cache(food)
                undo.show(Text("Added to drinks")) { store in try store.deleteHydrationLog(id: log.id) }
                onLogged()
            } catch {
                showError = true
            }
            return
        }
        let entry = FoodLogEntry(userID: profile.id, food: food, portion: portion, mealType: meal, loggedAt: logTime)
        do {
            try store.add(entry)
            lookup.cache(food)
            undo.show([entry], meal: meal)
            onLogged()
        } catch {
            showError = true
        }
    }
}

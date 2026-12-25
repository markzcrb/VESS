import SwiftUI

/// Where the Add sheet's Food content can navigate.
enum FoodRoute: Hashable {
    case food(Food)
    /// A scanned code that wasn't found is saved with the new food.
    case createFood(barcode: String?)
    case barcode

    /// The pushed screen's sheet header title.
    var title: LocalizedStringResource {
        switch self {
        case .food: "Food"
        case .createFood: "Create a food"
        case .barcode: "Barcode"
        }
    }
}

/// Food in the Add sheet (05, 21): the meal selector, then saved foods when
/// idle and results while typing. Local results (starter catalog, your
/// foods, cached products) appear instantly and work offline; Open Food
/// Facts results are added below them when online. Tapping a food opens
/// its detail; its + button selects it, and the sticky bar logs every
/// selected food with its default portion.
struct FoodSearchHome: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(LocalStore.self) private var store
    @Environment(FoodLookupService.self) private var lookup
    @Environment(GenericFoodDatabase.self) private var generic
    @Environment(FoodLogUndo.self) private var undo
    @Environment(\.dismiss) private var dismiss

    let day: Date
    @Binding var meal: MealType
    @Binding var path: [FoodRoute]

    @State private var query = ""
    @State private var collection: FoodCollection
    @State private var online: OnlineState = .idle
    @State private var selected: [Food] = []
    @State private var showError = false
    @State private var showScanner = false
    /// Where to go once the scanner has closed.
    @State private var afterScanner: AfterScanner?
    @FocusState private var isSearchFocused: Bool

    private enum AfterScanner {
        case logged, typeNumber, searchByName
        case addManually(barcode: String)
    }

    private let calendar = Calendar.current

    init(day: Date, meal: Binding<MealType>, path: Binding<[FoodRoute]>, collection: FoodCollection) {
        self.day = day
        _meal = meal
        _path = path
        _collection = State(initialValue: collection)
        #if DEBUG
        _query = State(initialValue: CaptureFlags.query)
        #endif
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: VESSSpacing.xl) {
                mealSelector
                searchField
                if trimmedQuery.isEmpty {
                    collectionChips
                    actions
                    savedFoods
                } else {
                    results
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, VESSSpacing.screenInset)
            .vessContentTop(VESSSpacing.xs)
            .padding(.bottom, VESSSpacing.huge)
            // Every list on the page is card rows (the sheet sits on the
            // page background), so every header is the card-row header.
            .vessRowStyle(.cards)
        }
        .scrollDismissesKeyboard(.immediately)
        .safeAreaInset(edge: .bottom) {
            if !selected.isEmpty { selectionBar }
        }
        .animation(reduceMotion ? VESSMotion.reducedCrossfade : VESSMotion.selection, value: selected.count)
        .task(id: trimmedQuery) { await searchOnline() }
        // The USDA table, read once in the background for the search.
        .task { await generic.load() }
        .vessErrorAlert(isPresented: $showError, retry: addSelected)
        .fullScreenCover(isPresented: $showScanner, onDismiss: continueAfterScanner) {
            BarcodeScannerView(
                day: day,
                meal: $meal,
                onLogged: { closeScanner(then: .logged) },
                onTypeNumber: { closeScanner(then: .typeNumber) },
                onAddManually: { code in closeScanner(then: .addManually(barcode: code)) },
                onSearchByName: { closeScanner(then: .searchByName) }
            )
        }
    }

    private func closeScanner(then next: AfterScanner) {
        afterScanner = next
        showScanner = false
    }

    private func continueAfterScanner() {
        switch afterScanner {
        case .logged: dismiss()
        case .typeNumber: path.append(.barcode)
        case .addManually(let code): path.append(.createFood(barcode: code))
        case .searchByName: isSearchFocused = true
        case nil: break
        }
        afterScanner = nil
    }

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: Header

    /// "To dinner ⌄ · Today · 19:30", shared with Quick add.
    private var mealSelector: some View {
        AddMealSelector(meal: $meal, day: day, calendar: calendar)
    }

    private var searchField: some View {
        HStack(spacing: VESSSpacing.sm) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(VESSColor.secondaryText)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .accessibilityHidden(true)
            // The placeholder is drawn here: the system one is under 4.5:1,
            // and a custom prompt loses the scaled font at large sizes.
            TextField("Search foods or brands", text: $query, prompt: Text(verbatim: ""))
                .vessTextStyle(.bodyM)
                .foregroundStyle(VESSColor.text)
                .background(alignment: .leading) {
                    if query.isEmpty {
                        Text("Search foods or brands")
                            .vessTextStyle(.bodyM)
                            .foregroundStyle(VESSColor.tertiaryText)
                            .lineLimit(1)
                            .accessibilityHidden(true)
                    }
                }
                .focused($isSearchFocused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .accessibilityIdentifier("foodSearch.query")
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(VESSColor.tertiaryText)
                        .frame(minWidth: VESSHitTarget.minimum, minHeight: VESSHitTarget.minimum)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
            Rectangle()
                .fill(VESSColor.divider)
                .frame(width: 1, height: VESSSpacing.xl)
                .accessibilityHidden(true)
            Button {
                showScanner = true
            } label: {
                Image(systemName: "barcode")
                    .foregroundStyle(VESSColor.text)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .frame(minWidth: VESSHitTarget.minimum, minHeight: VESSHitTarget.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Scan a barcode")
            .accessibilityIdentifier("foodSearch.barcode")
        }
        .padding(.leading, VESSSpacing.md)
        .padding(.trailing, VESSSpacing.xxs)
        .frame(minHeight: VESSHitTarget.control)
        .background(VESSColor.fill, in: RoundedRectangle(cornerRadius: VESSRadius.control, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: VESSRadius.control, style: .continuous).strokeBorder(VESSColor.divider))
    }

    // MARK: Idle

    /// Bleeds off the edge rather than being cut at the margin (21).
    private var collectionChips: some View {
        VESSBleedingRow {
            HStack(spacing: VESSSpacing.xs) {
                ForEach(FoodCollection.allCases) { item in
                    VESSChip(title: item.title, isSelected: collection == item) {
                        collection = item
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("foodSearch.collection")
    }

    private var actions: some View {
        VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
            VESSSectionHeader(title: "Other ways to add")
            // Quick add, Photo and Cycle are tiles in the carousel now.
            VESSRowGroup {
                actionRow("Create a food", detail: "Save your own food or recipe", symbol: "square.and.pencil", route: .createFood(barcode: nil), identifier: "foodSearch.createFood")
            }
        }
    }

    private func actionRow(
        _ title: LocalizedStringKey,
        detail: LocalizedStringKey,
        symbol: String,
        route: FoodRoute,
        identifier: String
    ) -> some View {
        Button {
            path.append(route)
        } label: {
            VESSListRow(systemImage: symbol, title: Text(title), subtitle: Text(detail))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }

    private var savedFoods: some View {
        let foods = foods(in: collection)
        return VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
            VESSSectionHeader(title: collection.title)
            if foods.isEmpty {
                Text(collection.emptyText)
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, VESSSpacing.xs)
            } else {
                foodList(foods)
            }
        }
    }

    private func foods(in collection: FoodCollection) -> [Food] {
        collection.foods(in: store)
    }

    // MARK: Searching

    @ViewBuilder
    private var results: some View {
        let local = store.searchLocalFoods(trimmedQuery)
        VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
            VESSSectionHeader(title: "On this iPhone")
            if local.isEmpty {
                Text("No saved or common foods match \u{201C}\(trimmedQuery)\u{201D}.")
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                foodList(local)
            }
        }
        // USDA's generic foods after your own and the common ones, before
        // Open Food Facts; none that repeat a common food.
        let usda = Self.usdaResults(trimmedQuery, in: generic, excluding: Set(local.map(\.id)))
        if !usda.isEmpty {
            VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
                VESSSectionHeader(title: "Generic foods · USDA")
                foodList(usda)
            }
            .accessibilityIdentifier("foodSearch.usda")
        }
        onlineSection(excluding: Set((local + usda).map(\.id)))
    }

    /// At most 20 USDA foods for `query`, without the common foods' own
    /// USDA entries or anything already shown.
    static func usdaResults(_ query: String, in database: GenericFoodDatabase, excluding shown: Set<UUID>) -> [Food] {
        database.search(query, limit: 40)
            .filter { !StarterCatalog.usdaNumbers.contains($0.id) }
            .map(\.loggableFood)
            .filter { !shown.contains($0.id) }
            .prefix(20)
            .map(\.self)
    }

    @ViewBuilder
    private func onlineSection(excluding localIDs: Set<UUID>) -> some View {
        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            VESSSectionHeader(title: "Open Food Facts")
            Group {
                switch online {
                case .idle:
                    Text("Type at least 3 letters to search packaged products online.")
                case .searching:
                    HStack(spacing: VESSSpacing.sm) {
                        ProgressView()
                        Text("Searching…")
                    }
                case .results(let foods):
                    let remaining = foods.filter { !localIDs.contains($0.id) }
                    if remaining.isEmpty {
                        Text("No other products found.")
                    } else {
                        foodList(remaining)
                    }
                case .failed(let error):
                    Text(Self.message(for: error, hasLocalResults: !localIDs.isEmpty))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("foodSearch.onlineMessage")
                }
            }
            .vessTextStyle(.bodyS)
            .foregroundStyle(VESSColor.secondaryText)
            Text(OpenFoodFactsClient.attribution)
                .vessTextStyle(.caption)
                .foregroundStyle(VESSColor.tertiaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .contain)
    }

    private func searchOnline() async {
        let query = trimmedQuery
        guard query.count >= 3 else {
            online = .idle
            return
        }
        // Wait for typing to pause; a new keystroke cancels this task.
        try? await Task.sleep(for: .milliseconds(600))
        guard !Task.isCancelled else { return }
        online = .searching
        let result = await lookup.searchOnline(query)
        guard !Task.isCancelled else { return }
        switch result {
        case .success(let foods): online = .results(foods)
        case .failure(let error): online = .failed(error)
        }
    }

    /// Points to the foods above only when there are some.
    static func message(for error: FoodProviderError, hasLocalResults: Bool) -> LocalizedStringResource {
        switch (error, hasLocalResults) {
        case (.offline, true): "You're offline. Foods on this iPhone are still available above."
        case (.offline, false): "You're offline. Packaged products can be searched again once you're connected."
        case (.rateLimited, _): "Too many searches in a short time. Try again in a minute."
        case (_, true): "Open Food Facts didn't respond. Foods on this iPhone are still available above."
        case (_, false): "Open Food Facts didn't respond. Try again in a moment."
        }
    }

    // MARK: Rows

    private func foodList(_ foods: [Food]) -> some View {
        VESSRowGroup {
            ForEach(foods) { food in
                foodRow(food)
            }
        }
    }

    /// Name and "180 g · Brand"; kcal for the default portion; a + that
    /// turns into a filled check when the food is selected. One card: its
    /// insets go round the label and the +.
    private func foodRow(_ food: Food) -> some View {
        let isSelected = selected.contains { $0.id == food.id }
        return HStack(spacing: VESSSpacing.sm) {
            Button {
                path.append(.food(food))
            } label: {
                SavedFoodRowLabel(food: food, appliesCardInsets: false)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("foodRow.\(food.name)")

            if food.nutrition.canBeLogged {
                VESSIconButton(
                    systemImage: isSelected ? "checkmark" : "plus",
                    label: isSelected ? "Remove \(food.name) from selection" : "Select \(food.name)",
                    isFilled: isSelected
                ) {
                    toggle(food)
                }
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityIdentifier("foodSelect.\(food.name)")
                .vessHaptic(.selection, trigger: isSelected)
            }
        }
        .vessRowCardInsets(hasSubtitle: true)
    }

    // MARK: Selection

    /// "2 ITEMS / 514 kcal · 34 g protein" and "Add to dinner".
    private var selectionBar: some View {
        let total = selected.map(defaultNutrition(of:)).total
        return HStack(spacing: VESSSpacing.md) {
            VStack(alignment: .leading, spacing: 2) {
                Text("^[\(selected.count) item](inflect: true)")
                    .vessTextStyle(.labelCapsS)
                    .foregroundStyle(VESSColor.secondaryText)
                HStack(alignment: .firstTextBaseline, spacing: VESSSpacing.xxs) {
                    Text(VESSFormat.calories(total.calories))
                        .vessTextStyle(.numberRow)
                        .foregroundStyle(VESSColor.text)
                    Text("kcal · \(VESSFormat.grams(total.proteinGrams))\u{00A0}g protein")
                        .vessTextStyle(.bodyS)
                        .foregroundStyle(VESSColor.secondaryText)
                }
            }
            .accessibilityElement(children: .combine)
            .layoutPriority(1)
            Button(action: addSelected) {
                Text(meal.addTitle)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .buttonStyle(.vessPrimary)
            .accessibilityIdentifier("foodSearch.addSelected")
        }
        .padding(.horizontal, VESSSpacing.screenInset)
        .padding(.vertical, VESSSpacing.md)
        .frame(maxWidth: .infinity)
        .background(VESSColor.background)
        .overlay(alignment: .top) { VESSHairline() }
        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
    }

    private func defaultNutrition(of food: Food) -> NutritionFacts {
        food.nutrition(forQuantity: food.defaultPortion.baseAmount)
    }

    private func toggle(_ food: Food) {
        if let index = selected.firstIndex(where: { $0.id == food.id }) {
            selected.remove(at: index)
        } else {
            selected.append(food)
        }
    }

    /// Logs each selected food once, with its default portion.
    private func addSelected() {
        guard let profile = store.profile else { return }
        let time = meal.logTime(on: day, calendar: calendar)
        var logged: [FoodLogEntry] = []
        do {
            for food in selected where food.nutrition.canBeLogged {
                let entry = FoodLogEntry(userID: profile.id, food: food, portion: food.defaultPortion, mealType: meal, loggedAt: time)
                try store.add(entry)
                logged.append(entry)
                lookup.cache(food)
            }
            selected = []
            undo.show(logged, meal: meal)
            dismiss()
        } catch {
            showError = true
        }
    }
}

enum FoodCollection: String, CaseIterable, Identifiable {
    case recent, favorites, mine

    /// The collection's foods, as the Add sheet and Nutrition › Favourites
    /// and My foods list them.
    func foods(in store: LocalStore) -> [Food] {
        switch self {
        case .recent: store.recentFoods(now: AppClock.now)
        case .favorites: store.favoriteFoods()
        case .mine: store.customFoods()
        }
    }

    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .recent: "Recent"
        case .favorites: "Favourites"
        case .mine: "My foods"
        }
    }

    var emptyText: LocalizedStringResource {
        switch self {
        case .recent: "Foods you log appear here. Search above to find one."
        case .favorites: "Tap the heart on a food to keep it here."
        case .mine: "Foods you create appear here."
        }
    }
}

private enum OnlineState {
    case idle
    case searching
    case results([Food])
    case failed(FoodProviderError)
}

#if DEBUG
extension View {
    /// The store plus an offline lookup service, for previews.
    func previewEnvironment(_ store: LocalStore, health: HealthSyncState? = nil) -> some View {
        environment(store)
            .environment(FoodLookupService.preview(store: store))
            .environment(HealthDataStore(state: health ?? .available(MockData.preview.health)))
            .environment(FoodLogUndo())
            .environment(ReminderService(center: nil, defaults: UserDefaults(suiteName: "preview") ?? .standard))
            .environment(previewAccount)
            .environment(PlanStore(account: previewAccount, defaults: UserDefaults(suiteName: "preview") ?? .standard, signedTransactions: { [] }))
            .environment(ProfileMirror(storage: nil))
            .environment(AIConsentStore(defaults: UserDefaults(suiteName: "preview") ?? .standard))
            .environment(RecipeCatalog(recipes: MockData.catalogRecipes))
            .environment(GenericFoodDatabase(foods: Array(MockData.genericFoods.values)))
            .environment(StrengthSessionEngine(store: store))
    }

    private var previewAccount: AccountStore {
        AccountStore(config: nil, transport: URLSessionTransport(), store: MemorySessionStore())
    }
}
#endif

/// A saved food's row: name, "180 g · Brand" (or its detail) and the kcal of
/// its default portion. The Add sheet's lists and Nutrition › Favourites and
/// My foods, as card rows with the diary's hierarchy.
struct SavedFoodRowLabel: View {
    let food: Food
    /// `false` when the caller puts the card insets round more than the
    /// label (the Add sheet's row with its +).
    var appliesCardInsets = true

    var body: some View {
        // A database result's description is what tells two "Salmon,
        // sockeye" rows apart: two lines before it truncates.
        VESSRow(title: Text(verbatim: food.displayName), subtitle: subtitle,
                subtitleLineLimit: food.detail == nil ? 1 : 2, leading: { EmptyView() }, trailing: {
            if food.nutrition.canBeLogged {
                // "72" in the row's value style, "kcal" smaller and secondary;
                // under the name at accessibility sizes (VESSRow stacks it).
                let calories = VESSFormat.calories(food.nutrition(forQuantity: food.defaultPortion.baseAmount).calories)
                VESSNumberWithUnit(String(localized: "\(calories)\u{00A0}kcal"), numbers: [calories],
                                   style: .rowCardValue, stacksAtAccessibilitySizes: false)
            }
        }, appliesCardInsets: appliesCardInsets)
    }

    private var subtitle: Text {
        if let detail = food.detail {
            return Text(verbatim: detail)
        }
        if let brand = food.brand {
            return Text("\(food.defaultPortionText) · \(brand)")
        }
        return Text(food.defaultPortionText)
    }
}

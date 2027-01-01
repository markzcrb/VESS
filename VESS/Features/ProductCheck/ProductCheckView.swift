import SwiftUI

/// C02: the whole product check, in the prompt's order: header, score and
/// verdict, For you, In your day, Nutri-Score and nutrient levels (per
/// 100 g), processing, additives, ingredients, Better swaps (UMEVA+), Log
/// it and Add to grocery list, footnote. Only Open Food Facts' data: a
/// missing field reads "Not in the product data".
struct ProductCheckView: View {
    let result: ProductCheckResult
    let day: Date
    @Binding var meal: MealType
    let onLogged: () -> Void

    @Environment(LocalStore.self) private var store
    @Environment(FoodLookupService.self) private var lookup
    @Environment(PlanStore.self) private var plan
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private enum Swaps: Equatable {
        case loading
        case loaded([ProductSwaps.Swap])
        case failed(FoodProviderError)
    }

    @State private var swaps: Swaps = .loading
    @State private var showLog = false
    @State private var showScore = false
    @State private var showPlus = false
    @State private var additive: AdditivesTable.Additive?
    @State private var swapCheck: ProductCheckResult?
    @State private var isOnGroceryList = false
    @State private var showError = false
    private let calendar = Calendar.current

    var body: some View {
        // The header stays put above the scroll view, so nothing scrolls
        // under the grabber or the ✕, and content fades in below it.
        VStack(spacing: 0) {
            VESSSheetHeader(
                title: "Product check",
                trailing: AnyView(VESSSheetCloseButton { dismiss() }
                    .accessibilityIdentifier("productCheck.detailClose"))
            )
            .vessOnBand()
            scrollContent
                .vessFadeUnderNavBar()
        }
        // The brand band at the top of the sheet, Light and Dark (Wave 10).
        .background(alignment: .top) {
            ZStack(alignment: .top) {
                VESSColor.card
                VESSSectionGradientBand(gradient: .brand)
            }
            .ignoresSafeArea()
        }
        .environment(\.vessScreenBand, .brand)
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(VESSRadius.sheet)
        .presentationBackground(VESSColor.card)
        .sheet(isPresented: $showLog) {
            NavigationStack {
                FoodDetailView(food: result.product.food, day: day, meal: $meal, onLogged: onLogged, showsProductCheck: false)
            }
        }
        .sheet(isPresented: $showScore) {
            ProductScoreSheet(result: result)
        }
        .sheet(item: $additive) { additive in
            AdditiveSheet(additive: additive)
        }
        .sheet(item: $swapCheck) { swap in
            ProductCheckView(result: swap, day: day, meal: $meal, onLogged: onLogged)
        }
        .fullScreenCover(isPresented: $showPlus) { VESSPlusView() }
        .vessErrorAlert(isPresented: $showError)
        .task(id: plan.isPlus) { await loadSwaps() }
        .onAppear { isOnGroceryList = listedKeys.contains(groceryKey) }
    }

    private var scrollContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: VESSSpacing.section) {
                // The product and its score sit on the band's strong part.
                Group {
                    header
                    if let unavailable = result.lookup.unavailable {
                        ProductCheckSavedNote(error: unavailable, savedAt: result.lookup.savedAt)
                    }
                    score
                }
                .vessOnBand()
                forYou
                    // A conflict is announced first.
                    .accessibilitySortPriority(result.fit.hasConflict ? 1 : 0)
                inYourDay
                nutriScore
                processing
                additives
                ingredients
                betterSwaps
                actions
                footnote
            }
            .accessibilityElement(children: .contain)
            .padding(.horizontal, VESSSpacing.screenInset)
            // Under the pinned header, past the 24 pt fade.
            .padding(.top, VESSSpacing.xl)
            .padding(.bottom, VESSSpacing.xl)
            // One card per row on the sheet's surface, headers in sentence
            // case (settings-rows.png).
            .vessRowStyle(.cards, onCardSurface: true)
            .vessSentenceCaseHeaders()
        }
        #if DEBUG
        .defaultScrollAnchor(Self.captureScrollAnchor, for: .initialOffset)
        #endif
    }

    // MARK: Header and score

    private var header: some View {
        // ✕ is in the pinned sheet header.
        ProductHeader(result: result, closeIdentifier: "productCheck.detailClose", onClose: nil)
    }

    /// Side by side; stacked at accessibility sizes.
    private var score: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: VESSSpacing.md))
            : AnyLayout(HStackLayout(spacing: VESSSpacing.lg))
        return layout { scoreParts }
    }

    @ViewBuilder
    private var scoreParts: some View {
        ProductScoreRing(result: result, diameter: 150, valueStyle: .displayL)
        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            Text(verbatim: result.score.verdict)
                .vessTextStyle(.editorialM)
                .foregroundStyle(VESSColor.text)
                .fixedSize(horizontal: false, vertical: true)
            if result.score.processingUnknown, result.score.total != nil {
                Text(ProductScore.processingNotKnown)
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
            }
            VESSCapsuleButton(title: "How it's calculated") { showScore = true }
                .accessibilityIdentifier("productCheck.howCalculated")
        }
    }

    // MARK: For you

    private var forYou: some View {
        let fit = result.fit
        let hasAllergies = !(store.profile.map { $0.preferences.hardAllergens(adding: $0.allergies) } ?? []).isEmpty
        return VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            Text("For you")
                .vessTextStyle(.labelCapsS)
                .foregroundStyle(fit.hasConflict ? VESSColor.warningText : VESSColor.secondaryText)
                .accessibilityAddTraits(.isHeader)
            headline(fit)
                .vessTextStyle(.bodyMStrong)
                .foregroundStyle(VESSColor.text)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(Array(bullets(fit).enumerated()), id: \.offset) { _, bullet in
                HStack(alignment: .firstTextBaseline, spacing: VESSSpacing.xs) {
                    Circle()
                        .fill(bullet.color)
                        .frame(width: 6, height: 6)
                        .accessibilityHidden(true)
                    bullet.text
                        .vessTextStyle(.bodyS)
                        .foregroundStyle(VESSColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if hasAllergies {
                Text("Check the pack: labels change, and the product data can be out of date.")
                    .vessTextStyle(.caption)
                    .foregroundStyle(VESSColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        // A card at the content margin: the card's background and border
        // (as VESSCard), amber when something conflicts.
        .padding(VESSSpacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(fit.hasConflict ? VESSColor.warningTint : VESSColor.card,
                    in: RoundedRectangle(cornerRadius: VESSRadius.large, style: .continuous))
        .overlay {
            if !fit.hasConflict {
                RoundedRectangle(cornerRadius: VESSRadius.large, style: .continuous)
                    .strokeBorder(VESSColor.divider, lineWidth: 1)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("productCheck.forYou")
    }

    /// The most important line: allergy first.
    private func headline(_ fit: ProductFit) -> Text {
        if !fit.allergens.isEmpty {
            return Text("Contains \(list(fit.allergens)). It's in your allergies.")
        }
        if !fit.traces.isEmpty {
            return Text("May contain \(list(fit.traces)). It's in your allergies.")
        }
        if let item = fit.avoid.first {
            return Text("Contains \(item.lowercased()), which you don't eat.")
        }
        if fit.dietFit == .doesNotFit {
            return Text("Doesn't fit your diet.")
        }
        return Text("Nothing in the product data meets your allergies or the foods you avoid.")
    }

    private struct Bullet {
        let text: Text
        let color: Color
    }

    /// The other findings, under the headline.
    private func bullets(_ fit: ProductFit) -> [Bullet] {
        var result: [Bullet] = []
        if let line = fit.dietLine, let dietFit = fit.dietFit {
            let color = switch dietFit {
            case .fits: VESSColor.statusOptimal
            case .doesNotFit: VESSColor.warning
            case .unknown: VESSColor.tertiaryText
            }
            result.append(Bullet(text: line, color: color))
        }
        if !fit.allergens.isEmpty, !fit.traces.isEmpty {
            result.append(Bullet(text: Text("May contain traces of \(list(fit.traces))"), color: VESSColor.warning))
        }
        let shownAvoid = fit.hasAllergyMatch ? fit.avoid : Array(fit.avoid.dropFirst())
        for item in shownAvoid {
            result.append(Bullet(text: Text("Contains \(item.lowercased()), which you don't eat"), color: VESSColor.warning))
        }
        return result
    }

    private func list(_ allergens: [Allergen]) -> String {
        allergens.map { String(localized: $0.phrase) }.formatted(.list(type: .and))
    }

    // MARK: In your day

    private var dayImpact: ProductDayImpact {
        let now = AppClock.now
        guard let profile = store.profile else { return ProductDayImpact(result.product, caloriesRemaining: 0) }
        let summary = DaySummary(
            entries: store.foodEntries(on: now, calendar: calendar), hydrationLogs: store.hydrationLogs(on: now, calendar: calendar),
            targets: profile.nutritionTargets, waterTargetMilliliters: profile.waterTargetMilliliters,
            day: now, now: now, calendar: calendar
        )
        return ProductDayImpact(result.product, caloriesRemaining: summary.caloriesRemaining)
    }

    private var inYourDay: some View {
        let impact = dayImpact
        let unit = String(localized: result.product.food.servingUnit.abbreviation)
        let serving = impact.servingLabel ?? "\(VESSFormat.quantity(impact.servingAmount))\u{00A0}\(unit)"
        return VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            VESSSectionHeader(title: "In your day · one serving, \(serving)")
            // Three cards of one height, content at the top so the numbers
            // share a baseline; one under the other at accessibility sizes.
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(spacing: VESSSpacing.xs) { dayTiles(impact) }
                } else {
                    HStack(alignment: .top, spacing: VESSSpacing.xs) { dayTiles(impact) }
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityIdentifier("productCheck.inYourDay")
        }
    }

    @ViewBuilder
    private func dayTiles(_ impact: ProductDayImpact) -> some View {
        tile(value: impact.calories.map { VESSFormat.calories($0) }, unit: "kcal",
             caption: impact.isAboveTarget ? Text("above today's target")
                : impact.shareOfRemaining.map { Text("\(percent($0)) % of what's left today") })
        tile(value: impact.proteinGrams.map { VESSFormat.quantity($0) }, unit: "g", caption: Text("protein"))
        // "Sugars vs the 50 g reference" (Sources and methods).
        tile(value: impact.sugarGrams.map { VESSFormat.quantity($0) }, unit: "g",
             caption: impact.shareOfSugarLine.map { Text("sugars · \(percent($0)) % of the 50 g reference") } ?? Text("sugars"))
    }

    private func tile(value: String?, unit: String, caption: Text?) -> some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
            if let value {
                ProductDayValueLine(value: value, unit: unit)
            } else {
                Text("Not listed")
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
                    .lineLimit(1)
            }
            caption?
                .vessTextStyle(.caption)
                .foregroundStyle(VESSColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(VESSSpacing.sm)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(VESSColor.fill, in: RoundedRectangle(cornerRadius: VESSRadius.control, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func percent(_ share: Double) -> Int { Int((share * 100).rounded()) }

    // MARK: Nutri-Score and levels

    private var nutriScore: some View {
        let product = result.product
        let levels = NutrientLevels.levels(of: product)
        let per100 = product.food.nutrition(forQuantity: 100)
        return VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            VESSSectionHeader(title: "Nutri-Score · per 100 \(String(localized: product.food.servingUnit.abbreviation))")
            ProductGradeScale(labels: NutriScoreGrade.allCases.map(\.letter), selected: product.nutriScore?.letter,
                              accessibilityName: "Nutri-Score")
            if product.nutriScore == nil {
                notInData
            }
            VESSRowGroup {
                levelRow("cube", "Sugars", product.sugarsGrams, levels[.sugars])
                levelRow("circle.dotted", "Salt", product.saltGrams, levels[.salt])
                levelRow("drop", "Saturated fat", product.saturatedFatGrams, levels[.saturatedFat])
                levelRow("drop.halffull", "Fat", product.fatGrams, levels[.fat])
                levelRow("leaf", "Fibre", per100.fiberGrams, nil)
                levelRow("fish", "Protein", per100.isReported(.protein) ? per100.proteinGrams : nil, nil)
            }
        }
    }

    /// FSA high is amber, moderate grey, low green; fibre and protein have
    /// no front-of-pack level, so no mark.
    private func levelRow(_ symbol: String, _ label: LocalizedStringResource, _ grams: Double?, _ level: NutrientLevels.Level?) -> some View {
        let mark: VESSLevel? = switch level {
        case .high: .poor
        case .moderate: .sufficient
        case .low: .optimal
        case nil: nil
        }
        let value = grams.map { "\(VESSFormat.quantity($0))\u{00A0}g" } ?? String(localized: "Not listed")
        return VESSStatusRow(systemImage: symbol, label: label, value: value, level: mark,
                             valueStyle: .bodyM, isValueMissing: grams == nil)
            .accessibilityValue(level.map { Text("\(value), \(Text($0.title))") } ?? Text(verbatim: value))
    }

    private var notInData: some View {
        Text("Not in the product data")
            .vessTextStyle(.bodyS)
            .foregroundStyle(VESSColor.secondaryText)
    }

    // MARK: Processing

    private var processing: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            VESSSectionHeader(title: "Processing · NOVA")
            ProductGradeScale(labels: ["1", "2", "3", "4"], selected: result.product.novaGroup.map(String.init),
                              accessibilityName: "NOVA group")
            Text(Self.novaExplanation(result.product.novaGroup))
                .vessTextStyle(.bodyS)
                .foregroundStyle(VESSColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// One line per NOVA group (Monteiro et al., 2019).
    static func novaExplanation(_ group: Int?) -> LocalizedStringResource {
        switch group {
        case 1: "Unprocessed or minimally processed: foods as they come, or only dried, frozen, ground or pasteurised."
        case 2: "Processed culinary ingredient: oils, butter, sugar or salt, made from group 1 foods for cooking."
        case 3: "Processed: foods with added salt, sugar or oil, such as cheese, canned vegetables or fresh bread."
        case 4: "Ultra-processed: made with industrial ingredients such as glucose syrup and flavourings."
        default: "Processing not known: the NOVA group is not in the product data."
        }
    }

    // MARK: Additives

    private var additives: some View {
        let known = AdditivesTable.additives(for: result.product.additiveTags)
        return VStack(alignment: .leading, spacing: VESSSpacing.xs) {
            VESSSectionHeader(title: "Additives · \(known.count)")
            if known.isEmpty {
                Text(result.product.additiveTags.isEmpty ? "None listed in the product data." : "Not in the additives table.")
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
            } else {
                VESSRowGroup {
                    ForEach(known, id: \.tag) { additive in
                        Button { self.additive = additive } label: {
                            VESSListRow(title: Text(verbatim: "\(additive.eNumber) · \(additive.name)"),
                                        subtitle: Text(additive.summary), subtitleLineLimit: 3)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("productCheck.additive.\(additive.eNumber)")
                    }
                }
            }
        }
    }

    // MARK: Ingredients

    private var ingredients: some View {
        let product = result.product
        return VStack(alignment: .leading, spacing: VESSSpacing.xs) {
            VESSSectionHeader(title: "Ingredients")
            VESSRowGroup {
                ingredientRow("Palm oil", product.palmOil.map(palmOil))
                ingredientRow("Vegetarian", product.vegetarian.map(yesNo))
                ingredientRow("Vegan", product.vegan.map(yesNo))
            }
        }
    }

    /// A known answer as the row's value; "Not listed" quiet, as in the
    /// nutrient rows.
    private func ingredientRow(_ title: LocalizedStringResource, _ value: LocalizedStringResource?) -> some View {
        VESSListRow(title: Text(title), value: value.map { Text($0) }, showsChevron: false) {
            if value == nil {
                Text("Not listed")
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
                    .lineLimit(1)
            }
        }
    }

    private func palmOil(_ status: AnalysisStatus) -> LocalizedStringResource {
        switch status {
        case .yes: "Contains"
        case .no: "None"
        case .maybe: "May contain"
        }
    }

    private func yesNo(_ status: AnalysisStatus) -> LocalizedStringResource {
        switch status {
        case .yes: "Yes"
        case .no: "No"
        case .maybe: "Maybe"
        }
    }

    #if DEBUG
    /// Captures (`-captureProductCheckScrolled <0…1>`, with `-uiTesting`):
    /// opens scrolled, so Better swaps is on screen.
    private static var captureScrollAnchor: UnitPoint? {
        let arguments = ProcessInfo.processInfo.arguments
        guard arguments.contains("-uiTesting"), let index = arguments.firstIndex(of: "-captureProductCheckScrolled"),
              index + 1 < arguments.count, let y = Double(arguments[index + 1]) else { return nil }
        return UnitPoint(x: 0.5, y: y)
    }
    #endif

    // MARK: Better swaps

    private var countryName: String? {
        ShoppingLocation.current().flatMap { Locale.current.localizedString(forRegionCode: $0.countryCode) }
    }

    private var countryCode: String? {
        countryName == nil ? nil : ShoppingLocation.current()?.countryCode
    }

    private var betterSwaps: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xs) {
            VESSSectionHeader(title: countryName.map { "Better swaps · \($0)" } ?? "Better swaps",
                              actionTitle: "UMEVA+", action: { showPlus = true }, flagCode: countryCode)
            if !plan.isPlus {
                Button { showPlus = true } label: {
                    VESSListRow(systemImage: "lock", title: Text("Better swaps are part of UMEVA+"),
                                subtitle: Text("Up to 3 products in this category that score higher and fit your allergies and diet."),
                                subtitleLineLimit: 3)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("productCheck.swapsLocked")
            } else {
                switch swaps {
                case .loading:
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: VESSSize.rowHeight)
                case .failed(let error):
                    Text(BarcodeLookupView.message(for: error))
                        .vessTextStyle(.bodyS)
                        .foregroundStyle(VESSColor.secondaryText)
                case .loaded(let list) where list.isEmpty:
                    Text(result.score.total == nil
                         ? "No score, so nothing to compare with."
                         : "Nothing in this category scores higher and fits you.")
                        .vessTextStyle(.bodyS)
                        .foregroundStyle(VESSColor.secondaryText)
                case .loaded(let list):
                    VESSRowGroup {
                        ForEach(list, id: \.product.food.id) { swap in
                            Button {
                                guard let barcode = swap.product.barcode else { return }
                                swapCheck = ProductCheckResult(ProductCheckLookup(product: swap.product, unavailable: nil, savedAt: nil),
                                                               barcode: barcode, profile: store.profile)
                            } label: {
                                VESSListRow(title: Text(verbatim: swap.product.food.name), subtitle: swapLine(swap),
                                            value: Text(verbatim: swap.score.total.map(String.init) ?? ""))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .accessibilityIdentifier("productCheck.swaps")
                }
            }
            ProductCheckSourcesLink(title: "How swaps are chosen")
        }
    }

    /// "Nutri-Score A · NOVA 1", or "· fits your allergies".
    private func swapLine(_ swap: ProductSwaps.Swap) -> Text {
        var parts: [String] = []
        if let grade = swap.product.nutriScore { parts.append(String(localized: "Nutri-Score \(grade.letter)")) }
        if swap.fitsAllergies {
            parts.append(String(localized: "fits your allergies"))
        } else if let nova = swap.product.novaGroup {
            parts.append(String(localized: "NOVA \(nova)"))
        }
        return Text(verbatim: parts.joined(separator: " · "))
    }

    private func loadSwaps() async {
        guard plan.isPlus else { return }
        swaps = .loading
        switch await lookup.swapCandidates(for: result.product) {
        case .success(let candidates):
            let profile = store.profile
            swaps = .loaded(ProductSwaps.better(than: result.product, candidates: candidates,
                                                preferences: profile?.preferences ?? NutritionPreferences(),
                                                allergies: profile?.allergies ?? []))
        case .failure(let error):
            swaps = .failed(error)
        }
    }

    // MARK: Actions and footnote

    private var actions: some View {
        VStack(spacing: VESSSpacing.sm) {
            Button("Log it") { showLog = true }
                .buttonStyle(.vessPrimary)
                .disabled(!result.product.food.nutrition.canBeLogged)
                .accessibilityIdentifier("productCheck.detailLogIt")
            Button(isOnGroceryList ? "On your grocery list" : "Add to grocery list", action: addToGroceryList)
                .buttonStyle(.vessSecondary)
                .disabled(isOnGroceryList)
                .accessibilityIdentifier("productCheck.grocery")
        }
    }

    private var groceryKey: String { GroceryList.key(for: result.product.food.name) }

    private var listedKeys: Set<String> {
        Set(store.groceryItems.filter { !$0.isDismissed && !$0.isChecked }.map(\.key))
    }

    private func addToGroceryList() {
        guard !listedKeys.contains(groceryKey) else {
            isOnGroceryList = true
            return
        }
        do {
            try store.save(GroceryItem(
                id: UUID(), key: groceryKey, name: result.product.food.displayName, quantity: nil, unit: nil, aisle: nil,
                isChecked: false, isManual: true, isDismissed: false, createdAt: AppClock.now
            ))
            isOnGroceryList = true
        } catch {
            showError = true
        }
    }

    private var footnote: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
            Text("From Open Food Facts (ODbL), filled in by volunteers, so details can be missing or out of date. Allergens and your diet don't change the score; they're shown under For you. Check the pack if you have an allergy.")
                .vessTextStyle(.caption)
                .foregroundStyle(VESSColor.tertiaryText)
                .fixedSize(horizontal: false, vertical: true)
            ProductCheckSourcesLink()
        }
    }
}

// MARK: - Scale and additive sheet

/// The app's own A–E and 1–4 scales (not the Nutri-Score logo or its
/// colours): equal cells, the product's one filled. Read as one value.
struct ProductGradeScale: View {
    let labels: [String]
    let selected: String?
    let accessibilityName: LocalizedStringResource

    var body: some View {
        HStack(spacing: VESSSpacing.xxs) {
            ForEach(labels, id: \.self) { label in
                let isSelected = label == selected
                Text(verbatim: label)
                    .vessTextStyle(isSelected ? .bodyMStrong : .bodyM)
                    .foregroundStyle(isSelected ? VESSColor.background : VESSColor.tertiaryText)
                    .frame(maxWidth: .infinity, minHeight: VESSHitTarget.minimum - VESSSpacing.xxs)
                    .background(isSelected ? VESSColor.text : VESSColor.fill,
                                in: RoundedRectangle(cornerRadius: VESSRadius.small, style: .continuous))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(accessibilityName))
        .accessibilityValue(selected.map { Text(verbatim: $0) } ?? Text("Not in the product data"))
    }
}

extension NutrientLevels.Level {
    /// The FSA front-of-pack word, for VoiceOver.
    var title: LocalizedStringResource {
        switch self {
        case .low: "Low"
        case .moderate: "Medium"
        case .high: "High"
        }
    }
}

extension AdditivesTable.Additive: Identifiable {
    var id: String { tag }

    /// "Emulsifier · no overexposure risk listed (EFSA)".
    var summary: LocalizedStringResource {
        let function = functions.first.map { $0.prefix(1).uppercased() + $0.dropFirst() } ?? String(localized: "Additive")
        return "\(function) · \(String(localized: riskNote))"
    }

    /// EFSA's overexposure field as Open Food Facts reports it; nothing
    /// more is claimed.
    var riskNote: LocalizedStringResource {
        switch risk {
        case .high: "high risk of overexposure (EFSA)"
        case .moderate: "moderate risk of overexposure (EFSA)"
        case .no: "no overexposure concern (EFSA)"
        case nil: "no overexposure risk listed (EFSA)"
        }
    }
}

/// An additive's name, functions and EFSA note.
struct AdditiveSheet: View {
    let additive: AdditivesTable.Additive
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.md) {
            HStack(alignment: .top) {
                Text(verbatim: "\(additive.eNumber) · \(additive.name)")
                    .vessTextStyle(.titleL)
                    .foregroundStyle(VESSColor.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                VESSSheetCloseButton { dismiss() }
            }
            VESSRowGroup {
                VESSListRow(title: Text("Function"),
                            value: Text(verbatim: additive.functions.isEmpty
                                        ? String(localized: "Not in the product data")
                                        : additive.functions.joined(separator: ", ")),
                            showsChevron: false)
                VESSListRow(title: Text("EFSA"), subtitle: Text(verbatim: Self.capitalizedFirst(additive.riskNote)),
                            showsChevron: false, subtitleLineLimit: 3)
            }
            Text("From Open Food Facts' additives list, which records EFSA's evaluations. A risk of overexposure means some people may eat more than the acceptable daily intake; it is not a verdict on this product.")
                .vessTextStyle(.caption)
                .foregroundStyle(VESSColor.tertiaryText)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, VESSSpacing.screenInset)
        .padding(.top, VESSSpacing.xl)
        .vessRowStyle(.cards, onCardSurface: true)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(VESSRadius.sheet)
        .presentationBackground(VESSColor.card)
    }

    /// "High risk of overexposure (EFSA)".
    private static func capitalizedFirst(_ resource: LocalizedStringResource) -> String {
        let text = String(localized: resource)
        return text.prefix(1).uppercased() + text.dropFirst()
    }
}

/// "21,8 g" in an In your day card: always one line. The number shrinks
/// (to 70 %) before it would wrap, so "999,9 g" fits the narrowest card.
struct ProductDayValueLine: View {
    let value: String
    let unit: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: VESSSpacing.xxs) {
            Text(verbatim: value)
                .vessTextStyle(.numberRow)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .layoutPriority(1)
            Text(verbatim: unit)
                .vessTextStyle(.bodyS)
                .lineLimit(1)
                .fixedSize()
        }
        .foregroundStyle(VESSColor.text)
    }
}

#if DEBUG
/// Captures (`-uiTesting -captureSheet productCheck`): the demo product's
/// check, as the sample barcode opens it. Nothing is logged.
struct ProductCheckCaptureSheet: View {
    @Environment(LocalStore.self) private var store
    @State private var meal = MealType.breakfast

    var body: some View {
        if let product = MockData.productCheckDemo, let barcode = product.barcode {
            ProductCheckView(result: ProductCheckResult(ProductCheckLookup(product: product, unavailable: nil, savedAt: nil),
                                                        barcode: barcode, profile: store.profile),
                             day: AppClock.now, meal: $meal, onLogged: {})
        }
    }
}
#endif

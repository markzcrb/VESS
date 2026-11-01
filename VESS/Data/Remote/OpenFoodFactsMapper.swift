import Foundation

/// Turns an Open Food Facts product object into a VESS `Food`.
///
/// Rules:
/// - Values are per 100 g / 100 ml (`*_100g` keys), the basis OFF normalizes to.
/// - A missing core value is marked unreported, never filled with 0.
/// - Optional nutrients stay `nil` when absent.
/// - Numbers may arrive as JSON numbers or strings; both are accepted.
nonisolated enum OpenFoodFactsMapper {
    static let productPageBase = "https://world.openfoodfacts.org/product/"

    static func food(from product: [String: Any], code fallbackCode: String?, retrievedAt: Date) -> Food? {
        guard let code = (string(product["code"]) ?? fallbackCode)?.filter(\.isNumber), !code.isEmpty,
              let name = name(of: product)
        else {
            return nil
        }
        let nutriments = product["nutriments"] as? [String: Any] ?? [:]
        func value(_ key: String) -> Double? {
            number(nutriments[key]).flatMap { $0 >= 0 ? $0 : nil }
        }

        let calories = value("energy-kcal_100g")
            ?? (value("energy-kj_100g") ?? value("energy_100g")).map { $0 / 4.184 }
        let protein = value("proteins_100g")
        let carbs = value("carbohydrates_100g")
        let fat = value("fat_100g")

        var unreported = Set<CoreNutrient>()
        if calories == nil { unreported.insert(.calories) }
        if protein == nil { unreported.insert(.protein) }
        if carbs == nil { unreported.insert(.carbohydrates) }
        if fat == nil { unreported.insert(.fat) }

        // Sodium in mg; OFF stores grams. Salt converts at 2.5 g salt per 1 g sodium.
        let sodium = value("sodium_100g").map { $0 * 1000 } ?? value("salt_100g").map { $0 * 400 }

        var nutrition = NutritionFacts(
            calories: calories ?? 0,
            proteinGrams: protein ?? 0,
            carbohydrateGrams: carbs ?? 0,
            fatGrams: fat ?? 0,
            fiberGrams: value("fiber_100g"),
            sugarGrams: value("sugars_100g"),
            sodiumMilligrams: sodium,
            unreportedCoreNutrients: unreported.isEmpty ? nil : unreported
        )
        // Fats, cholesterol, vitamins and minerals when the product lists
        // them; OFF stores them in grams, the app in each nutrient's unit.
        for nutrient in Micronutrient.allCases {
            if let grams = nutrient.openFoodFactsKeys.lazy.compactMap(value).first {
                nutrition.additional[nutrient.id] = grams * nutrient.fromGrams
            }
        }

        let drink = FoodDrink.fromOpenFoodFacts(
            categories: (product["categories_tags"] as? [String]) ?? [],
            alcoholPercent: number((product["nutriments"] as? [String: Any])?["alcohol_100g"] ?? (product["nutriments"] as? [String: Any])?["alcohol"]),
            caffeineGramsPer100: number((product["nutriments"] as? [String: Any])?["caffeine_100g"])
        )
        // A drink is logged in ml, also when the label gives its values per 100 g.
        let unit = isLiquid(product) || drink != nil ? QuantityUnit.milliliter : .gram
        var servingOptions: [ServingOption] = []
        if let amount = number(product["serving_quantity"]), amount > 0 {
            let label = string(product["serving_size"]).flatMap { $0.isEmpty ? nil : $0 } ?? "1 serving"
            servingOptions.append(ServingOption(label: label, amount: amount))
        }

        let ingredients = string(product["ingredients_text"]).map { [$0] }?.filter { !$0.isEmpty } ?? []

        return Food(
            id: UUID(stableKey: "openfoodfacts.\(code)"),
            name: name,
            brand: brand(of: product),
            barcode: code,
            servingSize: 100,
            servingUnit: unit,
            nutrition: nutrition,
            ingredients: ingredients,
            allergens: allergens(from: product["allergens_tags"]),
            quality: processingLevel(product["nova_group"]).map { FoodQuality(processingLevel: $0, additives: []) },
            source: .openFoodFacts,
            createdAt: retrievedAt,
            updatedAt: retrievedAt,
            servingOptions: servingOptions.isEmpty ? nil : servingOptions,
            sourceInfo: FoodSourceInfo(
                provider: "Open Food Facts",
                externalID: code,
                retrievedAt: retrievedAt,
                url: URL(string: productPageBase + code),
                license: OpenFoodFactsClient.licenseName,
                isCommunityContributed: true
            ),
            drink: drink
        )
    }

    /// The product check's fields, as reported. `nil` when the product has no
    /// name or code, like `food(from:)`.
    static func productFacts(from product: [String: Any], code fallbackCode: String?, retrievedAt: Date) -> ProductFacts? {
        guard let food = food(from: product, code: fallbackCode, retrievedAt: retrievedAt) else { return nil }
        let nutriments = product["nutriments"] as? [String: Any] ?? [:]
        func value(_ key: String) -> Double? {
            number(nutriments[key]).flatMap { $0 >= 0 ? $0 : nil }
        }
        func tags(_ key: String) -> [String] {
            (product[key] as? [String])?.map { $0.lowercased() } ?? []
        }
        let serving = number(product["serving_quantity"]).flatMap { $0 > 0 ? $0 : nil }

        return ProductFacts(
            food: food,
            quantity: string(product["quantity"]).flatMap { $0.isEmpty ? nil : $0 },
            imageURL: string(product["image_front_small_url"]).flatMap { $0.hasPrefix("https://") ? URL(string: $0) : nil },
            nutriScore: string(product["nutriscore_grade"]).flatMap { NutriScoreGrade(rawValue: $0.lowercased()) },
            novaGroup: number(product["nova_group"]).map(Int.init).flatMap { (1...4).contains($0) ? $0 : nil },
            additiveTags: tags("additives_tags"),
            allergenTags: tags("allergens_tags"),
            traceTags: tags("traces_tags"),
            analysisTags: tags("ingredients_analysis_tags"),
            categoryTags: tags("categories_tags"),
            countryTags: tags("countries_tags"),
            servingQuantity: serving,
            servingSize: serving == nil ? nil : string(product["serving_size"]).flatMap { $0.isEmpty ? nil : $0 },
            fatGrams: value("fat_100g"),
            saturatedFatGrams: value("saturated-fat_100g"),
            sugarsGrams: value("sugars_100g"),
            // Salt as labelled; else from sodium (2.5 g salt per 1 g sodium).
            saltGrams: value("salt_100g") ?? value("sodium_100g").map { $0 * 2.5 }
        )
    }

    // MARK: Field helpers

    static func number(_ value: Any?) -> Double? {
        switch value {
        case let number as NSNumber: number.doubleValue
        case let text as String: Double(text.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces))
        default: nil
        }
    }

    static func string(_ value: Any?) -> String? {
        switch value {
        case let text as String: text.trimmingCharacters(in: .whitespacesAndNewlines)
        case let number as NSNumber: number.stringValue
        default: nil
        }
    }

    /// The app's language ("en"), for `product_name_<language>`.
    static var appLanguage: String {
        Bundle.main.preferredLocalizations.first.flatMap { Locale(identifier: $0).language.languageCode?.identifier } ?? "en"
    }

    /// Name fields in the order they're tried, for the app's language:
    /// its own, English, the local markets' languages (Slovak, Czech, then
    /// German, Hungarian, Polish), the product's main name, the generic
    /// and abbreviated names. Nothing is translated here.
    static func nameFields(language: String = appLanguage) -> [String] {
        var fields = ["product_name_\(language)", "product_name_en"]
        fields += ["sk", "cs", "de", "hu", "pl"].map { "product_name_\($0)" }
        fields += ["product_name", "generic_name", "abbreviated_product_name"]
        var seen = Set<String>()
        return fields.filter { seen.insert($0).inserted }
    }

    /// The first name the product has, in `nameFields` order; else "Brand
    /// 330 ml" from its brand and package size; `nil` without any of them.
    static func name(of product: [String: Any], language: String = appLanguage) -> String? {
        if let name = nameFields(language: language).lazy.compactMap({ string(product[$0]) }).first(where: { !$0.isEmpty }) {
            return name
        }
        let parts = [brand(of: product), string(product["quantity"])].compactMap { $0?.isEmpty == false ? $0 : nil }
        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }

    /// The first brand written in Latin script when there is one ("Danone,
    /// Данон" → "Danone"), else the first brand.
    static func brand(of product: [String: Any]) -> String? {
        let brands = (string(product["brands"]) ?? "").split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        return brands.first(where: isLatin) ?? brands.first
    }

    private static func isLatin(_ text: String) -> Bool {
        let letters = text.unicodeScalars.filter(CharacterSet.letters.contains)
        // Basic Latin through Latin Extended-B: "Zvolenský", "Ďurica".
        return !letters.isEmpty && letters.allSatisfy { $0.value < 0x0250 }
    }

    private static func firstNonEmpty(_ values: Any?...) -> String? {
        values.lazy.compactMap { string($0) }.first { !$0.isEmpty }
    }

    private static func isLiquid(_ product: [String: Any]) -> Bool {
        if let per = string(product["nutrition_data_per"])?.lowercased(), per.contains("ml") { return true }
        // Package size such as "330 ml", "33 cl", "1 l" or "1.5l".
        guard let quantity = string(product["quantity"])?.lowercased() else { return false }
        if quantity.contains("ml") || quantity.contains("cl") { return true }
        guard quantity.hasSuffix("l") else { return false }
        let amount = quantity.dropLast().trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        return Double(amount) != nil
    }

    private static func allergens(from value: Any?) -> Set<Allergen> {
        guard let tags = value as? [String] else { return [] }
        return Set(tags.compactMap(Allergen.init(openFoodFactsTag:)))
    }

    private static func processingLevel(_ value: Any?) -> ProcessingLevel? {
        switch number(value).map(Int.init) {
        case 1: .unprocessed
        case 2: .processedIngredient
        case 3: .processed
        case 4: .ultraProcessed
        default: nil
        }
    }
}

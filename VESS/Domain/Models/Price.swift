import Foundation

/// A food the prices function can price (Redesign/docs/PRICES-API.md): a
/// product by barcode, a generic food by USDA NDB number, or anything else
/// by its normalised name (`PriceRules.nameItem`).
nonisolated enum PriceItem: Hashable, Sendable {
    case barcode(String)
    case usda(ndb: String)
    case name(String)

    /// The request's `id`, echoed back: "b:<barcode>", "u:<ndb>", "n:<name>".
    var id: String {
        switch self {
        case .barcode(let code): "b:\(code)"
        case .usda(let ndb): "u:\(ndb)"
        case .name(let name): "n:\(name)"
        }
    }
}

/// One thing to price: what it is (`nil` when it can't be priced) and how much.
nonisolated struct PriceLine: Hashable, Sendable {
    var item: PriceItem?
    var grams: Double?
}

/// A price per kg or per piece, as the server answered it. Always an estimate.
nonisolated struct PriceQuote: Codable, Hashable, Sendable {
    nonisolated enum Basis: String, Codable, Sendable { case kg, unit }
    nonisolated enum Source: String, Codable, Sendable {
        case openPrices = "open_prices"
        case typical
        case aiEstimate = "ai_estimate"
    }
    nonisolated enum Confidence: String, Codable, Sendable { case high, medium, low }

    var amount: Double
    var basis: Basis
    var unitGrams: Double?
    var source: Source
    var reports: Int?
    var confidence: Confidence
    var asOf: String?
    /// ISO 4217, from the response.
    var currency: String

    /// The price of `grams`: per kg, or per piece of `unitGrams`.
    func price(grams: Double) -> Double? {
        guard grams > 0 else { return nil }
        switch basis {
        case .kg: return amount * grams / 1000
        case .unit:
            guard let unitGrams, unitGrams > 0 else { return nil }
            return amount * grams / unitGrams
        }
    }
}

/// What a list of lines adds up to.
nonisolated struct PriceTotal: Equatable, Sendable {
    var amount: Double
    var currency: String
    /// Lines that count but have no price ("+ 2 items without a price").
    var unpriced: Int
}

nonisolated enum PriceRules {
    /// The total of the lines that have a price. `nil` when none has one
    /// (then nothing is shown). Quotes in another currency than the first
    /// priced line's count as unpriced.
    static func total(_ lines: [PriceLine], quote: (PriceItem) -> PriceQuote?) -> PriceTotal? {
        var amount = 0.0, currency: String?, unpriced = 0
        for line in lines {
            guard let item = line.item, let grams = line.grams, let quote = quote(item),
                  currency == nil || quote.currency == currency, let price = quote.price(grams: grams) else {
                unpriced += 1
                continue
            }
            currency = quote.currency
            amount += price
        }
        return currency.map { PriceTotal(amount: amount, currency: $0, unpriced: unpriced) }
    }

    /// A recipe ingredient's line, at `scale`. Optional and "to taste"
    /// ingredients (salt, pepper) aren't priced or counted: `nil`.
    static func line(for ingredient: Recipe.Ingredient, scale: Double) -> PriceLine? {
        guard !ingredient.isOptional, ingredient.quantity != nil else { return nil }
        // Typed and label-only ingredients (skyr) go by name.
        let item: PriceItem? = switch ingredient.source {
        case .usda(let ndb): .usda(ndb: ndb)
        case .openFoodFacts(let barcode): .barcode(barcode)
        case .label, .user, nil: nameItem(ingredient.name)
        }
        return PriceLine(item: item, grams: ingredient.grams.map { $0 * scale })
    }

    /// A grocery line from a planned recipe: the recipe ingredient with its
    /// name gives the food (USDA or barcode) and its grams per unit; other
    /// lines use the name's best USDA match.
    static func line(name: String, quantity: Double?, unit: QuantityUnit?, ingredients: [Recipe.Ingredient],
                     match: (String) -> GenericFood?) -> PriceLine {
        let key = GroceryList.key(for: name)
        guard let ingredient = ingredients.first(where: { GroceryList.key(for: $0.name) == key }),
              let item = Self.line(for: ingredient, scale: 1)?.item else {
            return line(name: name, quantity: quantity, unit: unit, match: match)
        }
        let grams: Double? = quantity.flatMap { quantity in
            switch unit {
            case .gram, .milliliter: return quantity
            case .kilogram, .liter: return quantity * 1000
            default:
                guard unit != nil, unit == ingredient.unit?.quantityUnit, let perUnit = ingredient.quantity, perUnit > 0, let total = ingredient.grams else { return nil }
                return quantity * total / perUnit
            }
        }
        return PriceLine(item: item, grams: grams)
    }

    /// A grocery line: its name's best USDA match (`match`), and its amount
    /// in grams (ml count as grams; pieces use the food's first household
    /// portion). No amount: unpriced.
    static func line(name: String, quantity: Double?, unit: QuantityUnit?, match: (String) -> GenericFood?) -> PriceLine {
        guard let food = match(name) else {
            // No USDA food: priced by name, for an amount in grams or ml.
            let grams: Double? = quantity.flatMap { quantity in
                switch unit {
                case .gram, .milliliter: quantity
                case .kilogram, .liter: quantity * 1000
                default: nil
                }
            }
            return PriceLine(item: nameItem(name), grams: grams)
        }
        let grams: Double? = quantity.flatMap { quantity in
            switch unit {
            case .gram, .milliliter: quantity
            case .kilogram, .liter: quantity * 1000
            case .cup, .tablespoon, .teaspoon:
                food.portions.first { $0.label.localizedCaseInsensitiveContains(unit?.portionWord ?? "") }.map { quantity * $0.amount }
            default: food.portions.first.map { quantity * $0.amount }
            }
        }
        return PriceLine(item: .usda(ndb: food.id), grams: grams)
    }

    /// A product's item: its barcode, else its USDA number (a USDA food or
    /// one of the common foods).
    static func item(for food: Food) -> PriceItem? {
        if let barcode = food.barcode, !barcode.isEmpty { return .barcode(barcode) }
        if food.sourceInfo?.provider.hasPrefix("USDA") == true, let ndb = food.sourceInfo?.externalID { return .usda(ndb: ndb) }
        if let ndb = StarterCatalog.usdaNumber(forFoodID: food.id) { return .usda(ndb: ndb) }
        return nameItem(food.name)
    }

    /// The server's longest name is 80 characters; the app keeps names to
    /// 62 so "n:" + name stays within the 64 of an `id`.
    static let maxNameLength = 62

    /// A name item, normalised as the server does (NFKC, lower case,
    /// anything but letters, digits and spaces becomes a space, spaces
    /// collapsed, trimmed). `nil` when nothing is left.
    static func nameItem(_ raw: String) -> PriceItem? {
        let name = normalisedName(raw)
        return name.isEmpty ? nil : .name(name)
    }

    static func normalisedName(_ raw: String) -> String {
        let folded = raw.lowercased().precomposedStringWithCompatibilityMapping
        var spaced = ""
        var lastWasSpace = true
        for scalar in folded.unicodeScalars {
            let kept = scalar == " " || Self.isLetterOrNumber(scalar)
            if kept && scalar != " " {
                spaced.unicodeScalars.append(scalar)
                lastWasSpace = false
            } else if !lastWasSpace {
                spaced.append(" ")
                lastWasSpace = true
            }
        }
        // At most 62 UTF-16 units, as the server counts length.
        var capped = ""
        for character in spaced.trimmingCharacters(in: .whitespaces) {
            guard capped.utf16.count + String(character).utf16.count <= maxNameLength else { break }
            capped.append(character)
        }
        return capped.trimmingCharacters(in: .whitespaces)
    }

    private static func isLetterOrNumber(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.properties.generalCategory {
        case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter,
             .decimalNumber, .letterNumber, .otherNumber: true
        default: false
        }
    }
}

private nonisolated extension QuantityUnit {
    /// The word USDA's portions use for the unit ("1 cup", "1 tbsp").
    var portionWord: String {
        switch self {
        case .cup: "cup"
        case .tablespoon: "tbsp"
        case .teaspoon: "tsp"
        default: rawValue
        }
    }
}

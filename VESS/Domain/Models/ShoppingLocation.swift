import Foundation

/// Where the user shops (You › Where you shop): a country and an optional
/// city. Kept on this iPhone only, in `UserDefaults`, never in the profile
/// (which goes to the user's iCloud). Open Food Facts results are ordered
/// on the device; only the country code goes to our server, for prices.
nonisolated struct ShoppingLocation: Hashable, Sendable {
    /// ISO 3166-1 alpha-2, upper case ("CZ").
    var countryCode: String
    var city: String?

    static let countryKey = "shop.country"
    static let cityKey = "shop.city"

    init(countryCode: String, city: String? = nil) {
        self.countryCode = countryCode.uppercased()
        let trimmed = city?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        self.city = trimmed.isEmpty ? nil : String(trimmed.prefix(80))
    }

    /// The country the user chose, else the iPhone's region (the suggestion).
    static func current(in defaults: UserDefaults = .standard, locale: Locale = .current) -> ShoppingLocation? {
        if let saved = stored(in: defaults) { return saved }
        return suggestedCountryCode(locale: locale).map { ShoppingLocation(countryCode: $0) }
    }

    /// The country the user chose, if any.
    static func stored(in defaults: UserDefaults = .standard) -> ShoppingLocation? {
        guard let code = defaults.string(forKey: countryKey), isCountry(code) else { return nil }
        return ShoppingLocation(countryCode: code, city: defaults.string(forKey: cityKey))
    }

    func save(in defaults: UserDefaults = .standard) {
        defaults.set(countryCode, forKey: Self.countryKey)
        defaults.set(city, forKey: Self.cityKey)
    }

    /// The iPhone's region, when it is a country.
    static func suggestedCountryCode(locale: Locale = .current) -> String? {
        locale.region.map(\.identifier).flatMap { isCountry($0) ? $0.uppercased() : nil }
    }

    /// Every country, by its name in the user's language.
    static func countries(locale: Locale = .current) -> [(code: String, name: String)] {
        Locale.Region.isoRegions
            .map(\.identifier)
            .filter(isCountry)
            .compactMap { code in locale.localizedString(forRegionCode: code).map { (code, $0) } }
            .sorted { $0.1.localizedStandardCompare($1.1) == .orderedAscending }
    }

    static func isCountry(_ code: String) -> Bool {
        code.count == 2 && code.allSatisfy(\.isLetter)
            && Locale.Region.isoRegions.contains { $0.identifier == code.uppercased() }
    }

    func countryName(locale: Locale = .current) -> String {
        locale.localizedString(forRegionCode: countryCode) ?? countryCode
    }

    /// Open Food Facts' tag for the country ("en:czech-republic"), from its
    /// English name; the few whose tag differs are listed.
    var openFoodFactsCountryTag: String {
        if let tag = Self.tagOverrides[countryCode] { return "en:\(tag)" }
        let english = Locale(identifier: "en_US").localizedString(forRegionCode: countryCode) ?? countryCode
        let slug = english
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US"))
            .lowercased()
            .replacingOccurrences(of: "&", with: "and")
            .map { $0.isLetter || $0.isNumber ? String($0) : "-" }
            .joined()
            .split(separator: "-")
            .joined(separator: "-")
        return "en:\(slug)"
    }

    private static let tagOverrides: [String: String] = [
        "CZ": "czech-republic", "TR": "turkey", "KR": "south-korea", "KP": "north-korea",
        "HK": "hong-kong", "MO": "macau", "RU": "russia", "IR": "iran", "SY": "syria",
        "MD": "moldova", "CI": "cote-d-ivoire", "VA": "vatican-city", "PS": "state-of-palestine",
    ]
}

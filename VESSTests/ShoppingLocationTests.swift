import Foundation
import Testing
@testable import VESS

@Suite("Where you shop")
struct ShoppingLocationTests {
    private func defaults() -> UserDefaults {
        let name = "shop.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test("The country is suggested from the iPhone's region until one is chosen; the city is optional and kept on the device")
    func storage() {
        let defaults = defaults()
        let czech = Locale(identifier: "cs_CZ")
        #expect(ShoppingLocation.stored(in: defaults) == nil)
        #expect(ShoppingLocation.current(in: defaults, locale: czech)?.countryCode == "CZ")
        #expect(ShoppingLocation.suggestedCountryCode(locale: Locale(identifier: "en_001")) == nil, "The world isn't a country")

        ShoppingLocation(countryCode: "de", city: "  Berlin ").save(in: defaults)
        #expect(ShoppingLocation.current(in: defaults, locale: czech) == ShoppingLocation(countryCode: "DE", city: "Berlin"))
        ShoppingLocation(countryCode: "DE", city: "   ").save(in: defaults)
        #expect(ShoppingLocation.stored(in: defaults)?.city == nil, "A blank city is no city")
    }

    @Test("Open Food Facts' country tags")
    func tags() {
        #expect(ShoppingLocation(countryCode: "CZ").openFoodFactsCountryTag == "en:czech-republic")
        #expect(ShoppingLocation(countryCode: "DE").openFoodFactsCountryTag == "en:germany")
        #expect(ShoppingLocation(countryCode: "GB").openFoodFactsCountryTag == "en:united-kingdom")
        #expect(ShoppingLocation(countryCode: "US").openFoodFactsCountryTag == "en:united-states")
        #expect(ShoppingLocation(countryCode: "BA").openFoodFactsCountryTag == "en:bosnia-and-herzegovina")
        #expect(ShoppingLocation.countries(locale: Locale(identifier: "en_US")).contains { $0.code == "CZ" })
        #expect(!ShoppingLocation.countries().contains { $0.code == "001" || $0.code == "150" })
    }

    @Test("Search lists products sold where you shop first, otherwise in Open Food Facts' order")
    func soldFirst() {
        let hits: [[String: Any]] = [
            ["code": "1", "countries_tags": ["en:france"]],
            ["code": "2", "countries_tags": ["en:czech-republic", "en:slovakia"]],
            ["code": "3"],
            ["code": "4", "countries_tags": ["en:czech-republic"]],
        ]
        let codes = { (hits: [[String: Any]]) in hits.compactMap { $0["code"] as? String } }
        #expect(codes(OpenFoodFactsClient.soldFirst(hits, in: "en:czech-republic")) == ["2", "4", "1", "3"])
        #expect(codes(OpenFoodFactsClient.soldFirst(hits, in: nil)) == ["1", "2", "3", "4"])
    }
}

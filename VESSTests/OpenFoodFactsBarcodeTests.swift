import Foundation
import Testing
@testable import VESS

/// Real Open Food Facts answers (trimmed), fetched 2026-11-01: products
/// whose name is only in a local field, and the barcode forms the camera
/// reads.
private enum RealProducts {
    /// Xixo ice tea: Hungarian main language, name only in Slovak.
    static let xixo = #"{"code":"5999571051854","status":"success","product":{"brands":"Xixo","code":"5999571051854","lang":"hu","product_name":"","product_name_sk":"Peach Black Tea Ice Tea","quantity":"1,5L","nutriments":{"energy-kcal_100g":29,"proteins_100g":0,"carbohydrates_100g":7,"fat_100g":0,"sugars_100g":7},"categories_tags":["en:beverages","en:tea-based-beverages","en:iced-teas"]}}"#
    /// Lipton ice tea: name only in Czech.
    static let lipton = #"{"code":"5900497610506","status":"success","product":{"brands":"Lipton, LiptonUnilever","code":"5900497610506","lang":"en","product_name":"","product_name_cs":"Lipton - ice tea PEACH","product_name_en":"","quantity":"500 ml","nutriments":{"energy-kcal_100g":19,"proteins_100g":0.5,"carbohydrates_100g":4.6,"fat_100g":0.5,"sugars_100g":4.5},"categories_tags":["en:beverages","en:non-alcoholic-beverages","en:tea-based-beverages","en:iced-teas"]}}"#
    /// A Polish beer: name only in Polish, no nutrition.
    static let beer = #"{"code":"5905279533264","status":"success","product":{"brands":"Browar Grodzisk","code":"5905279533264","lang":"en","product_name":"","product_name_en":"","product_name_pl":"Piwo Grodziskie Oryginalny","quantity":"50mL","nutriments":{},"categories_tags":["en:beverages","en:alcoholic-beverages","en:beers"]}}"#
    /// Coca-Cola 330 ml can.
    static let cola = #"{"code":"5449000000996","status":"success","product":{"code":"5449000000996","product_name":"Coca-Cola Original","product_name_en":"Coca-Cola","brands":"COCA-COLA SERVICES SA/NV","quantity":"330 ml","nutrition_data_per":"100g","nutriments":{"energy-kcal_100g":42.4,"proteins_100g":0,"carbohydrates_100g":10.6,"fat_100g":0,"sugars_100g":10.6},"categories_tags":["en:beverages","en:carbonated-drinks","en:soft-drinks","en:sodas","en:colas"]}}"#
    /// The US Coca-Cola can, stored as 13 digits (UPC-A with a leading 0).
    static let colaUS = #"{"code":"0049000006346","status":"success","product":{"code":"0049000006346","product_name":"Coca cola can cokes LG","quantity":"12 fl oz","nutriments":{"energy-kcal_100g":42},"categories_tags":["en:beverages","en:sodas","en:colas"]}}"#
    static let notFound = #"{"status":"failure","errors":[{"message":{"id":"product_not_found"}}]}"#

    static func product(_ json: String) throws -> [String: Any] {
        let object = try #require(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
        return try #require(object["product"] as? [String: Any])
    }

    static func food(_ json: String) throws -> Food? {
        OpenFoodFactsMapper.food(from: try product(json), code: nil, retrievedAt: .now)
    }
}

@Suite("Open Food Facts: local names and drinks")
struct OpenFoodFactsNameTests {
    @Test("A name only in Slovak, Czech or Polish is used; product_name stays first")
    func localNames() throws {
        #expect(try RealProducts.food(RealProducts.xixo)?.name == "Peach Black Tea Ice Tea")
        #expect(try RealProducts.food(RealProducts.lipton)?.name == "Lipton - ice tea PEACH")
        #expect(try RealProducts.food(RealProducts.beer)?.name == "Piwo Grodziskie Oryginalny")
        #expect(try RealProducts.food(RealProducts.cola)?.name == "Coca-Cola") // English first.
    }

    @Test("The order: sk, cs, de, hu, pl, abbreviated, generic name, then brand and size; nothing at all is no product")
    func fallbackOrder() {
        func name(_ fields: [String: Any]) -> String? { OpenFoodFactsMapper.name(of: fields) }
        #expect(name(["product_name_cs": "Česky", "product_name_sk": "Slovensky"]) == "Slovensky")
        #expect(name(["product_name_hu": "Magyar", "product_name_de": "Deutsch"]) == "Deutsch")
        #expect(name(["abbreviated_product_name": "Ice tea", "generic_name": "Drink"]) == "Drink")
        #expect(name(["abbreviated_product_name": "Ice tea"]) == "Ice tea")
        #expect(name(["product_name": " ", "brands": "Xixo, Other", "quantity": "1,5L"]) == "Xixo 1,5L")
        #expect(name(["brands": "Nestlé"]) == "Nestlé")
        #expect(name(["quantity": ""]) == nil)
        #expect(OpenFoodFactsMapper.food(from: ["code": "8586000085626"], code: nil, retrievedAt: .now) == nil)
    }

    @Test("Drinks found by barcode are drinks in ml: iced tea, cola, beer")
    func drinks() throws {
        let xixo = try #require(try RealProducts.food(RealProducts.xixo))
        #expect(xixo.drink?.type == .tea)
        #expect(xixo.servingUnit == .milliliter)
        let cola = try #require(try RealProducts.food(RealProducts.cola))
        #expect(cola.drink?.type == .softDrink)
        // Values per 100 g on the label: still logged in ml.
        #expect(cola.servingUnit == .milliliter)
        #expect(try RealProducts.food(RealProducts.beer)?.drink?.type == .alcohol)
    }

    @Test("Water and juice are drinks; syrups and concentrates aren't (they're diluted)")
    func waterAndJuice() {
        func type(_ tags: [String]) -> DrinkType? {
            FoodDrink.fromOpenFoodFacts(categories: tags, alcoholPercent: nil, caffeineGramsPer100: nil)?.type
        }
        #expect(type(["en:beverages", "en:waters", "en:mineral-waters"]) == .water)
        #expect(type(["en:beverages", "en:waters", "en:carbonated-drinks"]) == .softDrink)
        #expect(type(["en:beverages", "en:juices-and-nectars", "en:fruit-juices", "en:orange-juices"]) == .juice)
        #expect(type(["en:beverages", "en:juices-and-nectars", "en:syrups", "en:mojito-syrups"]) == nil)
        #expect(type(["en:beverages"]) == nil)
    }
}

@Suite("Open Food Facts: barcode forms")
struct BarcodeVariantTests {
    @Test("UPC-E expands to UPC-A (with the check digit); EAN-8 doesn't")
    func upcE() {
        #expect(BarcodeVariants.upcA(fromUPCE: "04963406") == "049000006346")
        #expect(BarcodeVariants.lookupCodes("04963406") == ["04963406", "0049000006346"])
        // Number system 4: an EAN-8 (Germany), not UPC-E.
        #expect(BarcodeVariants.upcA(fromUPCE: "40084374") == nil)
        #expect(BarcodeVariants.lookupCodes("40084374") == ["40084374"])
        // A wrong check digit isn't expanded.
        #expect(BarcodeVariants.upcA(fromUPCE: "04963405") == nil)
    }

    @Test("12-digit UPC-A gets its leading 0; 13 digits starting with 0 also try without; others as scanned; never more than 2")
    func forms() {
        #expect(BarcodeVariants.lookupCodes("049000006346") == ["0049000006346"])
        #expect(BarcodeVariants.lookupCodes("0049000006346") == ["0049000006346", "049000006346"])
        #expect(BarcodeVariants.lookupCodes("5449000000996") == ["5449000000996"])
        #expect(BarcodeVariants.lookupCodes("15449000000993") == ["15449000000993"])
        for code in ["04963406", "049000006346", "0049000006346", "5449000000996", "40084374"] {
            #expect(BarcodeVariants.lookupCodes(code).count <= 2)
        }
    }

    private func client(_ http: StubHTTPClient, readsPerMinute: Int = 15) -> OpenFoodFactsClient {
        var configuration = OpenFoodFactsClient.Configuration()
        configuration.productReadsPerMinute = readsPerMinute
        return OpenFoodFactsClient(configuration: configuration, http: http, now: { .now }, countryTag: { "en:slovakia" })
    }

    @Test("UPC-E from the camera: not found as scanned, found as UPC-A on the second and last request")
    func secondTry() async throws {
        let http = StubHTTPClient(.response(status: 404, body: RealProducts.notFound), .response(status: 200, body: RealProducts.colaUS))
        let food = try await client(http).product(barcode: "04963406")
        #expect(food.name == "Coca cola can cokes LG")
        #expect(http.requests.map { $0.url?.lastPathComponent } == ["04963406", "0049000006346"])
        let fields = URLComponents(url: try #require(http.requests.first?.url), resolvingAgainstBaseURL: false)?
            .queryItems?.first { $0.name == "fields" }?.value ?? ""
        #expect(fields.contains("product_name_sk") && fields.contains("abbreviated_product_name"))
        // Nothing about the user is sent.
        for request in http.requests {
            #expect(request.url?.absoluteString.localizedCaseInsensitiveContains("slovakia") == false)
        }
    }

    @Test("Found on the first request: no second one; not found in both forms: not found after 2")
    func requestCount() async throws {
        let found = StubHTTPClient(.response(status: 200, body: RealProducts.cola))
        _ = try await client(found).product(barcode: "5449000000996")
        #expect(found.requests.count == 1)

        let missing = StubHTTPClient(.response(status: 404, body: RealProducts.notFound), .response(status: 404, body: RealProducts.notFound))
        await #expect(throws: FoodProviderError.notFound) { try await client(missing).product(barcode: "0049000006346") }
        #expect(missing.requests.count == 2)
    }

    @Test("The rate limit has no room for the second form: the first answer, not found, stands")
    func rateLimit() async {
        let http = StubHTTPClient(.response(status: 404, body: RealProducts.notFound), .response(status: 200, body: RealProducts.colaUS))
        await #expect(throws: FoodProviderError.notFound) {
            try await client(http, readsPerMinute: 1).product(barcode: "04963406")
        }
        #expect(http.requests.count == 1)
    }
}

/// Real answers fetched 2026-11-01 for Mark's scans (round 2).
private enum RealProducts2 {
    /// Red Bull 250 ml (Polish main language, an English name).
    static let redBull = #"{"code":"9002490100070","product_name":"Red Bull","product_name_de":"Red Bull","product_name_en":"Energy Drink","product_name_pl":"Red Bull","brands":"Red Bull GmbH","quantity":"250ml","lang":"pl","nutriments":{"energy-kcal_100g":46,"caffeine_100g":0.032},"categories_tags":["en:beverages","en:carbonated-drinks","en:soft-drinks","en:sodas","en:energy-drinks"]}"#
    /// Red Bull Sugarfree: filed only under sodas, with energy-drink caffeine.
    static let redBullSugarfree = #"{"code":"90162800","product_name":"Red Bull Sugarfree","product_name_de":"Red Bull Sugarfree","product_name_en":"Red bull sugar free","brands":"Red Bull","quantity":"250 ml","lang":"de","nutriments":{"energy-kcal_100g":3,"caffeine_100g":0.032},"categories_tags":["en:beverages","en:non-alcoholic-beverages","en:carbonated-drinks","en:soft-drinks","en:sodas"]}"#
    /// Activia kefir, Russian main name with an English one.
    static let activiaRuEn = #"{"code":"5941209026048","product_name":"Кефир Активия с черникой","product_name_en":"Activia Kefir With Blueberry","product_name_ru":"Кефир Активия с черникой","brands":"Danone Activia","quantity":"280g","lang":"ru","nutriments":{"energy-kcal_100g":72}}"#
    /// Activia kefir, Romanian and Russian names, a lower-case main name, a Cyrillic brand.
    static let activiaRo = #"{"code":"5941209026000","product_name":"activia kefir capsuni","product_name_ro":"Activia kefir de băut căpșuni 280G","product_name_ru":"Кефир Активия с клубникой","brands":"Активиа","quantity":"280g","lang":"bg","nutriments":{"energy-kcal_100g":72}}"#

    static func food(_ json: String, language: String = "en") throws -> Food? {
        let object = try #require(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
        return OpenFoodFactsMapper.food(from: object, code: nil, retrievedAt: .now)
    }
}

@Suite("Open Food Facts: name language and brand")
struct OpenFoodFactsLanguageTests {
    private func name(_ fields: [String: Any]) -> String? { OpenFoodFactsMapper.name(of: fields, language: "en") }

    @Test("English app: the English name wins over the main one (Activia: not the Russian)")
    func englishFirst() throws {
        #expect(try RealProducts2.food(RealProducts2.activiaRuEn)?.name == "Activia Kefir With Blueberry")
        #expect(try RealProducts2.food(RealProducts2.redBull)?.name == "Energy Drink")
    }

    @Test("Russian only: the Russian name, never translated")
    func russianOnly() {
        #expect(name(["product_name": "Кефир Активия с черникой", "product_name_ru": "Кефир Активия с черникой"]) == "Кефир Активия с черникой")
    }

    @Test("Romanian plus English: English; Romanian alone: the main name")
    func romanian() throws {
        #expect(name(["product_name": "Chefir", "product_name_ro": "Chefir", "product_name_en": "Kefir"]) == "Kefir")
        #expect(try RealProducts2.food(RealProducts2.activiaRo)?.name == "activia kefir capsuni")
    }

    @Test("English only, and the app's own language first when it isn't English")
    func englishOnlyAndAppLanguage() {
        #expect(name(["product_name_en": "Oat drink"]) == "Oat drink")
        #expect(OpenFoodFactsMapper.name(of: ["product_name_en": "Kefir", "product_name_sk": "Kefír"], language: "sk") == "Kefír")
        #expect(OpenFoodFactsMapper.nameFields(language: "en").prefix(2) == ["product_name_en", "product_name_sk"])
    }

    @Test("The order after English: sk, cs, de, hu, pl, then the main name, then the generic name")
    func localOrder() {
        #expect(name(["product_name": "Main", "product_name_pl": "Polski"]) == "Polski")
        #expect(name(["product_name": "Main", "generic_name": "Generic"]) == "Main")
        #expect(name(["generic_name": "Generic", "brands": "Brand", "quantity": "1 l"]) == "Generic")
    }

    @Test("Brand: the first one in Latin script; a Cyrillic-only brand stays as it is")
    func brand() throws {
        #expect(OpenFoodFactsMapper.brand(of: ["brands": "Активиа, Danone"]) == "Danone")
        #expect(OpenFoodFactsMapper.brand(of: ["brands": "Zvolenský, Other"]) == "Zvolenský")
        #expect(try RealProducts2.food(RealProducts2.activiaRo)?.brand == "Активиа")
    }

    @Test("Shown with a capital first letter; the stored name is unchanged")
    func displayName() throws {
        let food = try #require(try RealProducts2.food(RealProducts2.activiaRo))
        #expect(food.name == "activia kefir capsuni")
        #expect(food.displayName == "Activia kefir capsuni")
    }
}

@Suite("Open Food Facts: Red Bull and the beer (round 2)")
struct RedBullAndBeerTests {
    @Test("Red Bull is an energy drink; Sugarfree too, from its caffeine though it's filed under sodas; cola stays a soft drink")
    func energyDrinks() throws {
        #expect(try RealProducts2.food(RealProducts2.redBull)?.drink?.type == .energyDrink)
        let sugarfree = try #require(try RealProducts2.food(RealProducts2.redBullSugarfree))
        #expect(sugarfree.drink?.type == .energyDrink)
        #expect(sugarfree.drink?.caffeineMilligramsPer100Milliliters == 32)
        #expect(sugarfree.servingUnit == .milliliter)
        let cola = FoodDrink.fromOpenFoodFacts(categories: ["en:sodas", "en:colas"], alcoholPercent: nil, caffeineGramsPer100: 0.01)
        #expect(cola?.type == .softDrink)
    }

    @Test("Check digits: real codes pass (the beer 8594403708738, Red Bull, UPC-E, EAN-8); misreads and letters are dropped")
    func checkDigits() {
        for code in ["8594403708738", "9002490100070", "90162602", "04963406", "049000006346", "5449000000996"] {
            #expect(BarcodeVariants.isValidRead(code), "\(code)")
        }
        for code in ["8594403708737", "9002490100071", "90162603", "A12345678", ""] {
            #expect(!BarcodeVariants.isValidRead(code), "\(code)")
        }
    }
}

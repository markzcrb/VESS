import Foundation

/// Food additives by Open Food Facts tag ("en:e330"): E-number, English name,
/// functions and, where EFSA evaluated it, the overexposure risk. Bundled in
/// Resources/off-additives.json, built by scripts/off-additives.py from Open
/// Food Facts' additives taxonomy (ODbL); the version is in SOURCES.md.
nonisolated enum AdditivesTable {
    struct Additive: Hashable, Sendable {
        let tag: String
        /// "E330"
        let eNumber: String
        let name: String
        /// "antioxidant", "colour" … as Open Food Facts lists them.
        let functions: [String]
        /// `nil`: EFSA's overexposure risk isn't in the data.
        let risk: OverexposureRisk?
    }

    /// EFSA's estimate of whether some people's intake can exceed the
    /// acceptable daily intake.
    enum OverexposureRisk: String, Sendable {
        case high, moderate, no
    }

    /// Additives in the product's order. A tag the table doesn't know is
    /// left out, never guessed.
    static func additives(for tags: [String]) -> [Additive] {
        tags.compactMap(additive(tag:))
    }

    static func additive(tag: String) -> Additive? {
        byTag[tag.lowercased()]
    }

    static var count: Int { byTag.count }

    /// The taxonomy's date, for example "2026-10-30".
    static var version: String? { file?.version }

    private struct File: Decodable {
        struct Row: Decodable {
            let tag: String
            let e: String
            let name: String
            let fn: [String]?
            let risk: String?
        }
        let version: String
        let additives: [Row]
    }

    private static let file: File? = {
        guard let url = Bundle.main.url(forResource: "off-additives", withExtension: "json") else { return nil }
        return try? JSONDecoder().decode(File.self, from: Data(contentsOf: url))
    }()

    private static let byTag: [String: Additive] = Dictionary(
        (file?.additives ?? []).map { row in
            (row.tag, Additive(tag: row.tag, eNumber: row.e, name: row.name, functions: row.fn ?? [],
                               risk: row.risk.flatMap(OverexposureRisk.init(rawValue:))))
        },
        uniquingKeysWith: { first, _ in first }
    )
}

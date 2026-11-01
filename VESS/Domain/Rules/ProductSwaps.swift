import Foundation

/// "Better swaps" on the product check. The candidates come from the
/// scanned product's most specific category, already limited to products
/// sold in the user's shopping country (`OpenFoodFactsClient.swapCandidates`).
/// Here, on the phone, a swap must:
/// - be another product, with a score;
/// - not break the user's allergies (traces included) or don't-eat list,
///   and clearly fit the diet when one is set (`ProductFit.allowsSwap`);
/// - score higher than the scanned product. A product without a score has
///   nothing to beat, so it gets no swaps.
/// The top 3 by score, then by name.
nonisolated enum ProductSwaps {
    nonisolated struct Swap: Equatable, Sendable {
        let product: ProductFacts
        let score: ProductScore
        /// The user has allergies and the swap meets none of them:
        /// "fits your allergies".
        let fitsAllergies: Bool
    }

    static let limit = 3

    static func better(than scanned: ProductFacts, candidates: [ProductFacts],
                       preferences: NutritionPreferences, allergies: Set<Allergen>) -> [Swap] {
        guard let scannedTotal = ProductScore(scanned).total else { return [] }
        let hasAllergies = !preferences.hardAllergens(adding: allergies).isEmpty
        var seen: Set<String> = scanned.barcode.map { [$0] } ?? []
        let swaps: [(swap: Swap, total: Int)] = candidates.compactMap { candidate in
            guard let barcode = candidate.barcode, seen.insert(barcode).inserted else { return nil }
            let score = ProductScore(candidate)
            guard let total = score.total, total > scannedTotal,
                  ProductFit.check(candidate, preferences: preferences, allergies: allergies).allowsSwap
            else { return nil }
            return (Swap(product: candidate, score: score, fitsAllergies: hasAllergies), total)
        }
        return swaps
            .sorted { $0.total != $1.total ? $0.total > $1.total : $0.swap.product.food.name < $1.swap.product.food.name }
            .prefix(limit)
            .map(\.swap)
    }
}

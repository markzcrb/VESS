import SwiftUI

extension PriceQuote {
    /// Where the price comes from, small under it: "Open Prices · 14
    /// reports", "Typical price", "Estimate".
    var sourceText: Text {
        switch source {
        case .openPrices:
            if let reports { Text("Open Prices · ^[\(reports) report](inflect: true)") } else { Text("Open Prices") }
        case .typical: Text("Typical price")
        case .aiEstimate: Text("Estimate")
        }
    }
}

/// Product detail: "≈ 24,45 Kč per 500 g" with its source. Nothing when
/// there's no price; the screen asks for it (`PriceStore.load`).
struct ProductPriceLine: View {
    @Environment(PriceStore.self) private var prices
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let item: PriceItem?
    let grams: Double?
    /// "500 g", "1 cup (198 g)".
    let amountText: String

    private enum Phase: Equatable { case signIn, loading, price, none }

    private var phase: Phase {
        if prices.needsSignIn { return .signIn }
        guard let item, let grams else { return .none }
        if let quote = prices.quote(for: item), quote.price(grams: grams) != nil { return .price }
        // No answer yet (also before the look-up starts): the loading line.
        return prices.isPending(item) ? .loading : .none
    }

    var body: some View {
        // Prices switched off (Where you shop): no slot at all.
        if item != nil, grams != nil, !prices.isHidden {
            // The slot is there from the first frame, two lines tall; what's
            // in it fades, so nothing under it moves when the price arrives.
            ZStack(alignment: .topLeading) {
                PricePlaceholder().hidden().accessibilityHidden(true)
                content
                    .id(phase)
                    .transition(.opacity)
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: phase)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .signIn:
            PriceSignInLine()
        case .loading:
            PricePlaceholder()
        case .price:
            if let item, let grams, let quote = prices.quote(for: item), let price = quote.price(grams: grams) {
                VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                    Text("\(VESSFormat.approximatePrice(price, currency: quote.currency)) per \(amountText)")
                        .vessTextStyle(.bodyM)
                        .foregroundStyle(VESSColor.text)
                    quote.sourceText
                        .vessTextStyle(.caption)
                        .foregroundStyle(VESSColor.tertiaryText)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("\(VESSFormat.spokenPrice(price, currency: quote.currency)) per \(amountText), \(quote.sourceText)"))
                .accessibilityIdentifier("price.product")
            }
        case .none:
            Text("Price not listed")
                .vessTextStyle(.bodyS)
                .foregroundStyle(VESSColor.tertiaryText)
                .accessibilityIdentifier("price.none")
        }
    }
}

/// Recipe detail and the AI Chef draft: "≈ 34 Kč per serving · ≈ 68 Kč
/// total", "≈ 21 Kč to buy" when pantry items are deducted, and how many
/// ingredients have no price. Nothing when none has a price.
struct RecipePriceSummary: View {
    @Environment(PriceStore.self) private var prices
    let ingredients: [Recipe.Ingredient]
    /// Needed and not at home.
    let missing: [Recipe.Ingredient]
    let baseServings: Int
    let servings: Int

    var body: some View {
        let scale = Double(servings) / Double(max(baseServings, 1))
        let lines = ingredients.compactMap { PriceRules.line(for: $0, scale: scale) }
        let missingLines = missing.compactMap { PriceRules.line(for: $0, scale: scale) }
        if prices.needsSignIn, !lines.isEmpty {
            PriceSignInLine()
        } else if prices.total(lines) == nil, lines.contains(where: { $0.item.map(prices.isPending) ?? false }) {
            PricePlaceholder()
        } else if let total = prices.total(lines) {
            let perServing = total.amount / Double(max(servings, 1))
            VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                Text("\(VESSFormat.approximatePrice(perServing, currency: total.currency)) per serving · \(VESSFormat.approximatePrice(total.amount, currency: total.currency)) total")
                    .vessTextStyle(.bodyM)
                    .foregroundStyle(VESSColor.text)
                    .vessNumericText(value: total.amount)
                // Some of it is at home: what's left to buy.
                if missingLines.count < lines.count {
                    Text("\(VESSFormat.approximatePrice(prices.total(missingLines)?.amount ?? 0, currency: total.currency)) to buy")
                        .vessTextStyle(.bodyS)
                        .foregroundStyle(VESSColor.secondaryText)
                }
                PriceFootnote(unpriced: total.unpriced)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(
                Text("\(VESSFormat.spokenPrice(perServing, currency: total.currency)) per serving, \(VESSFormat.spokenPrice(total.amount, currency: total.currency)) total. ")
                    + (missingLines.count < lines.count
                        ? Text("\(VESSFormat.spokenPrice(prices.total(missingLines)?.amount ?? 0, currency: total.currency)) to buy. ")
                        : Text(verbatim: ""))
                    + PriceFootnote.text(unpriced: total.unpriced)
            )
            .accessibilityIdentifier("price.recipe")
        }
    }
}

/// Signed out: a quiet line where the price would be. Prices are for
/// signed-in users only; this isn't an error.
struct PriceSignInLine: View {
    var body: some View {
        Text("Sign in to see prices")
            .vessTextStyle(.caption)
            .foregroundStyle(VESSColor.tertiaryText)
            .accessibilityIdentifier("price.signIn")
    }
}

/// "Estimated prices", or "Estimated prices · + 2 items without a price".
struct PriceFootnote: View {
    let unpriced: Int

    var body: some View {
        Self.text(unpriced: unpriced)
            .vessTextStyle(.caption)
            .foregroundStyle(VESSColor.tertiaryText)
    }

    static func text(unpriced: Int) -> Text {
        unpriced > 0 ? Text("Estimated prices · + ^[\(unpriced) item](inflect: true) without a price") : Text("Estimated prices")
    }
}

/// While a price is on its way: the line's space, redacted, so the page
/// doesn't jump when it arrives.
struct PricePlaceholder: View {
    var body: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
            Text(verbatim: "≈ 00,00 € per 100 g")
                .vessTextStyle(.bodyM)
            Text(verbatim: "Estimated prices")
                .vessTextStyle(.caption)
        }
        .foregroundStyle(VESSColor.tertiaryText)
        .redacted(reason: .placeholder)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Loading price"))
        .accessibilityIdentifier("price.loading")
    }
}

import SwiftUI

/// C03: how the product's score is made. The three parts with their points,
/// the total and band, the bands, that allergies and diet never change it,
/// and the sources. The formula is UMEVA's own.
struct ProductScoreSheet: View {
    let result: ProductCheckResult

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    private var score: ProductScore { result.score }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: VESSSpacing.lg) {
                header
                VStack(spacing: VESSSpacing.lg) {
                    part("Nutrition", detail: nutritionDetail, points: score.nutrition, of: 60)
                    part("Processing", detail: processingDetail, points: score.processing, of: 20)
                    part("Additives", detail: additivesDetail, points: score.additives, of: ProductScore.additivesMaximum)
                }
                VESSHairline()
                total
                VStack(alignment: .leading, spacing: VESSSpacing.xs) {
                    Text("80–100 Good · 50–79 Fair · 25–49 Poor · 0–24 Bad.")
                    if score.processingUnknown, score.total != nil {
                        Text("Processing isn't known, so the other two parts are scaled up to 100.")
                    }
                    Text("Your allergies and diet never change the score; UMEVA shows them separately, for you.")
                }
                .vessTextStyle(.bodyS)
                .foregroundStyle(VESSColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                sources
                    .vessRowStyle(.cards, onCardSurface: true)
                    .vessSentenceCaseHeaders()
            }
            .padding(.horizontal, VESSSpacing.screenInset)
            .padding(.top, VESSSpacing.xl)
            .padding(.bottom, VESSSpacing.xl)
        }
        .background(VESSColor.card)
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(VESSRadius.sheet)
        .presentationBackground(VESSColor.card)
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                Text("How the score works")
                    .vessTextStyle(.titleL)
                    .foregroundStyle(VESSColor.text)
                    .accessibilityAddTraits(.isHeader)
                Text(verbatim: score.total.map { String(localized: "\(result.product.food.displayName) · \($0) of 100") }
                     ?? result.product.food.displayName)
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: VESSSpacing.sm)
            VESSSheetCloseButton { dismiss() }
                .accessibilityIdentifier("productScore.close")
        }
    }

    // MARK: Parts

    private var nutritionDetail: Text {
        result.product.nutriScore.map { Text("Nutri-Score \($0.letter)") } ?? Text("Nutri-Score not in the product data")
    }

    private var processingDetail: Text {
        guard let group = result.product.novaGroup else { return Text("NOVA not in the product data") }
        let phrase: LocalizedStringResource = switch group {
        case 1: "minimally processed"
        case 2: "processed culinary ingredient"
        case 3: "processed"
        default: "ultra-processed"
        }
        return Text("NOVA \(group), \(Text(phrase))")
    }

    /// "2, none with an overexposure risk" or "3, 1 with a high risk".
    private var additivesDetail: Text {
        let known = AdditivesTable.additives(for: result.product.additiveTags)
        let high = known.filter { $0.risk == .high }.count
        let moderate = known.filter { $0.risk == .moderate }.count
        if known.isEmpty { return Text("None listed") }
        switch (high, moderate) {
        case (0, 0): return Text("\(known.count), none with an overexposure risk")
        case (_, 0): return Text("\(known.count), \(high) with a high risk")
        case (0, _): return Text("\(known.count), \(moderate) with a moderate risk")
        default: return Text("\(known.count), \(high) high and \(moderate) moderate risk")
        }
    }

    private func part(_ title: LocalizedStringResource, detail: Text, points: Int?, of maximum: Int) -> some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xs) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .vessTextStyle(.bodyMStrong)
                        .foregroundStyle(VESSColor.text)
                    detail
                        .vessTextStyle(.bodyS)
                        .foregroundStyle(VESSColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: VESSSpacing.sm)
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(verbatim: points.map(String.init) ?? "—")
                        .vessTextStyle(.numberRow)
                        .foregroundStyle(VESSColor.text)
                    Text(verbatim: "/ \(maximum)")
                        .vessTextStyle(.caption)
                        .foregroundStyle(VESSColor.tertiaryText)
                }
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(VESSColor.chartTrack)
                    Capsule()
                        .fill(VESSMetricKind.fuel.tint)
                        .frame(width: proxy.size.width * Double(points ?? 0) / Double(maximum))
                }
            }
            .frame(height: 5)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(points.map { Text("\($0) of \(maximum) points") } ?? Text("Not known"))
    }

    private var total: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Score")
                .vessTextStyle(.bodyMStrong)
                .foregroundStyle(VESSColor.text)
            Spacer(minLength: VESSSpacing.sm)
            Group {
                if let total = score.total, let band = score.band {
                    Text("\(total) / 100 · \(Text(band.titleResource))")
                } else {
                    Text("Not enough data")
                }
            }
            .vessTextStyle(.numberRow)
            .foregroundStyle(VESSColor.text)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Sources

    private struct Source: Identifiable {
        let id: String
        let title: LocalizedStringResource
        let detail: LocalizedStringResource
        let url: URL?
    }

    private static let sourceList: [Source] = [
        Source(id: "nutriscore", title: "Nutri-Score", detail: "Santé publique France, 2023 algorithm, as computed by Open Food Facts",
               url: URL(string: "https://www.santepubliquefrance.fr/en/nutri-score")),
        Source(id: "nova", title: "NOVA classification", detail: "Monteiro et al., 2019",
               url: URL(string: "https://doi.org/10.1017/S1368980018003762")),
        Source(id: "efsa", title: "Food additives", detail: "EFSA re-evaluations",
               url: URL(string: "https://www.efsa.europa.eu/en/topics/topic/food-additive-re-evaluations")),
        Source(id: "off", title: "Product data", detail: "Open Food Facts · ODbL",
               url: URL(string: "https://world.openfoodfacts.org/")),
    ]

    private var sources: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xs) {
            VESSSectionHeader(title: "Sources")
            VESSRowGroup {
                ForEach(Self.sourceList) { source in
                    Button {
                        if let url = source.url { openURL(url) }
                    } label: {
                        VESSListRow(title: Text(source.title), subtitle: Text(source.detail), subtitleLineLimit: 2)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(.isLink)
                }
            }
            ProductCheckSourcesLink()
        }
    }
}

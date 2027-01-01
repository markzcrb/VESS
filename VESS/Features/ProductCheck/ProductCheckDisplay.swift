import SwiftUI

/// One product check as the screens show it: the product, its score and
/// what it means for this user. Worked out once from the domain rules.
struct ProductCheckResult: Identifiable, Equatable {
    let lookup: ProductCheckLookup
    let score: ProductScore
    let fit: ProductFit
    /// The barcode as scanned, which names the check.
    let barcode: String

    var id: String { barcode }
    var product: ProductFacts { lookup.product }

    init(_ lookup: ProductCheckLookup, barcode: String, profile: UserProfile?) {
        self.lookup = lookup
        self.barcode = barcode
        score = ProductScore(lookup.product)
        fit = ProductFit.check(lookup.product, preferences: profile?.preferences ?? NutritionPreferences(),
                               allergies: profile?.allergies ?? [])
    }

    /// "Verde · 375 g · 8 580000 123456". The size and the barcode keep
    /// their own spaces unbroken; the line wraps only between the parts.
    var subtitle: String {
        [product.food.brand, product.quantity.map(Self.unbroken), Self.unbroken(BarcodeScannerView.grouped(barcode))]
            .compactMap { $0?.isEmpty == false ? $0 : nil }
            .joined(separator: " · ")
    }

    nonisolated private static func unbroken(_ text: String) -> String {
        text.replacingOccurrences(of: " ", with: "\u{00A0}")
    }

    /// The ring's fill: the score out of 100, empty without one.
    var ringProgress: Double { Double(score.total ?? 0) / 100 }
    var ringValue: String { score.total.map(String.init) ?? "—" }
}

// MARK: - For you, in words

extension ProductFit {
    /// C01's pill: the most important conflict, allergy first.
    var pillText: Text? {
        if let allergen = allergens.first {
            return Text("Contains \(Text(allergen.phrase)) · your allergy")
        }
        if let allergen = traces.first {
            return Text("May contain \(Text(allergen.phrase)) · your allergy")
        }
        if let item = avoid.first {
            return Text("Contains \(item.lowercased()) · you don't eat it")
        }
        if dietFit == .doesNotFit, let diet {
            return Text("Not \(Text(diet.adjective)) · your diet")
        }
        return nil
    }

    /// "Pescatarian: fits your diet."
    var dietLine: Text? {
        guard let diet, let dietFit else { return nil }
        switch dietFit {
        case .fits: return Text("\(Text(diet.title)): fits your diet")
        case .doesNotFit: return Text("\(Text(diet.title)): doesn't fit your diet")
        case .unknown: return Text("\(Text(diet.title)): not clear from the product data")
        }
    }
}

extension Allergen {
    /// Inside a sentence: "Contains gluten", "May contain tree nuts".
    var phrase: LocalizedStringResource {
        switch self {
        case .gluten: "gluten"
        case .crustaceans: "shellfish"
        case .eggs: "eggs"
        case .fish: "fish"
        case .peanuts: "peanuts"
        case .soy: "soy"
        case .milk: "milk"
        case .nuts: "tree nuts"
        case .celery: "celery"
        case .mustard: "mustard"
        case .sesame: "sesame"
        case .sulphites: "sulphites"
        case .lupin: "lupin"
        case .molluscs: "molluscs"
        }
    }
}

extension Diet {
    /// "Not vegetarian".
    var adjective: LocalizedStringResource {
        switch self {
        case .noRestrictions: "restricted"
        case .pescatarian: "pescatarian"
        case .vegetarian: "vegetarian"
        case .vegan: "vegan"
        case .flexitarian: "flexitarian"
        }
    }
}

// MARK: - Pieces

/// Open Food Facts' front photo, or a quiet tile with a barcode while it
/// loads or when there is none. Never a stock image.
struct ProductPhoto: View {
    let url: URL?
    /// A fixed size: at accessibility sizes the text grows, not the photo.
    private let size: CGFloat = 64

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: VESSRadius.thumbnail, style: .continuous)
        AsyncImage(url: url) { phase in
            if let image = phase.image {
                image.resizable().scaledToFill()
            } else {
                VESSColor.fill.overlay {
                    Image(systemName: "barcode")
                        .foregroundStyle(VESSColor.decorative)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(shape)
        .accessibilityHidden(true)
    }
}

/// The amber pill under the verdict (C01).
struct ProductConflictPill: View {
    let text: Text

    var body: some View {
        HStack(spacing: VESSSpacing.xs) {
            Circle()
                .fill(VESSColor.warning)
                .frame(width: 6, height: 6)
                .accessibilityHidden(true)
            text
                .vessTextStyle(.bodyS)
                .foregroundStyle(VESSColor.warningText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, VESSSpacing.sm)
        .padding(.vertical, VESSSpacing.xs - 2)
        .background(VESSColor.warningTint, in: Capsule())
    }
}

/// The product's score ring (C01, C02): neutral like Fuel, the score and
/// "SCORE" inside. The hero ring's type is sized for 248 pt, so this one
/// sets its own; the ring keeps its size, so its text stops at Large
/// (VoiceOver reads the score in full).
struct ProductScoreRing: View {
    let result: ProductCheckResult
    let diameter: CGFloat
    var valueStyle: VESSTextStyle = .displayM

    var body: some View {
        ZStack {
            VESSRingShape(progress: result.ringProgress, tint: VESSMetricKind.fuel.tint,
                          lineWidth: VESSRing.lineWidth(diameter: diameter))
            VStack(spacing: 0) {
                Text(verbatim: result.ringValue)
                    .vessTextStyle(valueStyle)
                    .foregroundStyle(VESSColor.text)
                Text("Score")
                    .vessTextStyle(.labelCapsS)
                    .foregroundStyle(VESSColor.secondaryText)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(VESSRing.lineWidth(diameter: diameter) + VESSSpacing.xxs)
            .dynamicTypeSize(...DynamicTypeSize.large)
        }
        .frame(width: diameter, height: diameter)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Score"))
        .accessibilityValue(result.score.total.map { Text("\($0) of 100, \(Text(ProductScore.band(for: $0).titleResource))") }
                            ?? Text(ProductScore.notEnoughData))
    }
}

extension ProductScore.Band {
    var titleResource: LocalizedStringResource {
        switch self {
        case .good: "Good"
        case .fair: "Fair"
        case .poor: "Poor"
        case .bad: "Bad"
        }
    }
}

/// "Sources and methods →": the product check's section, in a sheet over
/// the check (these screens are sheets, without a navigation stack).
struct ProductCheckSourcesLink: View {
    var title: LocalizedStringResource = "Sources and methods"
    @State private var isShown = false

    var body: some View {
        VESSTextLink(title: title) { isShown = true }
            .accessibilityIdentifier("productCheck.sources")
        .sheet(isPresented: $isShown) {
            NavigationStack {
                SourcesView(focus: .productCheck)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            VESSSheetCloseButton { isShown = false }
                        }
                        .vessSharedBackgroundHidden()
                    }
            }
        }
    }
}

/// The product's header (C01, C02): photo, name, "Brand · size · barcode"
/// and Close. At accessibility sizes the name and line take the full width
/// under the photo and Close, so they never break mid-word.
struct ProductHeader: View {
    let result: ProductCheckResult
    let closeIdentifier: String
    /// `nil` when the sheet's pinned header holds ✕ (the full check).
    let onClose: (() -> Void)?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: VESSSpacing.sm) {
                HStack(alignment: .top) {
                    ProductPhoto(url: result.product.imageURL)
                    Spacer()
                    close
                }
                titles
            }
        } else {
            HStack(alignment: .top, spacing: VESSSpacing.sm) {
                ProductPhoto(url: result.product.imageURL)
                titles.frame(maxWidth: .infinity, alignment: .leading)
                close
            }
        }
    }

    private var titles: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
            Text(verbatim: result.product.food.displayName)
                .vessTextStyle(.titleL)
                .foregroundStyle(VESSColor.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: result.subtitle)
                .vessTextStyle(.bodyS)
                .foregroundStyle(VESSColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private var close: some View {
        if let onClose {
            VESSSheetCloseButton(action: onClose)
                .accessibilityIdentifier(closeIdentifier)
        }
    }
}

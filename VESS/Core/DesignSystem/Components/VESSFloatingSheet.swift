import SwiftUI

/// A small sheet: a number editor, a confirmation, AI sign-in, AI consent.
///
/// On iOS 26 it is the system's floating sheet: Liquid Glass, the system
/// corner radius and inset, no custom background. On iOS 18 it keeps the
/// elevated card background and the 32 pt radius. Either way the detent is
/// the content's height (until it reaches the large detent at AX sizes,
/// where the content scrolls). Large sheets (search, product card, diary)
/// stay opaque and don't use this.
///
///     ScrollView { content.vessMeasuresFloatingSheet($height) }
///         .vessFloatingSheet("confirm", contentHeight: height)
extension View {
    /// The presentation of a small floating sheet, sized to `contentHeight`
    /// (0 until measured). `kind` names the sheet: it opens at the height
    /// this kind last measured, so it doesn't open at medium and then jump.
    /// Never measured yet, the content stays hidden until it is.
    /// `brandBackground` fills the sheet with `VESSBrandGradient` instead
    /// (sign-in only), clipped to the system's sheet shape; the content
    /// then skips `vessFloatingSheetBackground()`.
    func vessFloatingSheet(_ kind: String, contentHeight: CGFloat, brandBackground: Bool = false) -> some View {
        modifier(VESSFloatingSheetPresentation(kind: kind, contentHeight: contentHeight, brandBackground: brandBackground))
    }

    /// Reports the content's height to `height`, for `vessFloatingSheet`.
    func vessMeasuresFloatingSheet(_ height: Binding<CGFloat>) -> some View {
        onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height.wrappedValue = $0 }
    }

    /// The sheet's own background: none on iOS 26 (the system glass shows),
    /// the elevated card before. `dense`: on iOS 26 a near-opaque card fill
    /// inside the glass, which then shows only as a thin edge (for a sheet
    /// over busy content, such as the rest timer over the set checks).
    func vessFloatingSheetBackground(dense: Bool = false) -> some View {
        modifier(VESSFloatingSheetBackground(dense: dense))
    }
}

private struct VESSFloatingSheetPresentation: ViewModifier {
    let kind: String
    let contentHeight: CGFloat
    let brandBackground: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// The last measured height per sheet kind and text size. In memory only.
    private static var measured: [String: CGFloat] = [:]

    private var key: String { "\(kind).\(dynamicTypeSize)" }

    func body(content: Content) -> some View {
        let height = contentHeight > 0 ? contentHeight : Self.measured[key]
        let detents: Set<PresentationDetent> = height.map { [.height($0)] } ?? [.medium]
        let measuring = content
            .opacity(height == nil ? 0 : 1)
            .onChange(of: contentHeight, initial: true) { _, new in
                if new > 0 { Self.measured[key] = new }
            }
        if #available(iOS 26, *) {
            measuring
                .presentationDetents(detents)
                .modifier(BrandSheetBackground(isOn: brandBackground, otherwise: nil))
                // A sheet's rows never inherit the card style of the page that opens it.
                .vessRowStyle(.hairline)
        } else {
            measuring
                .presentationDetents(detents)
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(VESSRadius.sheet)
                .modifier(BrandSheetBackground(isOn: brandBackground, otherwise: VESSColor.card))
                .vessRowStyle(.hairline)
        }
    }
}

/// The brand gradient as the sheet's background, else `otherwise` (none:
/// the system's own).
private struct BrandSheetBackground: ViewModifier {
    let isOn: Bool
    let otherwise: Color?

    func body(content: Content) -> some View {
        if isOn {
            content.presentationBackground { VESSBrandGradient(placement: .topBand) }
        } else if let otherwise {
            content.presentationBackground(otherwise)
        } else {
            content
        }
    }
}

private struct VESSFloatingSheetBackground: ViewModifier {
    let dense: Bool

    /// The dense fill's opacity: the content behind no longer reads through.
    private static let denseOpacity: Double = 0.97
    /// How far the dense fill stays inside the sheet's edge, so the glass
    /// rim still shows.
    private static let glassEdge: CGFloat = 1.5

    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            if dense {
                content.background {
                    ConcentricRectangle()
                        .fill(VESSColor.card.opacity(Self.denseOpacity))
                        .padding(Self.glassEdge)
                        .ignoresSafeArea()
                }
            } else {
                content
            }
        } else {
            content.background(VESSColor.card)
        }
    }
}

/// A floating sheet's header: an optional symbol, a large leading title and
/// at most one secondary line.
struct VESSFloatingSheetHeader: View {
    let title: LocalizedStringResource
    var message: LocalizedStringResource?
    var systemImage: String?

    @ScaledMetric(relativeTo: .title) private var symbolSize: CGFloat = VESSSize.sheetSymbol

    var body: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xs) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: min(symbolSize, VESSSize.sheetSymbol * VESSSize.sheetSymbolMaxScale), weight: .semibold))
                    .foregroundStyle(VESSColor.text)
                    .padding(.bottom, VESSSpacing.sm)
                    .accessibilityHidden(true)
            }
            Text(title)
                .vessTextStyle(.sheetTitle)
                .foregroundStyle(VESSColor.text)
                .accessibilityAddTraits(.isHeader)
            if let message {
                Text(message)
                    .vessTextStyle(.bodyM)
                    .foregroundStyle(VESSColor.secondaryText)
            }
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

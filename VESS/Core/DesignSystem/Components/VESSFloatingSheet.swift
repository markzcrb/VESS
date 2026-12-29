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
///         .vessFloatingSheet(contentHeight: height)
extension View {
    /// The presentation of a small floating sheet, sized to `contentHeight`
    /// (0 before the first layout: medium until then).
    func vessFloatingSheet(contentHeight: CGFloat) -> some View {
        modifier(VESSFloatingSheetPresentation(contentHeight: contentHeight))
    }

    /// Reports the content's height to `height`, for `vessFloatingSheet`.
    func vessMeasuresFloatingSheet(_ height: Binding<CGFloat>) -> some View {
        onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height.wrappedValue = $0 }
    }

    /// The sheet's own background: none on iOS 26 (the system glass shows),
    /// the elevated card before.
    func vessFloatingSheetBackground() -> some View {
        modifier(VESSFloatingSheetBackground())
    }
}

private struct VESSFloatingSheetPresentation: ViewModifier {
    let contentHeight: CGFloat

    func body(content: Content) -> some View {
        let detents: Set<PresentationDetent> = contentHeight > 0 ? [.height(contentHeight)] : [.medium]
        if #available(iOS 26, *) {
            content
                .presentationDetents(detents)
                // A sheet's rows never inherit the card style of the page that opens it.
                .vessRowStyle(.hairline)
        } else {
            content
                .presentationDetents(detents)
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(VESSRadius.sheet)
                .presentationBackground(VESSColor.card)
                .vessRowStyle(.hairline)
        }
    }
}

private struct VESSFloatingSheetBackground: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content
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

    @ScaledMetric(relativeTo: .title) private var symbolSize: CGFloat = 34

    var body: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xs) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: min(symbolSize, 34 * 1.6), weight: .semibold))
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

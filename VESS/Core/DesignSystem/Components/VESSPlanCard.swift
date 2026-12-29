import SwiftUI

/// FeatureRow (P02): an outline symbol in a raised square, a title and one
/// line of detail.
struct VESSFeatureRow: View {
    let systemImage: String
    let title: Text
    let detail: Text

    @ScaledMetric(relativeTo: .body) private var tile: CGFloat = 40

    var body: some View {
        HStack(alignment: .top, spacing: VESSSpacing.md) {
            Image(systemName: systemImage)
                .font(.body)
                .foregroundStyle(VESSColor.secondaryText)
                .frame(width: tile, height: tile)
                .background(VESSColor.fill, in: RoundedRectangle(cornerRadius: VESSRadius.thumbnail, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: VESSRadius.thumbnail, style: .continuous).strokeBorder(VESSColor.divider))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                title
                    .vessTextStyle(.bodyMStrong)
                    .foregroundStyle(VESSColor.text)
                detail
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
}

/// PlanCard (P02): the plan's caps name with the selection mark on its
/// line (a check when chosen, an empty circle otherwise), the price with a
/// small period suffix ("39,99 € /year"), the billing line ("Billed
/// yearly") and a secondary price line. An optional pill ("Save 52 %")
/// sits on the card's top edge, over the border. Both cards have the same
/// rows (the secondary line's place is reserved when a card has none), so
/// names, prices and billing lines share baselines. In a row, give the row
/// `.fixedSize(horizontal: false, vertical: true)` so the cards share the
/// taller one's height, and leave half a pill of room above it.
struct VESSPlanCard: View {
    let title: LocalizedStringResource
    let price: Text
    /// Small, after the price: "/year". Give it a spoken label ("per year").
    var suffix: Text?
    /// The billing line under the price.
    let period: Text
    var secondary: Text?
    /// On the card's top edge when set.
    var badge: Text?
    let isSelected: Bool
    let action: () -> Void

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: VESSRadius.large, style: .continuous)
    }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: VESSSpacing.xs) {
                HStack(alignment: .center, spacing: VESSSpacing.xs) {
                    Text(title)
                        .vessTextStyle(.labelCaps)
                        .foregroundStyle(VESSColor.text)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    mark
                }
                VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                    HStack(alignment: .firstTextBaseline, spacing: VESSSpacing.xxs) {
                        price
                            .vessTextStyle(.displayM)
                            .foregroundStyle(VESSColor.text)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        suffix?
                            .vessTextStyle(.bodyS)
                            .foregroundStyle(VESSColor.secondaryText)
                            .fixedSize()
                    }
                    period
                        .vessTextStyle(.bodyS)
                        .foregroundStyle(VESSColor.text)
                        .fixedSize(horizontal: false, vertical: true)
                    // Reserved when empty, so both cards keep one structure.
                    (secondary ?? Text(verbatim: " "))
                        .vessTextStyle(.bodyS)
                        .foregroundStyle(VESSColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityHidden(secondary == nil)
                }
                Spacer(minLength: 0)
            }
            .padding(VESSSpacing.md)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(VESSColor.card, in: shape)
            .overlay(shape.strokeBorder(isSelected ? VESSColor.accent : VESSColor.divider, lineWidth: isSelected ? 2 : 1))
            .overlay(alignment: .top) { pill }
            .contentShape(shape)
        }
        .buttonStyle(.vessPress)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .vessHaptic(.selection, trigger: isSelected)
    }

    /// Centred on the top edge, over the border; opaque so the border
    /// doesn't run through it. Outside the layout: the row leaves room.
    @ViewBuilder private var pill: some View {
        if let badge {
            VESSTag(text: badge, tone: .accent)
                .lineLimit(1)
                .fixedSize()
                .background(VESSColor.card, in: RoundedRectangle(cornerRadius: VESSRadius.tag, style: .continuous))
                // A zero-height frame centres the pill on the edge.
                .frame(height: 0)
        }
    }

    /// A check on the chosen card, an empty circle of the same size on the other.
    private var mark: some View {
        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
            .font(.subheadline)
            .foregroundStyle(isSelected ? VESSColor.accent : VESSColor.secondaryText)
            .accessibilityHidden(true)
    }
}

#Preview("Plans") {
    VStack(spacing: VESSSpacing.lg) {
        VESSFeatureRow(systemImage: "bubble.left", title: Text(verbatim: "AI Coach"),
                       detail: Text(verbatim: "\(UMEVAPlusLimits.plus.coachQuestions) questions a day, with charts from your own data"))
        HStack(spacing: VESSSpacing.sm) {
            VESSPlanCard(title: "Annual", price: Text(verbatim: "39,99 €"),
                         suffix: Text(verbatim: "/year"), period: Text(verbatim: "Billed yearly"), secondary: Text(verbatim: "3,33 € a month"),
                         badge: Text(verbatim: "Save 52 %"), isSelected: true) {}
            VESSPlanCard(title: "Monthly", price: Text(verbatim: "6,99 €"),
                         suffix: Text(verbatim: "/month"), period: Text(verbatim: "Billed monthly"), isSelected: false) {}
        }
        .fixedSize(horizontal: false, vertical: true)
    }
    .padding()
    .background(VESSColor.background)
    .preferredColorScheme(.dark)
}

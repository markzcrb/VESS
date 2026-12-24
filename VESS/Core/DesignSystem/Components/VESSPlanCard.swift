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

/// PlanCard (P02): the plan's caps name with an optional pill ("Save 52 %"),
/// the price with a small period suffix ("39,99 € /year"), the billing line
/// ("Billed yearly", "7 days free, then billed yearly") and a secondary
/// price line; a check
/// on the chosen card's corner. Both cards have the same structure: the
/// pill's place and the secondary line are reserved when a card has none,
/// and the name is measured against every plan's name (`peerTitles`), so
/// both cards put the pill on the name's line or both under it, and their
/// prices share a baseline. In a row, give the row `.fixedSize(horizontal:
/// false, vertical: true)` so the cards share the taller one's height.
struct VESSPlanCard: View {
    let title: LocalizedStringResource
    /// Every card's title in the row, this one's included.
    var peerTitles: [LocalizedStringResource] = []
    let price: Text
    /// Small, after the price: "/year". Give it a spoken label ("per year").
    var suffix: Text?
    /// The billing line under the price.
    let period: Text
    var secondary: Text?
    /// The pill's text; shown when `showsBadge`, otherwise only its place.
    var badge: Text = Text(verbatim: "\u{2212}0%")
    var showsBadge = false
    let isSelected: Bool
    let action: () -> Void

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: VESSRadius.large, style: .continuous)
    }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: VESSSpacing.xs) {
                labelRow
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
            // The check sits on the corner, so the name and pill keep the row.
            .overlay(alignment: .topTrailing) { check.padding(VESSSpacing.xs) }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .vessHaptic(.selection, trigger: isSelected)
    }

    /// Name and pill on one line when both fit, otherwise the pill on its
    /// own line; never cut. The one-line version is measured with every
    /// plan's name (hidden), so every card in the row decides alike.
    private var labelRow: some View {
        ViewThatFits(in: .horizontal) {
            ZStack(alignment: .leading) {
                ForEach(Array(peerTitles.enumerated()), id: \.offset) { _, peer in
                    inline(peer).hidden()
                }
                inline(title)
            }
            // Clear of the check on the corner.
            .padding(.trailing, VESSSpacing.md)
            VStack(alignment: .leading, spacing: VESSSpacing.xs) {
                caps(title)
                pill
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func inline(_ text: LocalizedStringResource) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: VESSSpacing.xs) {
            caps(text)
            pill
        }
        .fixedSize()
    }

    private func caps(_ text: LocalizedStringResource) -> some View {
        Text(text)
            .vessTextStyle(.labelCaps)
            .foregroundStyle(VESSColor.text)
            .lineLimit(1)
    }

    /// A card without a pill keeps its place, so both prices line up.
    private var pill: some View {
        VESSTag(text: badge, tone: .accent)
            .lineLimit(1)
            .fixedSize()
            .opacity(showsBadge ? 1 : 0)
            .accessibilityHidden(!showsBadge)
    }

    /// On the chosen card's corner.
    private var check: some View {
        Image(systemName: "checkmark.circle.fill")
            .font(.subheadline)
            .foregroundStyle(VESSColor.accent)
            .opacity(isSelected ? 1 : 0)
            .accessibilityHidden(true)
    }
}

#Preview("Plans") {
    VStack(spacing: VESSSpacing.lg) {
        VESSFeatureRow(systemImage: "bubble.left", title: Text(verbatim: "AI Coach"),
                       detail: Text(verbatim: "\(UMEVAPlusLimits.plus.coachQuestions) questions a day, with charts from your own data"))
        HStack(spacing: VESSSpacing.sm) {
            VESSPlanCard(title: "Annual", peerTitles: ["Annual", "Monthly"], price: Text(verbatim: "39,99 €"),
                         suffix: Text(verbatim: "/year"), period: Text(verbatim: "7 days free, then billed yearly"), secondary: Text(verbatim: "3,33 € a month"),
                         badge: Text(verbatim: "Save 52 %"), showsBadge: true, isSelected: true) {}
            VESSPlanCard(title: "Monthly", peerTitles: ["Annual", "Monthly"], price: Text(verbatim: "6,99 €"),
                         suffix: Text(verbatim: "/month"), period: Text(verbatim: "3 days free, then billed monthly"), badge: Text(verbatim: "Save 52 %"), isSelected: false) {}
        }
        .fixedSize(horizontal: false, vertical: true)
    }
    .padding()
    .background(VESSColor.background)
    .preferredColorScheme(.dark)
}

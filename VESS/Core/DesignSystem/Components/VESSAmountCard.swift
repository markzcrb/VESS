import SwiftUI

/// An amount to log or add (wave 8, item 5): one solid card with an
/// optional kicker, the unit or serving choices as one set of equal-height
/// chips, the amount between glass round − and + buttons, and the
/// nutrition line for that amount. Food detail and Add ingredient.
///
/// The choices wrap (`VESSChipFlow`) and stack one per line at
/// accessibility sizes. The card is a card row's surface
/// (`vessRowCardBackground`): `card` tone, or `fill` on a card surface.
/// Callers keep their own haptics and accessibility on the amount. The
/// choices and the footer drop out when empty; footer lines stack
/// `xxs` apart.
struct VESSAmountCard<Choices: View, Amount: View, Footer: View>: View {
    var title: Text?
    var decreaseLabel: LocalizedStringResource = "Less"
    var increaseLabel: LocalizedStringResource = "More"
    var canDecrease = true
    var canIncrease = true
    let decrease: () -> Void
    let increase: () -> Void
    @ViewBuilder let choices: Choices
    @ViewBuilder let amount: Amount
    @ViewBuilder let footer: Footer

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.md) {
            if let title {
                title
                    .vessTextStyle(.labelCapsS)
                    .foregroundStyle(VESSColor.tertiaryText)
                    .lineLimit(2)
            }
            // Each section only when it has content, so an empty one leaves
            // no gap in the card's spacing.
            Group(subviews: choices) { chips in
                if !chips.isEmpty {
                    Group {
                        if dynamicTypeSize.isAccessibilitySize {
                            VStack(alignment: .leading, spacing: VESSSpacing.xs) { chips }
                        } else {
                            VESSChipFlow { chips }
                        }
                    }
                    .accessibilityElement(children: .contain)
                }
            }

            HStack(spacing: VESSSpacing.md) {
                VESSIconButton(systemImage: "minus", label: decreaseLabel, variant: .glass, action: decrease)
                    .disabled(!canDecrease)
                Spacer(minLength: 0)
                amount
                Spacer(minLength: 0)
                VESSIconButton(systemImage: "plus", label: increaseLabel, variant: .glass, action: increase)
                    .disabled(!canIncrease)
            }

            Group(subviews: footer) { lines in
                if !lines.isEmpty {
                    VStack(alignment: .leading, spacing: VESSSpacing.xxs) { lines }
                        .vessTextStyle(.bodyS)
                        .foregroundStyle(VESSColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(VESSSpacing.lg)
        .vessRowCardBackground()
    }
}

#Preview("Amount card") {
    @Previewable @State var grams = 150.0
    @Previewable @State var unit = 0
    let units = ["g", "tin (240\u{00A0}g)", "cup"]
    ScrollView {
        VESSAmountCard(
            title: Text(verbatim: "CHICKPEAS"),
            canDecrease: grams > 10,
            decrease: { grams -= 10 },
            increase: { grams += 10 }
        ) {
            ForEach(units.indices, id: \.self) { index in
                VESSChip(title: LocalizedStringResource(stringLiteral: units[index]), isSelected: unit == index) { unit = index }
            }
        } amount: {
            Text(verbatim: "\(Int(grams)) g")
                .vessTextStyle(.displayM)
                .foregroundStyle(VESSColor.text)
        } footer: {
            Text(verbatim: "246 kcal · 13 g protein · 41 g carbs · 4 g fat")
        }
        .padding(VESSSpacing.screenInset)
    }
    .background(VESSColor.background)
}

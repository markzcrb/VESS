import SwiftUI

/// The full nutrition label: Carbs (fibre, sugars), Fat (saturated, mono,
/// poly, trans), Other (cholesterol, salt, sodium), Vitamins and Minerals
/// with % of the EU NRV. Each section folds; an unknown value is "—", never
/// 0; a value that leaves out foods without data says "partial".
struct NutritionFactsList: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let facts: NutritionFacts
    /// Bars of % NRV under vitamins and minerals (the day's Nutrients).
    var showsBars = false
    /// Sections that start folded.
    var folded: Set<NutrientSection> = []

    @State private var open: Set<NutrientSection>?

    var body: some View {
        let sections = NutritionLabel.sections(facts)
        let isOpen = open ?? Set(NutrientSection.allCases).subtracting(folded)
        VStack(alignment: .leading, spacing: VESSSpacing.lg) {
            ForEach(sections) { section in
                VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
                    header(section.section, isOpen: isOpen.contains(section.section))
                    if isOpen.contains(section.section) {
                        VESSRowGroup {
                            ForEach(section.rows) { row in
                                NutrientRow(row: row, showsBar: showsBars && row.percentOfNRV != nil)
                            }
                        }
                    }
                }
            }
        }
        // One card per nutrient under a bold sentence-case header, wherever
        // the label shows (food, recipe, the day's Nutrients).
        .vessRowStyle(.cards)
    }

    private func header(_ section: NutrientSection, isOpen: Bool) -> some View {
        Button {
            var current = open ?? Set(NutrientSection.allCases).subtracting(folded)
            if isOpen { current.remove(section) } else { current.insert(section) }
            withAnimation(reduceMotion ? nil : VESSMotion.selection) { open = current }
        } label: {
            HStack {
                // The card-row header's type and inset (`VESSSectionHeader`).
                Text(section.title)
                    .vessTextStyle(.sectionHeader)
                    .foregroundStyle(VESSColor.text)
                Spacer()
                Image(systemName: isOpen ? "chevron.up" : "chevron.down")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(VESSColor.tertiaryText)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, VESSRowCard.headerInset)
            .frame(minHeight: VESSHitTarget.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isHeader)
        .accessibilityValue(isOpen ? Text("Expanded") : Text("Collapsed"))
        .accessibilityHint(isOpen ? Text("Hides the values") : Text("Shows the values"))
    }
}

/// "Vitamin C · 12 mg · 15 %", with "partial" under the name when some
/// foods have no data, and an optional bar of the % NRV.
private struct NutrientRow: View {
    let row: NutritionLabel.Row
    let showsBar: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xs) {
            VESSRow(title: Text(row.title), subtitle: row.isPartial ? Text("partial: some foods have no data") : nil, subtitleLineLimit: 2, leading: { EmptyView() }, trailing: {
                HStack(spacing: VESSSpacing.sm) {
                    Text(verbatim: row.value.map { VESSFormat.nutrient($0, unit: row.unit) } ?? "—")
                        .vessTextStyle(.bodyM)
                        .monospacedDigit()
                        .foregroundStyle(row.value == nil ? VESSColor.tertiaryText : VESSColor.text)
                    if let percent = row.percentOfNRV {
                        Text(verbatim: VESSFormat.percentOfNRV(percent))
                            .vessTextStyle(.bodyS)
                            .monospacedDigit()
                            .foregroundStyle(VESSColor.secondaryText)
                            .frame(minWidth: dynamicTypeSize.isAccessibilitySize ? nil : 44, alignment: .trailing)
                    }
                }
            }, appliesCardInsets: false)
            if showsBar, let percent = row.percentOfNRV {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(VESSColor.chartTrack)
                        Capsule().fill(VESSColor.text)
                            .frame(width: proxy.size.width * min(percent / 100, 1))
                    }
                }
                .frame(height: 4)
                .padding(.bottom, VESSSpacing.sm)
                .accessibilityHidden(true)
            }
        }
        // The card's insets around the row and its bar.
        .vessRowCardInsets(hasSubtitle: row.isPartial)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(row.title))
        .accessibilityValue(accessibilityValue)
    }

    private var accessibilityValue: Text {
        guard let value = row.value else { return Text("No data") }
        let amount = VESSFormat.nutrient(value, unit: row.unit)
        let percent = row.percentOfNRV.map { Text(", \(VESSFormat.percentOfNRV($0)) of the reference value") } ?? Text(verbatim: "")
        let partial = row.isPartial ? Text(", partial: some foods have no data") : Text(verbatim: "")
        return Text("\(amount)\(percent)\(partial)")
    }
}

/// What the list's values are for: "Per 100 g", "Per serving", "Today".
struct NutritionFactsBasis: View {
    let text: Text

    var body: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
            text
                .vessTextStyle(.bodyS)
                .foregroundStyle(VESSColor.secondaryText)
            Text("% of the EU reference value for adults (NRV).")
                .vessTextStyle(.caption)
                .foregroundStyle(VESSColor.tertiaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

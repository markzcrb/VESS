import SwiftUI

// MARK: - Shared header

/// A diary section header: TRACKED CAPS title with a quiet detail at the
/// trailing edge, such as "540 kcal · 07:45", or "—" when empty.
private struct DiaryHeader: View {
    let title: LocalizedStringResource
    var detail: Text?
    /// A link to the section's own screen: a chevron after the title.
    var isLink = false

    /// On a page with sentence-case headers: the card-row header style.
    @Environment(\.vessSentenceCaseHeaders) private var sentenceCase

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: VESSSpacing.xs) {
                titleText
                Spacer(minLength: VESSSpacing.md)
                detailText
            }
            VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                titleText
                detailText
            }
        }
        // Over the card rows, inset like VESSSectionHeader (settings-rows.png).
        .padding(.horizontal, sentenceCase ? VESSRowCard.headerInset : 0)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var titleText: some View {
        HStack(spacing: 2) {
            Text(title)
                .vessTextStyle(sentenceCase ? .titleL : .labelCaps)
            if isLink {
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(VESSColor.tertiaryText)
                    .accessibilityHidden(true)
            }
        }
        .foregroundStyle(sentenceCase ? VESSColor.text : VESSColor.secondaryText)
    }

    private var detailText: some View {
        (detail ?? Text(verbatim: "—"))
            .vessTextStyle(sentenceCase ? .bodyM : .bodyS)
            .foregroundStyle(VESSColor.secondaryText)
            .vessNumericTransition()
    }
}

/// What a diary header says on the right: "540 kcal · 07:45" for a meal,
/// "1,6 L · 4 drinks" for drinks; `nil` (shown as "—") only when empty.
enum DiaryHeaderDetail {
    static func meal(_ entries: [FoodLogEntry]) -> String? {
        guard let first = entries.map(\.loggedAt).min() else { return nil }
        return "\(VESSFormat.calories(entries.totalNutrition.calories))\u{00A0}kcal · \(VESSFormat.time(first))"
    }

    static func drinks(_ logs: [HydrationLog]) -> String? {
        guard !logs.isEmpty else { return nil }
        let water = VESSFormat.liters(fromMilliliters: logs.reduce(0) { $0 + $1.hydrationMilliliters })
        let count = String(AttributedString(localized: "^[\(logs.count) drink](inflect: true)").characters)
        return "\(water)\u{00A0}L · \(count)"
    }
}

// MARK: - Day totals

/// The day's total, what's left, and the three macro bars.
struct DiaryTotals: View {
    let summary: DaySummary

    var body: some View {
        #if DEBUG
        let _ = SwipeTrace.event("totals.body")
        #endif
        VStack(alignment: .leading, spacing: VESSSpacing.xl) {
            VStack(alignment: .leading, spacing: VESSSpacing.xs) {
                HStack(alignment: .firstTextBaseline, spacing: VESSSpacing.xs) {
                    Text(VESSFormat.calories(summary.consumed.calories))
                        .vessTextStyle(.displayL)
                        .foregroundStyle(VESSColor.text)
                    Text("kcal")
                        .vessTextStyle(.bodyS)
                        .foregroundStyle(VESSColor.secondaryText)
                }
                Text(balanceText)
                    .vessTextStyle(.bodyM)
                    .foregroundStyle(VESSColor.secondaryText)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Calories")
            .accessibilityValue(Text(accessibilityValue))

            VStack(spacing: VESSSpacing.lg) {
                macro("Protein", consumed: summary.consumed.proteinGrams, target: summary.targets.proteinGrams, metric: .protein)
                macro("Carbs", consumed: summary.consumed.carbohydrateGrams, target: summary.targets.carbohydrateGrams, metric: .carbs)
                macro("Fat", consumed: summary.consumed.fatGrams, target: summary.targets.fatGrams, metric: .fat)
            }

            if let note = unreportedNote {
                Text(note)
                    .vessTextStyle(.caption)
                    .foregroundStyle(VESSColor.tertiaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        // A deleted entry counts the totals down.
        .vessNumericTransition()
    }

    private func macro(_ name: LocalizedStringResource, consumed: Double, target: Double, metric: VESSMetricKind) -> some View {
        VESSMacroBar(
            name: name,
            value: VESSFormat.grams(consumed),
            target: target > 0 ? "/ \(VESSFormat.grams(target))\u{00A0}g" : "g",
            adding: target > 0 ? consumed / target : 0,
            metric: metric
        )
    }

    /// "of 2,400 kcal · 560 left", or "· 25 above" past the target. Never red.
    private var balanceText: String {
        let target = summary.targets.calories
        guard target > 0 else { return String(localized: "No daily target set.") }
        let remaining = summary.caloriesRemaining
        let balance = remaining >= 0
            ? String(localized: "\(VESSFormat.calories(remaining)) left")
            : String(localized: "\(VESSFormat.calories(-remaining)) above")
        return String(localized: "of \(VESSFormat.calories(target))\u{00A0}kcal · \(balance)")
    }

    private var accessibilityValue: String {
        let consumed = VESSFormat.calories(summary.consumed.calories)
        guard summary.targets.calories > 0 else {
            return String(localized: "\(consumed)\u{00A0}kcal. No daily target set.")
        }
        let remaining = summary.caloriesRemaining
        let balance = remaining >= 0
            ? String(localized: "\(VESSFormat.calories(remaining))\u{00A0}kcal left")
            : String(localized: "\(VESSFormat.calories(-remaining))\u{00A0}kcal above your target")
        return String(localized: "\(consumed) of \(VESSFormat.calories(summary.targets.calories))\u{00A0}kcal. \(balance)")
    }

    /// Macro totals only count what was reported; say so rather than imply zero.
    private var unreportedNote: String? {
        guard let unreported = summary.consumed.unreportedCoreNutrients?.subtracting([.calories]),
              !unreported.isEmpty else { return nil }
        let names = CoreNutrient.allCases
            .filter(unreported.contains)
            .map { String(localized: $0.inlineName) }
            .formatted(.list(type: .and))
        return String(localized: "Some foods don't report \(names), so those totals may be low.")
    }
}

// MARK: - Meal

/// One meal: header, its items as card rows, then "Add to …". An
/// empty meal shows its usual time and what's left instead of items.
struct MealDiarySection: View {
    let meal: MealType
    let entries: [FoodLogEntry]
    /// "Usually around 19:30 · 560 kcal left", for an empty meal.
    var emptyNote: Text?
    let onAdd: () -> Void
    let onEdit: (FoodLogEntry) -> Void
    let onDelete: (FoodLogEntry) -> Void

    var body: some View {
        #if DEBUG
        let _ = SwipeTrace.event("meal.body")
        #endif
        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            DiaryHeader(title: meal.title, detail: detail)

            if entries.isEmpty {
                if let emptyNote {
                    emptyNote
                        .vessTextStyle(.bodyS)
                        .foregroundStyle(VESSColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                // Each item its own card (settings-rows.png); a swipe
                // reveals inside the card's shape.
                VESSRowGroup {
                    ForEach(entries) { entry in
                        row(for: entry)
                    }
                }
                .vessRowStyle(.cards)
                .vessListChanges(entries.map(\.id))
                .vessSwipeListTransition()
            }

            Button(action: onAdd) {
                Text(meal.addTitle)
            }
            .buttonStyle(.vessSecondary)
            .padding(.top, VESSSpacing.xs)
            .accessibilityIdentifier("nutrition.add.\(meal.rawValue)")
        }
    }

    /// Tap to edit; swipe left (or the context menu) to delete, with Undo.
    private func row(for entry: FoodLogEntry) -> some View {
        VESSSwipeActions(onTap: { onEdit(entry) }, actions: [.delete { onDelete(entry) }]) {
            VESSRow(title: Text(entry.foodName), subtitle: subtitle(for: entry)) {
                // "72" in the row's value style, "kcal" smaller and secondary;
                // under the name at accessibility sizes (VESSRow stacks it).
                let calories = VESSFormat.calories(entry.nutrition.calories)
                VESSNumberWithUnit(String(localized: "\(calories)\u{00A0}kcal"), numbers: [calories],
                                   style: .rowCardValue, stacksAtAccessibilitySizes: false)
            }
        }
        .accessibilityHint(Text("Edit or delete"))
        .accessibilityIdentifier("entry.\(entry.foodName)")
        .contextMenu {
            Button("Edit", systemImage: "pencil") { onEdit(entry) }
            Button("Delete", systemImage: "trash", role: .destructive) { onDelete(entry) }
        }
    }

    private var detail: Text? {
        DiaryHeaderDetail.meal(entries).map { Text(verbatim: $0) }
    }

    /// "1 tbsp · 21 g", "200 g", "150 g · Estimated" or "Quick add".
    private func subtitle(for entry: FoodLogEntry) -> Text {
        if entry.source == .photoEstimate {
            if let menu = entry.menuName {
                return Text("\(Text(verbatim: entry.servingUnit.amountText(entry.quantity))) · \(menu) · Estimated")
            }
            return Text("\(Text(verbatim: entry.servingUnit.amountText(entry.quantity))) · Estimated")
        }
        if entry.foodID == nil {
            guard entry.nutrition.isReported(.protein) else { return Text("Quick add") }
            return Text("Quick add · \(VESSFormat.grams(entry.nutrition.proteinGrams))\u{00A0}g protein")
        }
        if let label = entry.portionLabel, entry.portionAmount != nil {
            let count = entry.portionCount
            let amount = entry.servingUnit.amountText(entry.quantity)
            let total = Text(verbatim: amount)
            // A portion named by its amount ("180 g") is said once, not "180 g · 180 g".
            if count == 1, Self.sameAmount(label, amount) {
                return total
            }
            return count == 1
                ? Text("\(label) · \(total)")
                : Text("\(VESSFormat.quantity(count)) × \(label) · \(total)")
        }
        return Text(verbatim: entry.servingUnit.amountText(entry.quantity))
    }

    /// "180 g" and "180\u{00A0}G" read the same.
    private static func sameAmount(_ label: String, _ amount: String) -> Bool {
        func normalized(_ text: String) -> String {
            text.replacingOccurrences(of: "\u{00A0}", with: " ")
                .split(whereSeparator: \.isWhitespace)
                .joined(separator: " ")
                .lowercased()
        }
        return normalized(label) == normalized(amount)
    }
}

// MARK: - Drinks

/// Drinks for the day. Repeated water is one row ("3 glasses · last at
/// 17:05"); other drinks show volume, time and how much counts toward
/// hydration, with caffeine as the value when they have any.
struct DrinksDiarySection: View {
    let day: Date
    let logs: [HydrationLog]
    /// `CaffeineModel.dailyLimit(for:)`: 200 mg in pregnancy.
    var caffeineLimit = CaffeineModel.dailyLimitMilligrams
    let onAdd: () -> Void
    let onDelete: (HydrationLog) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        #if DEBUG
        let _ = SwipeTrace.event("drinks.body")
        #endif
        let caffeine = logs.reduce(0) { $0 + $1.caffeineMilligrams }

        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            // To W01 Hydration.
            NavigationLink(value: HydrationRoute.hydration) {
                DiaryHeader(title: "Drinks", detail: DiaryHeaderDetail.drinks(logs).map { Text(verbatim: $0) }, isLink: true)
                    .frame(minHeight: VESSHitTarget.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("nutrition.drinks.open")

            // Each drink and Caffeine on its own card (settings-rows.png).
            VStack(spacing: VESSRowCard.gap) {
                if !logs.isEmpty {
                    VESSRowGroup {
                        ForEach(groups) { group in
                            row(for: group)
                        }
                    }
                    .vessListChanges(groups.map(\.id))
                    .vessSwipeListTransition()
                }

                // To the caffeine screen: the day's total against the limit.
                NavigationLink {
                    CaffeineView(day: day)
                } label: {
                    VESSListRow(
                        // No icon at accessibility sizes: the value needs the width.
                        systemImage: dynamicTypeSize.isAccessibilitySize ? nil : "cup.and.saucer",
                        title: Text("Caffeine"),
                        subtitle: logs.last(where: { $0.caffeineMilligrams > 0 }).map { Text("Last at \(VESSFormat.time($0.loggedAt))") }
                    ) {
                        // No-break spaces: "36 of 400 mg" never splits; on
                        // the narrower card at accessibility sizes it shrinks
                        // to one line instead.
                        Text("\(VESSFormat.grams(caffeine))\u{00A0}of\u{00A0}\(VESSFormat.grams(caffeineLimit))\u{00A0}mg")
                            .vessTextStyle(.rowCardValue)
                            .foregroundStyle(VESSColor.secondaryText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                    }
                }
                .buttonStyle(.plain)
                .vessRowCardBackground()
                .accessibilityIdentifier("nutrition.caffeine")
            }
            .vessRowStyle(.cards)

            Button("Add drink", action: onAdd)
                .buttonStyle(.vessSecondary)
                .padding(.top, VESSSpacing.xs)
                .accessibilityIdentifier("nutrition.addDrink")
        }
    }

    /// Water logs with the same name form one group; every other drink is its own.
    private var groups: [DrinkGroup] {
        var result: [DrinkGroup] = []
        for log in logs {
            if log.drinkType == .water, let index = result.firstIndex(where: { $0.isWater && $0.name == log.drinkName }) {
                result[index].logs.append(log)
            } else {
                result.append(DrinkGroup(logs: [log]))
            }
        }
        return result
    }

    private func row(for group: DrinkGroup) -> some View {
        let deleteTitle: LocalizedStringResource = group.logs.count > 1 ? "Delete last glass" : "Delete"
        // A group keeps its row when its last glass goes, so no full swipe there.
        // "Delete last glass" for VoiceOver; under the button, "Last glass" fits.
        let delete = VESSSwipeAction(title: deleteTitle, caption: group.logs.count > 1 ? "Last glass" : nil,
                                     systemImage: "trash", role: .destructive,
                                     removesRow: group.logs.count == 1) { onDelete(group.latest) }
        return VESSSwipeActions(actions: [delete]) {
            VESSRow(title: Text(group.name), subtitle: subtitle(for: group)) {
                // The volume as the food rows' kcal: number large, unit small.
                let volume = value(for: group)
                VESSNumberWithUnit(volume.text, numbers: [volume.number], style: .rowCardValue,
                                   stacksAtAccessibilitySizes: false)
            }
            // "6 glasses · 2,8 L" counts down when the last glass goes.
            .vessNumericTransition()
        }
        .contextMenu {
            Button(role: .destructive) {
                onDelete(group.latest)
            } label: {
                Label { Text(deleteTitle) } icon: { Image(systemName: "trash") }
            }
        }
    }

    /// The time, then what the drink carries besides its volume (the value
    /// column has that): "18:40 · 36 mg caffeine",
    /// "18:40 · 120 kcal · 13 g alcohol · 1.3 drinks", "18:40 · counts as 300 ml".
    private func subtitle(for group: DrinkGroup) -> Text {
        let latest = group.latest
        let time = Text(VESSFormat.time(latest.loggedAt))
        if group.logs.count > 1 {
            return Text("^[\(group.logs.count) glass](inflect: true) · last at \(time)")
        }
        if latest.isAlcoholic, let grams = latest.alcoholGrams {
            return Text("\(time) · \(VESSFormat.calories(latest.alcoholCalories))\u{00A0}kcal · \(VESSFormat.grams(grams))\u{00A0}g alcohol · \(DrinkFacts.drinksText(StandardDrink.count(alcoholGrams: grams)))")
        }
        if latest.caffeineMilligrams > 0 {
            return Text("\(time) · \(VESSFormat.grams(latest.caffeineMilligrams))\u{00A0}mg caffeine")
        }
        if latest.hydrationContributionPercent < 100 {
            return Text("\(time) · counts as \(VESSFormat.milliliters(latest.hydrationMilliliters))\u{00A0}ml")
        }
        return time
    }

    /// Always the volume: millilitres for one drink, litres for a group;
    /// the phrase and its number.
    private func value(for group: DrinkGroup) -> (text: String, number: String) {
        let volume = group.logs.reduce(0) { $0 + $1.volumeMilliliters }
        if group.logs.count > 1 {
            let number = VESSFormat.liters(fromMilliliters: volume)
            return ("\(number)\u{00A0}L", number)
        }
        let number = VESSFormat.milliliters(volume)
        return ("\(number)\u{00A0}ml", number)
    }
}

private struct DrinkGroup: Identifiable {
    var logs: [HydrationLog]

    var id: UUID { logs[0].id }
    var name: String { logs[0].drinkName }
    var isWater: Bool { logs[0].drinkType == .water }
    var latest: HydrationLog { logs.max { $0.loggedAt < $1.loggedAt } ?? logs[0] }
}

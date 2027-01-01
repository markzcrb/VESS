import SwiftUI

/// A07: one suggestion per open slot (the local plan rule), each
/// deselectable, then "Add N meals to plan". There is no loading or error
/// state: the rule runs on the device and is instant.
struct SuggestionsView: View {
    @Environment(LocalStore.self) private var store
    @Environment(RecipeCatalog.self) private var catalog
    @Environment(\.dismiss) private var dismiss

    let openSlots: [(day: Date, meal: MealType)]
    /// Names already planned this week, so nothing repeats.
    let plannedNames: Set<String>

    @State private var deselected: Set<Int> = []
    @State private var showError = false

    private let calendar = Calendar.current

    var body: some View {
        let now = AppClock.now
        let suggestions = suggestions(now: now)
        let selected = suggestions.indices.filter { !deselected.contains($0) }

        ScrollView {
            VStack(alignment: .leading, spacing: VESSSpacing.xl) {
                VStack(alignment: .leading, spacing: VESSSpacing.md) {
                    Text("^[\(openSlots.count) open slot](inflect: true), considered.")
                        .vessTextStyle(.editorialL)
                        .foregroundStyle(VESSColor.text)
                        .accessibilityAddTraits(.isHeader)
                    Text(suggestions.isEmpty
                         ? "Nothing fits yet. Log a few meals or save some foods, and suggestions will follow."
                         : "These use what's in your pantry first. Check use-by dates before cooking.")
                        .vessTextStyle(.bodyM)
                        .foregroundStyle(VESSColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // The intro sits on the band's strong part.
                .vessOnBand()

                ForEach(Array(suggestions.enumerated()), id: \.offset) { index, suggestion in
                    VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
                        VESSSectionHeader(title: "\(suggestion.day.formatted(.dateTime.weekday(.wide))) · \(String(localized: suggestion.meal.title))")
                        // One card per suggestion.
                        VESSRowGroup {
                        Button { toggle(index) } label: {
                            VESSRow(
                                title: Text(suggestion.candidate.name),
                                subtitle: suggestion.reason.text,
                                subtitleLineLimit: 2
                            ) {
                                // Scales with the text, so at AX5 it keeps its column.
                                VESSRowIcon(systemImage: deselected.contains(index) ? "circle" : "checkmark",
                                            tint: deselected.contains(index) ? VESSColor.tertiaryText : VESSColor.text,
                                            weight: .medium)
                            } trailing: {
                                Text("\(VESSFormat.calories(suggestion.candidate.nutrition.calories))\u{00A0}kcal")
                                    .vessTextStyle(.rowCardValue)
                                    .foregroundStyle(VESSColor.secondaryText)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(deselected.contains(index) ? [] : .isSelected)
                        .accessibilityIdentifier("suggestion.\(index)")
                        }
                    }
                    .vessRowStyle(.cards)
                }

                if !suggestions.isEmpty {
                    VStack(alignment: .leading, spacing: VESSSpacing.xs) {
                        if suggestions.count < openSlots.count {
                            unfilledText(openSlots.count - suggestions.count)
                        }
                        Text("\(selected.count) of \(suggestions.count) selected · You can change these later.")
                    }
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, VESSSpacing.screenInset)
            .padding(.top, VESSSpacing.xs)
            .padding(.bottom, VESSSpacing.huge)
        }
        .vessScreenBackground()
        .vessDetailTitle("Suggestions")
        .vessHidesTabBar()
        .vessBottomAction(background: VESSColor.background) {
            Button {
                add(selected.map { suggestions[$0] })
            } label: {
                Text("Add ^[\(selected.count) meal](inflect: true) to plan")
            }
            .buttonStyle(.vessPrimary)
            .disabled(selected.isEmpty)
            .accessibilityIdentifier("suggestions.add")
        }
        .vessErrorAlert(isPresented: $showError)
    }

    /// "3 slots left open: nothing fits pescatarian and nut-free." The
    /// reason names the profile's diet and what it avoids.
    private func unfilledText(_ count: Int) -> Text {
        let rules = Self.dietRules(store.profile)
        guard !rules.isEmpty else {
            return Text("^[\(count) slot](inflect: true) left open: nothing you've saved fits them yet.")
        }
        return Text("^[\(count) slot](inflect: true) left open: nothing fits \(rules.formatted(.list(type: .and))).")
    }

    /// ["pescatarian", "nut-free"] from the profile.
    static func dietRules(_ profile: UserProfile?) -> [String] {
        guard let profile else { return [] }
        var rules: [String] = []
        if profile.preferences.diet != .noRestrictions {
            rules.append(String(localized: profile.dietTitle).lowercased())
        }
        rules += Allergen.allCases.filter { profile.allergies.contains($0) }.map { String(localized: $0.freeFrom) }
        return rules
    }

    private func suggestions(now: Date) -> [MealSuggestions.Suggestion] {
        guard let profile = store.profile else { return [] }
        return MealSuggestions.suggest(
            openSlots: openSlots,
            candidates: PlanCandidates.all(store: store, catalog: catalog, now: now, calendar: calendar),
            pantry: store.inventory,
            profile: profile,
            excludingNames: plannedNames,
            now: now,
            calendar: calendar
        )
    }

    private func toggle(_ index: Int) {
        if deselected.contains(index) { deselected.remove(index) } else { deselected.insert(index) }
    }

    private func add(_ chosen: [MealSuggestions.Suggestion]) {
        do {
            for suggestion in chosen {
                try store.save(PlannedMeal(candidate: suggestion.candidate, day: suggestion.day, meal: suggestion.meal, now: AppClock.now, calendar: calendar))
            }
            dismiss()
        } catch {
            showError = true
        }
    }
}

private extension Allergen {
    /// "nut-free", for the reason a slot stays open.
    var freeFrom: LocalizedStringResource {
        switch self {
        case .gluten: "gluten-free"
        case .crustaceans: "shellfish-free"
        case .eggs: "egg-free"
        case .fish: "fish-free"
        case .peanuts: "peanut-free"
        case .soy: "soy-free"
        case .milk: "milk-free"
        case .nuts: "nut-free"
        case .celery: "celery-free"
        case .mustard: "mustard-free"
        case .sesame: "sesame-free"
        case .sulphites: "sulphite-free"
        case .lupin: "lupin-free"
        case .molluscs: "mollusc-free"
        }
    }
}

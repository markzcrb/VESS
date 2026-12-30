import SwiftUI

/// Where a "How it's calculated" link lands on Sources and methods.
enum SourcesAnchor: String, CaseIterable, Hashable {
    case energy, food, productCheck, nutrients, hydration, alcohol, prices, ai
}

/// One line on Sources and methods: a published source (opens in Safari) or
/// one of UMEVA's own rules (no link), explained in a sentence.
struct SourceItem: Identifiable {
    let title: LocalizedStringResource
    let detail: LocalizedStringResource
    var url: URL?
    /// Scroll target for a link to a part of a section (Alcohol).
    var anchor: SourcesAnchor?
    var id: String { title.key }
}

struct SourceSection: Identifiable {
    let anchor: SourcesAnchor
    let title: LocalizedStringResource
    let explanation: LocalizedStringResource
    let items: [SourceItem]
    var id: SourcesAnchor { anchor }
}

/// Only what the code uses (Redesign/docs/SOURCES.md lists the same, with
/// where each one is in the code). Keep the two in step.
enum SourcesCatalog {
    /// The one citation for the 50 g sugar reference
    /// (`TodayRingRules.sugarLimitGrams`): Coach's sugar chart and the
    /// product check both use it.
    static let sugarReference: LocalizedStringResource = "WHO, Guideline: sugars intake for adults and children (2015): free sugars under 10 % of energy, about 50 g at 2,000 kcal. Food data reports total sugars, not free sugars, so UMEVA compares total sugars with a free-sugars guideline: an orientation only, never a warning."
    static let sugarReferenceURL = URL(string: "https://www.who.int/publications/i/item/9789241549028")

    static let sections: [SourceSection] = [
        SourceSection(
            anchor: .energy, title: "Energy needs",
            explanation: "Your starting targets come from a published formula; you can change every one.",
            items: [
                SourceItem(
                    title: "Mifflin-St Jeor equation",
                    detail: "Resting energy = 10 × weight (kg) + 6.25 × height (cm) − 5 × age, + 5 for men, − 161 for women, − 78 (the midpoint) when sex isn't given. Mifflin MD, St Jeor ST et al., Am J Clin Nutr 1990;51:241–7.",
                    url: URL(string: "https://doi.org/10.1093/ajcn/51.2.241")
                ),
                SourceItem(
                    title: "Activity factors",
                    detail: "Resting energy × 1.2 (sedentary), 1.375 (light), 1.55 (moderate), 1.725 (active) or 1.9 (very active): the multipliers commonly used with this equation."
                ),
                SourceItem(
                    title: "Goals",
                    detail: "UMEVA's own rule: 15 % less to lose weight, 10 % more to gain weight or build muscle, otherwise unchanged. Rounded to 50 kcal and never below 1,200 kcal."
                ),
                SourceItem(
                    title: "Protein, fat and carbs",
                    detail: "UMEVA's own rule: protein 1.2 g per kg (1.6 to lose or gain weight, 1.8 to build muscle or on a high-protein diet); fat 28 % of energy (35 % on lower carb); carbs the rest. 4 kcal per gram of protein and carbs, 9 of fat."
                ),
                SourceItem(
                    title: "Workouts you enter",
                    detail: "MET × weight (kg) × hours, with MET values from the Compendium of Physical Activities. Recorded workouts use Apple Health's measurement.",
                    url: URL(string: "https://pacompendium.com/")
                ),
                SourceItem(
                    title: "Fuel score",
                    detail: "UMEVA's own summary of today's logging, not a health measurement: 40 % energy, 30 % protein, 20 % water and 10 % eating at your usual times."
                ),
            ]
        ),
        SourceSection(
            anchor: .food, title: "Food data",
            explanation: "Nutrition comes from public databases and is worked out on your iPhone.",
            items: [
                SourceItem(
                    title: "USDA FoodData Central, SR Legacy",
                    detail: "Generic foods, the common foods and recipe ingredients, with their vitamins and minerals. U.S. Department of Agriculture; public domain.",
                    url: URL(string: "https://fdc.nal.usda.gov/")
                ),
                SourceItem(
                    title: "Open Food Facts",
                    detail: "Packaged products, by name or barcode. © Open Food Facts contributors.",
                    url: URL(string: "https://world.openfoodfacts.org/")
                ),
                SourceItem(
                    title: "Open Database License (ODbL)",
                    detail: "The licence Open Food Facts data is shared under.",
                    url: URL(string: "https://opendatacommons.org/licenses/odbl/1-0/")
                ),
                SourceItem(
                    title: "UMEVA's recipe calculations",
                    detail: "A recipe's nutrition is the sum of its ingredients for their weight, divided by its servings. When an ingredient doesn't report a value, the total is marked partial."
                ),
                SourceItem(
                    title: "Drinks",
                    detail: "UMEVA's table of typical values per 100 ml. Milk, juice, smoothies, soft, energy and sports drinks add the nutrients of a matching USDA food."
                ),
            ]
        ),
        SourceSection(
            anchor: .productCheck, title: "Product check",
            explanation: "The barcode check scores a product from published methods. Your allergies and diet are shown separately and never change the score.",
            items: [
                SourceItem(
                    title: "UMEVA's product score",
                    detail: "UMEVA's own formula, 0–100. Nutrition 60 points (Nutri-Score A 60, B 45, C 30, D 15, E 0), processing 20 (NOVA 1: 20, 2: 15, 3: 10, 4: 0), additives 20, less 10 for each with a high and 5 for each with a moderate EFSA overexposure risk, never below 0. 80–100 Good, 50–79 Fair, 25–49 Poor, 0–24 Bad. Without a Nutri-Score there is no score; without a NOVA group the other parts are scaled to 100."
                ),
                SourceItem(
                    title: "Nutri-Score",
                    detail: "Santé publique France, the 2023 algorithm, as computed by Open Food Facts. UMEVA shows its own A–E scale, not the Nutri-Score logo.",
                    url: URL(string: "https://www.santepubliquefrance.fr/en/nutri-score")
                ),
                SourceItem(
                    title: "NOVA classification",
                    detail: "Monteiro CA, Cannon G, Lawrence M, Costa Louzada ML, Pereira Machado P. Ultra-processed foods: what they are and how to identify them. Public Health Nutr 2019;22(5):936–941. The group as Open Food Facts reports it.",
                    url: URL(string: "https://doi.org/10.1017/S1368980018003762")
                ),
                SourceItem(
                    title: "EFSA food additive evaluations",
                    detail: "EFSA's re-evaluations of food additives. The overexposure risk (some people may eat more than the acceptable daily intake) is shown as Open Food Facts' additives list records it; it is not a verdict on the product.",
                    url: URL(string: "https://www.efsa.europa.eu/en/topics/topic/food-additive-re-evaluations")
                ),
                SourceItem(
                    title: "UK front-of-pack levels",
                    detail: "Low, medium and high per 100 g for fat, saturates, sugars and salt, from the UK's front-of-pack guidance (half the amounts for drinks). Department of Health and Social Care, Food Standards Agency, 2016.",
                    url: URL(string: "https://www.gov.uk/government/publications/front-of-pack-nutrition-labelling-guidance")
                ),
                SourceItem(title: "Sugars vs the 50 g reference", detail: sugarReference, url: sugarReferenceURL),
                SourceItem(
                    title: "Better swaps",
                    detail: "UMEVA's own rule: products in the same Open Food Facts category, sold in your country, that score higher and contain none of your allergens (\"may contain\" included) or foods you don't eat, and clearly fit your diet when you have one. The best 3."
                ),
                SourceItem(
                    title: "What the product check sends",
                    detail: "Only the barcode and, for swaps, the product's category go to Open Food Facts. Your country, profile and allergies stay on this iPhone; the country is matched here."
                ),
            ]
        ),
        SourceSection(
            anchor: .nutrients, title: "Vitamins and minerals",
            explanation: "The % of daily value uses the EU's reference values for adults.",
            items: [
                SourceItem(
                    title: "Regulation (EU) No 1169/2011, Annex XIII",
                    detail: "Nutrient Reference Values (NRVs) for adults, Part A.",
                    url: URL(string: "https://eur-lex.europa.eu/eli/reg/2011/1169/oj")
                ),
                SourceItem(
                    title: "Fibre target: 25 g",
                    detail: "EFSA's adequate intake for adults (2010). Your fibre target starts here; the Fibre ring and Coach's fibre chart use it, and you can change it.",
                    url: URL(string: "https://doi.org/10.2903/j.efsa.2010.1462")
                ),
                SourceItem(title: "Coach's sugar chart: sugars vs the 50 g reference", detail: sugarReference, url: sugarReferenceURL),
            ]
        ),
        SourceSection(
            anchor: .hydration, title: "Hydration, alcohol, sleep, heart",
            explanation: "Where a published rule exists it's named; otherwise it's UMEVA's own rule, explained here.",
            items: [
                SourceItem(
                    title: "Water target",
                    detail: "UMEVA's own rule: 33 ml per kg of body weight, rounded to 100 ml, between 1.5 and 4 litres. You can change it."
                ),
                SourceItem(
                    title: "How drinks count toward water",
                    detail: "UMEVA's own estimates: water 100 %, tea and black coffee 90 %, juice 85 %, coffee with milk about 80 %, soft drinks 70 %, energy drinks 60 %, alcohol 0 %. You can change it for each drink."
                ),
                SourceItem(
                    title: "Caffeine: 400 mg a day",
                    detail: "EFSA's amount that raises no safety concerns for healthy adults (2015).",
                    url: URL(string: "https://doi.org/10.2903/j.efsa.2015.4102")
                ),
                SourceItem(
                    title: "Caffeine in pregnancy: 200 mg a day",
                    detail: "EFSA's amount for pregnant and breastfeeding women (2015). UMEVA uses it when Pregnant is on in You › Body.",
                    url: URL(string: "https://doi.org/10.2903/j.efsa.2015.4102")
                ),
                SourceItem(
                    title: "Caffeine in your body",
                    detail: "UMEVA's own estimate: the amount halves every 5 hours. Real half-lives vary from person to person."
                ),
                SourceItem(
                    title: "Standard drink: 10 g of alcohol",
                    detail: "As in WHO's AUDIT guidelines. Grams = ml × % alcohol × 0.789 (the density of ethanol); 7 kcal per gram.",
                    url: URL(string: "https://www.who.int/publications/i/item/WHO-MSD-MSB-01.6a"),
                    anchor: .alcohol
                ),
                SourceItem(
                    title: "Sleep",
                    detail: "UMEVA's own rules: last night is the main sleep ending between 03:00 and 14:00; usual is the median of the 28 nights before. The target starts at 8 hours; you can change it."
                ),
                SourceItem(
                    title: "Resting heart rate",
                    detail: "UMEVA's own rule: your usual range is the middle 80 % of the 30 days before today."
                ),
                SourceItem(
                    title: "Stress estimate",
                    detail: "UMEVA's own rule, from heart rate variability and resting heart rate against your own 28-day baseline. An estimate, not a medical measurement."
                ),
                SourceItem(
                    title: "BMI ranges",
                    detail: "The World Health Organization's ranges for adults.",
                    url: URL(string: "https://www.who.int/data/gho/data/themes/topics/topic-details/GHO/body-mass-index")
                ),
            ]
        ),
        SourceSection(
            anchor: .prices, title: "Prices",
            explanation: "Approximate prices, always estimates, never quotes.",
            items: [
                SourceItem(
                    title: "Open Food Facts Open Prices",
                    detail: "For products: the median price in your country over the last 12 months, from at least 3 reports.",
                    url: URL(string: "https://prices.openfoodfacts.org/")
                ),
                SourceItem(
                    title: "Typical prices",
                    detail: "A table of typical prices per country, kept by UMEVA."
                ),
                SourceItem(
                    title: "Estimates by AI when there's no data",
                    detail: "Anthropic's Claude estimates a typical supermarket price in your country. Shown as \"Estimate\"."
                ),
            ]
        ),
        SourceSection(
            anchor: .ai, title: "AI",
            explanation: "Coach, photo and menu estimates and AI Chef use Anthropic's Claude. Estimates can be wrong; you can edit everything before it's saved.",
            items: [
                SourceItem(
                    title: "Anthropic Claude",
                    detail: "Answers Coach questions, estimates food in photos and menus, and writes AI Chef recipes. AI Chef's nutrition is worked out from USDA, not taken from the AI.",
                    url: URL(string: "https://www.anthropic.com/claude")
                ),
                SourceItem(
                    title: "Anthropic's privacy policy",
                    detail: "How Anthropic handles the requests UMEVA sends with your consent.",
                    url: URL(string: "https://www.anthropic.com/legal/privacy")
                ),
            ]
        ),
    ]

    static var allItems: [SourceItem] { sections.flatMap(\.items) }
}

/// You › About › Sources and methods. Opened from the "How it's
/// calculated" links at the matching section.
struct SourcesView: View {
    var focus: SourcesAnchor?
    @Environment(\.openURL) private var openURL

    var body: some View {
        ScrollViewReader { proxy in
            ProfilePage(title: "Sources and methods", rowStyle: .cards) {
                ProfileIntro(title: "Where the numbers come from.",
                             text: "Only what UMEVA uses. Rows with a source open its official page.")
                ForEach(SourcesCatalog.sections) { section in
                    VStack(alignment: .leading, spacing: VESSSpacing.xs) {
                        VESSSectionHeader(title: section.title)
                            .id(section.anchor)
                            .accessibilityIdentifier("sources.\(section.anchor.rawValue)")
                        Text(section.explanation)
                            .vessTextStyle(.bodyS)
                            .foregroundStyle(VESSColor.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                        VESSRowGroup {
                            ForEach(section.items) { item in
                                if let anchor = item.anchor {
                                    row(item)
                                        .id(anchor)
                                        .accessibilityIdentifier("sources.\(anchor.rawValue)")
                                } else {
                                    row(item)
                                }
                            }
                        }
                        .vessHairlineBottom()
                    }
                }
                licences
                Text("UMEVA is not a medical device and doesn't diagnose or treat. Talk to a doctor.")
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("sources.footer")
            }
            .onAppear {
                if let focus { proxy.scrollTo(focus, anchor: .top) }
            }
        }
    }

    /// Artwork by others and its licence, in full where the licence asks
    /// for it (`Redesign/docs/THIRD-PARTY.md`). Not a source of numbers, so
    /// outside `SourcesCatalog`.
    private var licences: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xs) {
            VESSSectionHeader(title: "Licences")
                .accessibilityIdentifier("sources.licences")
            Text("Artwork by others that UMEVA uses, with its licence.")
                .vessTextStyle(.bodyS)
                .foregroundStyle(VESSColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            VESSRowGroup {
                row(SourceItem(title: "Country flags",
                               detail: "flag-icons by Panayiotis Lipiridis, under the MIT License. The full licence is below.",
                               url: ThirdPartyLicence.flagIconsURL))
            }
            .vessHairlineBottom()
            // The licence's own words, untranslated.
            Text(verbatim: ThirdPartyLicence.flagIcons)
                .vessTextStyle(.bodyS)
                .foregroundStyle(VESSColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
                .accessibilityIdentifier("sources.licence.flagIcons")
        }
    }

    @ViewBuilder
    private func row(_ item: SourceItem) -> some View {
        if let url = item.url {
            Button { openURL(url) } label: {
                VESSListRow(title: Text(item.title), subtitle: Text(item.detail), subtitleLineLimit: 12)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(.isLink)
        } else {
            VESSListRow(title: Text(item.title), subtitle: Text(item.detail), showsChevron: false, subtitleLineLimit: 12)
                .accessibilityElement(children: .combine)
        }
    }
}

/// Licences that must ship with the app (MIT: the copyright and permission
/// notice). Verbatim from the source; `Redesign/docs/THIRD-PARTY.md` has the
/// version.
enum ThirdPartyLicence {
    static let flagIconsURL = URL(string: "https://github.com/lipis/flag-icons/blob/v7.10.0/LICENSE")

    static let flagIcons = """
The MIT License (MIT)

Copyright (c) 2013 Panayiotis Lipiridis

Permission is hereby granted, free of charge, to any person obtaining a copy of
this software and associated documentation files (the "Software"), to deal in
the Software without restriction, including without limitation the rights to
use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies
of the Software, and to permit persons to whom the Software is furnished to do
so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
"""
}

/// "How it's calculated": opens Sources and methods at `anchor`.
struct HowItsCalculatedLink: View {
    let anchor: SourcesAnchor
    /// Set when the link is in a screen pushed inside a sheet.
    @Environment(\.vessSheetPushContext) private var sheetPush

    var body: some View {
        NavigationLink {
            SourcesView(focus: anchor)
                .vessSheetPush("Sources and methods", in: sheetPush)
        } label: {
            VESSCapsuleLabel(title: "How it's calculated")
        }
        .buttonStyle(.plain)
        .accessibilityShowsLargeContentViewer { Text("How it's calculated") }
        .accessibilityIdentifier("howCalculated.\(anchor.rawValue)")
    }
}

#if DEBUG
#Preview("Sources and methods") {
    NavigationStack { SourcesView() }
}
#endif

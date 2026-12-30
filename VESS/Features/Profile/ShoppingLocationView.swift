import SwiftUI

/// You › Where you shop: the country (suggested from the iPhone's region).
/// Saved as soon as it changes.
struct ShoppingLocationView: View {
    @Environment(PriceStore.self) private var prices
    @State private var countryCode = ShoppingLocation.current()?.countryCode

    var body: some View {
        ProfilePage(title: "Where you shop", rowStyle: .cards) {
            ProfileIntro(title: "Where you buy your food.",
                         text: "Food search shows products sold there first, and prices use its currency.")
            ShoppingLocationFields(countryCode: $countryCode)
            VESSRowGroup {
                ProfileToggleRow(
                    title: Text("Show prices"),
                    subtitle: Text("Approximate prices on foods, recipes and the grocery list, with an account. Always estimates."),
                    isOn: Binding { !prices.isHidden } set: { prices.isHidden = !$0 }
                )
                .accessibilityIdentifier("shop.showPrices")
            }
            .vessHairlineBottom()
        }
        .vessHidesTabBar()
        .onChange(of: countryCode) {
            guard let countryCode else { return }
            ShoppingLocation(countryCode: countryCode).save()
        }
    }
}

/// The country row (opens the list), shared by You and onboarding.
struct ShoppingLocationFields: View {
    @Binding var countryCode: String?
    @State private var showsCountries = false

    var body: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.lg) {
            VESSRowGroup {
                Button { showsCountries = true } label: {
                    VESSListRow(systemImage: "mappin.circle", flagCode: countryCode, title: Text("Country"),
                                value: countryCode.map { Text(verbatim: ShoppingLocation(countryCode: $0).countryName()) } ?? Text("Choose"))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("shop.country")
            }
            .vessHairlineBottom()

            ActivityFootnote(text: Text("Kept on this iPhone. Only the country goes to our server, to look up typical prices."))
        }
        .sheet(isPresented: $showsCountries) {
            CountryPickerSheet(selection: $countryCode)
                // Its own headers (onboarding's sentence-case headers stay on the page).
                .vessSentenceCaseHeaders(false)
        }
    }
}

/// Every country by name, searchable.
struct CountryPickerSheet: View {
    @Binding var selection: String?
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    private let countries = ShoppingLocation.countries()

    var body: some View {
        let shown = query.isEmpty ? countries : countries.filter { $0.name.localizedStandardContains(query) }
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: VESSSpacing.md) {
                    VESSSearchField(prompt: "Search countries", text: $query)
                    // One card per country; lazy, as the list is long, so
                    // each row is its own card row instead of a VESSRowGroup.
                    LazyVStack(spacing: VESSRowCard.gap) {
                        ForEach(shown, id: \.code) { country in
                            ProfileCheckRow(title: Text(verbatim: country.name), flagCode: country.code, isSelected: selection == country.code) {
                                selection = country.code
                                dismiss()
                            }
                            .vessCardRow()
                            .accessibilityIdentifier("shop.country.\(country.code)")
                        }
                    }
                    // On the sheet's card surface, as the other sheets.
                    .vessRowStyle(.cards, onCardSurface: true)
                }
                .padding(.horizontal, VESSSpacing.screenInset)
                .vessContentTop(VESSSpacing.md)
            }
            .scrollDismissesKeyboard(.interactively)
            .vessSheetHeader("Country", leading: .close { dismiss() })
        }
    }
}

#if DEBUG
#Preview("Where you shop") {
    NavigationStack { ShoppingLocationView() }
}
#endif

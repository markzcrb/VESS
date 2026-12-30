import SwiftUI

extension InventoryItem {
    /// "150 g", "1 kg", a plain count for pieces ("2"), or "some" when
    /// the amount isn't known.
    var quantityText: String {
        guard let quantity else { return String(localized: "some") }
        switch unit {
        case .piece: return VESSFormat.quantity(quantity)
        default: return unit.amountText(quantity)
        }
    }

    /// "Fridge · 150 g".
    var placeAndQuantity: Text {
        Text("\(Text(location.title)) · \(quantityText)")
    }
}

extension ExpirationStatus {
    /// Calm, relative wording for Use soon: "Today", "Tomorrow", "In 2 days",
    /// "Expired yesterday". Never red.
    var relativeText: Text? {
        switch self {
        case .noDate: nil
        case .expired(let days): days == 1 ? Text("Expired yesterday") : Text("Expired \(days) days ago")
        case .today: Text("Today")
        case .tomorrow: Text("Tomorrow")
        case .soon(let days), .later(let days): Text("In \(days) days")
        }
    }
}

/// The trailing expiry on a pantry row: relative when soon, a date when
/// later ("10 Oct"), "No date" without one.
func pantryExpiryText(for item: InventoryItem, now: Date, calendar: Calendar) -> Text {
    let status = item.expirationStatus(now: now, calendar: calendar)
    if status.needsAttention, let relative = status.relativeText { return relative }
    guard let date = item.expirationDate else { return Text("No date") }
    if calendar.component(.year, from: date) != calendar.component(.year, from: now) {
        return Text(date, format: .dateTime.day().month(.abbreviated).year())
    }
    return Text(date, format: .dateTime.day().month(.abbreviated))
}

extension ExpiryPreset {
    var title: LocalizedStringResource {
        switch self {
        case .today: "Today"
        case .tomorrow: "Tomorrow"
        case .inThreeDays: "In 3 days"
        case .inAWeek: "In a week"
        case .inAMonth: "In a month"
        case .noDate: "No date"
        }
    }
}

/// The unit beside a pantry quantity: a menu in a field-height capsule
/// (Add to pantry, Scan receipt's review).
struct PantryUnitMenu: View {
    @Binding var unit: QuantityUnit
    var units: [QuantityUnit] = PantryUnitMenu.units
    /// `VESSInput.compactHeight` beside a compact field (Scan receipt).
    var height: CGFloat = VESSHitTarget.control
    /// Full width with the title leading (Scan receipt at accessibility sizes).
    var fillsWidth = false
    /// As wide as the widest unit, whichever is picked, so the fields
    /// before menus in a list line up (Scan receipt's review).
    var equalWidth = false

    static let units: [QuantityUnit] = [.piece, .gram, .kilogram, .milliliter, .liter, .pack]

    var body: some View {
        Menu {
            Picker("Unit", selection: $unit) {
                ForEach(units, id: \.self) { unit in
                    Text(unit.abbreviation).tag(unit)
                }
            }
        } label: {
            PantryMenuLabel(height: height, fillsWidth: fillsWidth) { title }
        }
        .accessibilityLabel(Text("Unit: \(Text(unit.abbreviation))"))
    }

    /// With `equalWidth`, every unit is laid out hidden underneath, so the
    /// label takes the widest one's width at any text size and language.
    @ViewBuilder
    private var title: some View {
        if equalWidth {
            ZStack(alignment: .leading) {
                ForEach(units, id: \.self) { Text($0.abbreviation).hidden() }
                Text(unit.abbreviation)
            }
        } else {
            Text(unit.abbreviation)
        }
    }
}

/// Where a pantry item is stored, as a menu in the unit menu's capsule
/// (Scan receipt's review, where the chips took a line or two per item).
struct StorageLocationMenu: View {
    @Binding var location: StorageLocation
    var height: CGFloat = VESSHitTarget.control
    var fillsWidth = false

    var body: some View {
        Menu {
            Picker("Stored in", selection: $location) {
                ForEach(StorageLocation.allCases, id: \.self) { option in
                    Text(option.title).tag(option)
                }
            }
        } label: {
            PantryMenuLabel(height: height, fillsWidth: fillsWidth) { Text(location.title) }
        }
        .accessibilityLabel(Text("Stored in: \(Text(location.title))"))
    }
}

/// The pantry menus' label: the value and an up-down chevron in a
/// field-height rounded rectangle.
private struct PantryMenuLabel<Title: View>: View {
    let height: CGFloat
    /// Full width, the title leading and wrapping to two lines.
    var fillsWidth = false
    @ViewBuilder let title: Title

    var body: some View {
        HStack(spacing: VESSSpacing.xxs) {
            title
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            Image(systemName: "chevron.up.chevron.down")
                .font(.caption.weight(.semibold))
        }
        .vessTextStyle(.bodyM)
        .foregroundStyle(VESSColor.text)
        .padding(.horizontal, VESSSpacing.md)
        .padding(.vertical, fillsWidth ? VESSSpacing.xxs : 0)
        .frame(maxWidth: fillsWidth ? .infinity : nil, minHeight: height, alignment: .leading)
        .background(VESSColor.fill, in: RoundedRectangle(cornerRadius: VESSRadius.control, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: VESSRadius.control, style: .continuous).strokeBorder(VESSColor.divider))
    }
}

/// STORED IN: one chip per location.
struct StorageLocationChips: View {
    @Binding var location: StorageLocation

    var body: some View {
        VESSChipFlow {
            ForEach(StorageLocation.allCases, id: \.self) { option in
                VESSChip(title: option.title, isSelected: location == option) {
                    location = option
                }
            }
        }
    }
}

/// EXPIRES / USE BY: preset chips. A date that matches no preset leaves
/// every chip unselected.
struct ExpiryChips: View {
    @Binding var date: Date?
    var presets: [ExpiryPreset] = ExpiryPreset.allCases
    let now: Date
    let calendar: Calendar

    @State private var picksDate = false

    var body: some View {
        let selected = ExpiryPreset.matching(date, now: now, calendar: calendar)
        let today = calendar.startOfDay(for: now)
        VESSChipFlow {
            ForEach(presets) { preset in
                VESSChip(title: preset.title, isSelected: selected == preset) {
                    date = preset.date(from: now, calendar: calendar)
                }
            }
            // Any other day: "Pick a date…", then that day ("12 Nov"), selected.
            let custom = selected == nil ? date : nil
            VESSChip(title: custom.map { "\($0.formatted(.dateTime.day().month(.abbreviated)))" } ?? "Pick a date…",
                     isSelected: custom != nil) {
                picksDate = true
            }
            .accessibilityIdentifier("pantry.pickDate")
        }
        .sheet(isPresented: $picksDate) {
            // Today or later; the start of the chosen day, like the presets.
            VESSDateSheet(title: "Use by", value: date.map { max($0, today) } ?? today, components: .date,
                          range: today ... .distantFuture) { date = calendar.startOfDay(for: $0) }
        }
    }
}

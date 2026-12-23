import SwiftUI

/// A list row for a date or time: title, optional subtitle, the value in
/// secondary text and a chevron. Tapping it opens `VESSDateSheet`; the
/// value changes only on Save. Never a compact date pill in a list.
struct VESSDateRow: View {
    var systemImage: String? = nil
    let title: Text
    var subtitle: Text?
    @Binding var date: Date
    let components: DatePickerComponents
    /// The dates the sheet allows (`...now` for "since" dates).
    var range: ClosedRange<Date> = .distantPast ... .distantFuture
    /// The sheet's title.
    let sheetTitle: LocalizedStringResource
    /// The value shown; by default "Today" / "12 Oct 2026", or the time.
    var value: Text?
    var minHeight: CGFloat = VESSSize.rowHeight

    @State private var showsSheet = false

    var body: some View {
        Button { showsSheet = true } label: {
            VESSListRow(systemImage: systemImage, title: title, subtitle: subtitle, value: value ?? Text(verbatim: VESSDateSheet.text(date, components: components)))
                .frame(minHeight: minHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $showsSheet) {
            VESSDateSheet(title: sheetTitle, value: date, components: components, range: range) { date = $0 }
        }
    }
}

/// A small sheet with one date (calendar) or time (wheel) and Save.
struct VESSDateSheet: View {
    let title: LocalizedStringResource
    let components: DatePickerComponents
    let range: ClosedRange<Date>
    let onSave: (Date) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var value: Date

    init(title: LocalizedStringResource, value: Date, components: DatePickerComponents,
         range: ClosedRange<Date> = .distantPast ... .distantFuture, onSave: @escaping (Date) -> Void) {
        self.title = title
        self.components = components
        self.range = range
        self.onSave = onSave
        _value = State(initialValue: min(max(value, range.lowerBound), range.upperBound))
    }

    /// "Today", "12 Oct 2026", or the time in the device's hour cycle.
    static func text(_ date: Date, components: DatePickerComponents, now: Date = AppClock.now, calendar: Calendar = .current) -> String {
        if components == .hourAndMinute { return VESSFormat.time(date) }
        if calendar.isDate(date, inSameDayAs: now) { return String(localized: "Today") }
        return date.formatted(.dateTime.day().month(.abbreviated).year())
    }

    var body: some View {
        // The header directly above the content (no navigation stack): at
        // a small detent it sits under the grabber like the Add sheet's.
        VStack(spacing: 0) {
            VESSSheetHeader(title: title, leading: .close { dismiss() })
            VStack(spacing: VESSSpacing.xl) {
                if components == .date {
                    DatePicker(String(localized: title), selection: $value, in: range, displayedComponents: .date)
                        .datePickerStyle(.graphical)
                        .labelsHidden()
                } else {
                    DatePicker(String(localized: title), selection: $value, in: range, displayedComponents: components)
                        .datePickerStyle(.wheel)
                        .labelsHidden()
                }
                Button("Save") {
                    onSave(value)
                    dismiss()
                }
                .buttonStyle(.vessPrimary)
                .accessibilityIdentifier("dateSheet.save")
            }
            .tint(VESSColor.text)
            .padding(VESSSpacing.screenInset)
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .padding(.top, VESSSpacing.sm)
        .background(VESSColor.card)
        .presentationDetents(components == .date ? [.height(560)] : [.height(380)])
        .presentationDragIndicator(.visible)
        // A sheet's rows never inherit the card style of the page that opens it.
        .vessRowStyle(.hairline)
        .presentationCornerRadius(VESSRadius.sheet)
    }
}

import SwiftUI

/// Edits a finished workout's start or duration from its summary: the
/// picker sheet of `VESSDateSheet` (title, ✕, the native wheel, Save),
/// with a calm line under the wheel while the times can't be saved
/// (`StrengthRules.timeEditError`) and Save off until they can.
struct StrengthTimeSheet: View {
    enum Field: Identifiable {
        case start, duration
        var id: Self { self }
    }

    let field: Field
    let onSave: (_ start: Date, _ duration: TimeInterval) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var start: Date
    @State private var hours: Int
    @State private var minutes: Int
    @State private var contentHeight: CGFloat = 0

    init(field: Field, start: Date, duration: TimeInterval, onSave: @escaping (Date, TimeInterval) -> Void) {
        self.field = field
        self.onSave = onSave
        let total = min(max(Int((duration / 60).rounded()), 0), Int(StrengthRules.maxEditedDuration / 60))
        _start = State(initialValue: start)
        _hours = State(initialValue: total / 60)
        _minutes = State(initialValue: total % 60)
    }

    private var duration: TimeInterval { TimeInterval(hours * 3_600 + minutes * 60) }
    private var error: WorkoutTimeError? { StrengthRules.timeEditError(start: start, duration: duration, now: AppClock.now) }

    var body: some View {
        ScrollView {
            content
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(VESSColor.card)
        .presentationDetents(contentHeight > 0 ? [.height(contentHeight)] : [.medium])
        .presentationDragIndicator(.visible)
        .vessRowStyle(.hairline)
        .presentationCornerRadius(VESSRadius.sheet)
    }

    private var content: some View {
        VStack(spacing: 0) {
            VESSSheetHeader.picker(field == .start ? "Start" : "Duration") { dismiss() }
            switch field {
            case .start:
                DatePicker(String(localized: "Start"), selection: $start, in: ...AppClock.now,
                           displayedComponents: [.date, .hourAndMinute])
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                    .tint(VESSColor.text)
                    .padding(.horizontal, VESSSpacing.screenInset)
            case .duration:
                durationWheels
            }
            message
                .padding(.horizontal, VESSSpacing.screenInset)
                .padding(.top, VESSSpacing.xs)
            Button("Save") {
                onSave(start, duration)
                dismiss()
            }
            .buttonStyle(.vessPrimary)
            .disabled(error != nil)
            .accessibilityIdentifier("strength.time.save")
            .padding(.horizontal, VESSSpacing.screenInset)
            .padding(.top, VESSSpacing.lg)
            .padding(.bottom, VESSSpacing.md)
        }
        .padding(.top, VESSSpacing.sm)
    }

    /// Hours (0–12) and minutes side by side, as the system timer's wheel.
    private var durationWheels: some View {
        HStack(spacing: 0) {
            Picker(String(localized: "Hours"), selection: $hours) {
                ForEach(0...Int(StrengthRules.maxEditedDuration / 3_600), id: \.self) { value in
                    Text(verbatim: Duration.seconds(value * 3_600).formatted(.units(allowed: [.hours], width: .abbreviated)))
                }
            }
            Picker(String(localized: "Minutes"), selection: $minutes) {
                ForEach(0..<60, id: \.self) { value in
                    Text(verbatim: Duration.seconds(value * 60).formatted(.units(allowed: [.minutes], width: .abbreviated)))
                }
            }
        }
        .pickerStyle(.wheel)
        .padding(.horizontal, VESSSpacing.screenInset)
    }

    /// What to change, in a calm tone; an empty line keeps the sheet's
    /// height from jumping while the times are fine.
    private var message: some View {
        Group {
            if let error {
                Text(Self.text(for: error))
                    .foregroundStyle(VESSColor.warningText)
            } else {
                Text(verbatim: " ")
                    .accessibilityHidden(true)
            }
        }
        .vessTextStyle(.bodyS)
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier("strength.time.error")
    }

    static func text(for error: WorkoutTimeError) -> Text {
        switch error {
        case .startInFuture:
            Text("The start can't be later than now.")
        case .tooShort:
            Text("A workout lasts at least a minute.")
        case .tooLong:
            Text("A workout can last up to \(Int(StrengthRules.maxEditedDuration / 3_600)) hours.",
                 comment: "Editing a workout's duration: the longest it may be, such as 12 hours.")
        case .endsInFuture:
            Text("With this start and duration the workout would end after now. Choose an earlier start or a shorter duration.")
        }
    }
}

#if DEBUG
#Preview("Start, ends after now") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            StrengthTimeSheet(field: .start, start: .now.addingTimeInterval(-600), duration: 52 * 60) { _, _ in }
        }
        .preferredColorScheme(.dark)
}

#Preview("Duration") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            StrengthTimeSheet(field: .duration, start: .now.addingTimeInterval(-3 * 3_600), duration: 52 * 60) { _, _ in }
        }
}
#endif

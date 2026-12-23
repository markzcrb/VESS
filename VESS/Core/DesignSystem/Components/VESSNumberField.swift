import SwiftUI

/// A big editable number with its unit after it, such as onboarding's
/// "29 years": the number in a display style with monospaced digits, the
/// unit styled exactly as `VESSNumberWithUnit`'s (60 % of the number's
/// size, never under the caption size, medium, secondary text), on a shared
/// baseline over a hairline, on one line at every size (onboarding's
/// values are 3 to 5 characters and fit at AX5). Empty, the unit stands in
/// the number's place as a quiet placeholder.
///
/// Set the keyboard at the call site. VoiceOver reads the label, then
/// `spokenValue`, the whole localised phrase ("Age, 29 years").
///
///     VESSNumberField("Age", text: $ageText, unit: "years",
///                     spokenValue: String(localized: "\(age) years"))
///         .keyboardType(.numberPad)
struct VESSNumberField: View {
    let label: LocalizedStringResource
    @Binding var text: String
    let unit: LocalizedStringResource
    /// The value as one localised phrase with its unit, such as "29 years";
    /// `nil` while the field is empty.
    var spokenValue: String?
    var style: VESSTextStyle = .display
    /// Takes focus when it appears, so the keyboard comes up with the screen.
    var focusesOnAppear = false
    /// Called when the field gains focus.
    var onFocus: (() -> Void)?

    @ScaledMetric private var numberSize: CGFloat
    @FocusState private var isFocused: Bool

    init(
        _ label: LocalizedStringResource,
        text: Binding<String>,
        unit: LocalizedStringResource,
        spokenValue: String? = nil,
        style: VESSTextStyle = .display,
        focusesOnAppear: Bool = false,
        onFocus: (() -> Void)? = nil
    ) {
        self.label = label
        self._text = text
        self.unit = unit
        self.spokenValue = spokenValue
        self.style = style
        self.focusesOnAppear = focusesOnAppear
        self.onFocus = onFocus
        _numberSize = ScaledMetric(wrappedValue: style.spec.size, relativeTo: style.spec.relativeTo)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xs) {
            // Always one line, even at accessibility sizes: stacked, the unit
            // fell below the fold above the keyboard, and switching layouts
            // while typing would replace the focused field. Onboarding's
            // values (3 to 5 characters) fit at AX5.
            fieldAndUnit
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture { isFocused = true }

            Rectangle()
                .fill(isFocused ? VESSColor.borderStrong : VESSColor.divider)
                .frame(height: 1)
                .accessibilityHidden(true)
        }
        .onChange(of: isFocused) { _, focused in
            if focused { onFocus?() }
        }
        .onAppear {
            if focusesOnAppear { isFocused = true }
        }
    }

    private var fieldAndUnit: some View {
        let spec = style.spec
        return HStack(alignment: .firstTextBaseline, spacing: VESSSpacing.xs) {
            // Empty: the unit itself, quiet, at the number's size ("cm"), as
            // the placeholder; no sample value that could read as data. Drawn,
            // not a system placeholder (that one is under 4.5:1). In the
            // ZStack it takes part in layout, so it's never clipped and the
            // whole word is in the tap area.
            ZStack(alignment: .leading) {
                if text.isEmpty {
                    // The unit's own weight, so it reads as a hint, not a value.
                    Text(unit)
                        .font(.system(size: numberSize, weight: .medium, design: design))
                        .foregroundStyle(VESSColor.tertiaryText)
                        .fixedSize()
                        .accessibilityHidden(true)
                }
                TextField(text: $text, prompt: Text(verbatim: "")) { Text(label) }
                    .focused($isFocused)
                    .font(spec.font(size: numberSize))
                    .tracking(numberSize * spec.trackingPercent / 100)
                    .foregroundStyle(VESSColor.text)
                    // Hugs the digits so the unit follows them; never narrower
                    // than about one digit, so the empty field stays tappable.
                    .fixedSize()
                    .frame(minWidth: numberSize, alignment: .leading)
                    .accessibilityLabel(Text(label))
                    .accessibilityValue(Text(verbatim: spokenValue ?? text))
                    // The unit is hidden below; say it even while the field is empty.
                    .accessibilityHint(Text(unit))
            }
            .contentShape(Rectangle())
            .onTapGesture { isFocused = true }

            // After the digits once there are any; the placeholder says it
            // while the field is empty.
            if !text.isEmpty {
                Text(unit)
                    .font(.system(size: unitSize, weight: .medium, design: design))
                    .foregroundStyle(VESSColor.secondaryText)
                    .accessibilityHidden(true)
            }
        }
    }

    private var unitSize: CGFloat {
        max(numberSize * VESSNumberWithUnit.unitRatio, VESSNumberWithUnit.unitMinimumSize)
    }

    private var design: Font.Design {
        let spec = style.spec
        return spec.serif ? .serif : (spec.rounded ? .rounded : .default)
    }
}

#if DEBUG
private struct VESSNumberFieldSamples: View {
    @State private var age = "29"
    @State private var height = "178"
    @State private var weight = ""

    var body: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xl) {
            VESSNumberField("Age", text: $age, unit: "years", spokenValue: "29 years")
                .keyboardType(.numberPad)
            VESSNumberField("Height", text: $height, unit: "cm", spokenValue: "178 cm")
                .keyboardType(.decimalPad)
            VESSNumberField("Weight", text: $weight, unit: "kg")
                .keyboardType(.decimalPad)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(VESSSpacing.screenInset)
        .background(VESSColor.background)
    }
}

#Preview("Number field · Dark") {
    VESSNumberFieldSamples().preferredColorScheme(.dark)
}

#Preview("Number field · Light") {
    VESSNumberFieldSamples().preferredColorScheme(.light)
}

#Preview("Number field · AX5") {
    ScrollView { VESSNumberFieldSamples() }
        .background(VESSColor.background)
        .dynamicTypeSize(.accessibility5)
        .preferredColorScheme(.dark)
}
#endif

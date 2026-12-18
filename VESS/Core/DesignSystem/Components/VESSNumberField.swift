import SwiftUI

/// A big editable number with its unit after it, such as onboarding's
/// "29 years": the number in a display style with monospaced digits, the
/// unit styled exactly as `VESSNumberWithUnit`'s (60 % of the number's
/// size, never under the caption size, medium, secondary text), on a shared
/// baseline over a hairline. At accessibility sizes the unit stacks under
/// the number instead of shrinking it.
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
            // One line while number and unit fit, even at accessibility
            // sizes: stacked, the unit fell below the fold above the
            // keyboard. Stacks only when one line would not fit.
            ViewThatFits(in: .horizontal) {
                fieldAndUnit(HStackLayout(alignment: .firstTextBaseline, spacing: VESSSpacing.xs))
                fieldAndUnit(VStackLayout(alignment: .leading, spacing: 0))
            }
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

    private func fieldAndUnit<L: Layout>(_ layout: L) -> some View {
        let spec = style.spec
        return layout {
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

            Text(unit)
                .font(.system(size: unitSize, weight: .medium, design: design))
                .foregroundStyle(VESSColor.secondaryText)
                .accessibilityHidden(true)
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

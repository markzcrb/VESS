import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// A labeled text field with an optional trailing unit, such as "kg" or "cm".
///
/// Configure keyboard and content type at the call site:
///
///     VESSTextField("Weight", text: $weight, unit: "kg")
///         .keyboardType(.decimalPad)
struct VESSTextField: View {
    let title: LocalizedStringKey
    @Binding var text: String
    var prompt: Text?
    var unit: LocalizedStringKey?
    /// A calm, amber message below the field, such as "Add calories to save."
    var error: Text?
    /// Called when the field gains focus, so a form can scroll it into view.
    var onFocus: (() -> Void)?
    /// The title inside the empty field instead of above it ("Protein  g"),
    /// for a row of fields under one section label.
    var titleInside = false
    /// The Return key's label; it ends editing (`.send` where Return
    /// submits, as the email field). Number pads have none: they get Done.
    var submitLabel: SubmitLabel = .done

    @FocusState private var isFocused: Bool

    init(
        _ title: LocalizedStringKey,
        text: Binding<String>,
        prompt: Text? = nil,
        unit: LocalizedStringKey? = nil,
        error: Text? = nil,
        titleInside: Bool = false,
        submitLabel: SubmitLabel = .done,
        onFocus: (() -> Void)? = nil
    ) {
        self.title = title
        self._text = text
        self.prompt = prompt
        self.unit = unit
        self.error = error
        self.titleInside = titleInside
        self.submitLabel = submitLabel
        self.onFocus = onFocus
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: VESSRadius.control, style: .continuous)

        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            // The field itself carries the label for VoiceOver.
            if !titleInside {
                Text(title)
                    .vessTextStyle(.labelCaps)
                    .foregroundStyle(VESSColor.secondaryText)
                    .accessibilityHidden(true)
            }

            HStack(spacing: VESSSpacing.xs) {
                // No placeholder unless given: the label above already names the field.
                TextField(title, text: $text, prompt: prompt ?? Text(verbatim: ""))
                    .focused($isFocused)
                    // Return ends editing (number pads get "Done" instead).
                    .submitLabel(submitLabel)
                    .font(.body)
                    .foregroundStyle(VESSColor.text)
                    // With a prompt, SwiftUI would otherwise use the prompt as the label.
                    .accessibilityLabel(Text(title))
                    // Drawn, not a system placeholder: that one is under 4.5:1.
                    .background(alignment: .leading) {
                        if titleInside && text.isEmpty {
                            Text(title)
                                .vessTextStyle(.bodyM)
                                .foregroundStyle(VESSColor.tertiaryText)
                                .lineLimit(1)
                                .accessibilityHidden(true)
                        }
                    }

                if let unit {
                    Text(unit)
                        .vessTextStyle(.secondary)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, VESSSpacing.md)
            .frame(minHeight: VESSHitTarget.control)
            .background(VESSColor.fill, in: shape)
            .overlay(shape.strokeBorder(borderColor, lineWidth: error != nil || isFocused ? 1.5 : 1))
            .contentShape(shape)
            .onTapGesture { isFocused = true }
            .onChange(of: isFocused) { _, focused in
                if focused { onFocus?() }
            }
            .accessibilityHint(error ?? Text(verbatim: ""))

            if let error {
                error
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.warningText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(true)
            }
        }
    }

    private var borderColor: Color {
        if error != nil { return VESSColor.warning }
        return isFocused ? VESSColor.borderStrong : VESSColor.divider
    }
}

extension View {
    /// "Done" above the keyboard, only while a number or decimal pad is
    /// focused: those have no Return key. Text fields end with Return
    /// (`.submitLabel`), and the floating toolbar would otherwise sit over
    /// a field's own trailing button (Coach's send). Apply once per screen
    /// or sheet that has a number field (not per field, which would
    /// duplicate it); on any other field it never shows.
    func vessKeyboardDoneButton() -> some View {
        modifier(NumberPadDoneButton())
    }
}

private struct NumberPadDoneButton: ViewModifier {
    @State private var focus = NumberPadFocus.shared

    func body(content: Content) -> some View {
        content.toolbar {
            if focus.isNumberPad {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") {
                        #if canImport(UIKit)
                        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                        #endif
                    }
                    .accessibilityIdentifier("keyboard.done")
                }
            }
        }
    }
}

/// Whether the field being edited uses a number pad, from UIKit's begin
/// and end editing notifications (they carry the field and its keyboard).
@MainActor @Observable
final class NumberPadFocus {
    static let shared = NumberPadFocus()

    private(set) var isNumberPad = false

    #if canImport(UIKit)
    /// The keyboards without a Return key.
    nonisolated static func isNumberPad(_ type: UIKeyboardType) -> Bool {
        [.numberPad, .decimalPad, .phonePad, .asciiCapableNumberPad].contains(type)
    }

    private init() {
        let center = NotificationCenter.default
        for name in [UITextField.textDidBeginEditingNotification, UITextView.textDidBeginEditingNotification] {
            center.addObserver(forName: name, object: nil, queue: .main) { note in
                MainActor.assumeIsolated {
                    let type = (note.object as? UITextField)?.keyboardType ?? (note.object as? UITextView)?.keyboardType
                    NumberPadFocus.shared.isNumberPad = type.map(NumberPadFocus.isNumberPad) ?? false
                }
            }
        }
        for name in [UITextField.textDidEndEditingNotification, UITextView.textDidEndEditingNotification] {
            center.addObserver(forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { NumberPadFocus.shared.isNumberPad = false }
            }
        }
    }
    #else
    private init() {}
    #endif
}

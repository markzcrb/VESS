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
    /// The title above the field as a sentence-case section header (bold,
    /// primary ink) instead of small caps, on pages whose headers are
    /// sentence case (onboarding).
    var sentenceCaseTitle = false
    /// The field's surface: the standard rounded field, or a capsule like
    /// the Coach composer's.
    var surface: Surface = .standard

    enum Surface {
        /// A rounded rectangle on `fill` with a hairline.
        case standard
        /// The Coach composer's capsule (`VESSComposerSurface`: Liquid Glass
        /// on iOS 26, `fill` before) at a full-width button's height and
        /// padding, for fields among glass buttons (sign-in). The title
        /// stands inside the empty field in `secondaryText` (on the brand
        /// gradient `tertiaryText` is under 4.5:1), not above it.
        case capsule
    }

    @FocusState private var isFocused: Bool

    init(
        _ title: LocalizedStringKey,
        text: Binding<String>,
        prompt: Text? = nil,
        unit: LocalizedStringKey? = nil,
        error: Text? = nil,
        titleInside: Bool = false,
        submitLabel: SubmitLabel = .done,
        sentenceCaseTitle: Bool = false,
        surface: Surface = .standard,
        onFocus: (() -> Void)? = nil
    ) {
        self.title = title
        self._text = text
        self.prompt = prompt
        self.unit = unit
        self.error = error
        self.titleInside = titleInside
        self.submitLabel = submitLabel
        self.sentenceCaseTitle = sentenceCaseTitle
        self.surface = surface
        self.onFocus = onFocus
    }

    var body: some View {
        let isCapsule = surface == .capsule
        // The capsule's radius is clamped to half the height, so it stays a
        // capsule when large text makes the field taller than `control`.
        let shape = RoundedRectangle(cornerRadius: isCapsule ? VESSHitTarget.control * 4 : VESSRadius.control,
                                     style: .continuous)

        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            // The field itself carries the label for VoiceOver.
            if !titleInside && !isCapsule {
                Text(title)
                    .vessTextStyle(sentenceCaseTitle ? .sectionHeader : .labelCaps)
                    .foregroundStyle(sentenceCaseTitle ? VESSColor.text : VESSColor.secondaryText)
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
                        if (titleInside || isCapsule) && text.isEmpty {
                            Text(title)
                                .vessTextStyle(.bodyM)
                                .foregroundStyle(isCapsule ? VESSColor.secondaryText : VESSColor.tertiaryText)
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
            // The capsule: a full-width button's padding (its text grows
            // clear of the edge at large sizes).
            .padding(.horizontal, isCapsule ? VESSSpacing.lg : VESSSpacing.md)
            .padding(.vertical, isCapsule ? VESSSpacing.sm : 0)
            .frame(minHeight: VESSHitTarget.control)
            .modifier(VESSTextFieldSurface(surface: surface, shape: shape))
            .overlay(shape.strokeBorder(borderColor, lineWidth: error != nil || isFocused ? 1.5 : isCapsule ? VESSSize.hairline : 1))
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
        return isFocused || surface == .capsule ? VESSColor.borderStrong : VESSColor.divider
    }
}

private struct VESSTextFieldSurface<S: Shape>: ViewModifier {
    let surface: VESSTextField.Surface
    let shape: S

    func body(content: Content) -> some View {
        switch surface {
        case .standard: content.background(VESSColor.fill, in: shape)
        // Tinted with `fill`: untinted, the brand gradient's mist showed
        // through and lifted Dark's glass until the placeholder fell
        // under 4.5:1.
        case .capsule: content.modifier(VESSComposerSurface(shape: shape, tint: VESSColor.fill))
        }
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
        content
            // The screen shrank for the Done bar: keep the field in view.
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { _ in
                #if canImport(UIKit)
                if focus.isNumberPad { DispatchQueue.main.async { focus.revealField() } }
                #endif
            }
            .toolbar {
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
///
/// With the keyboard down, Done waits until the keyboard is up. Added
/// together with the field, iOS 27's floating bar flew in ahead of the
/// keyboard, and SwiftUI's keyboard avoidance then settled 82 pt short of
/// it, leaving Done over a button docked above the keyboard (onboarding's
/// Continue) until focus moved. Added to a keyboard that is already up, as
/// when focus moves between fields, the layout makes room for it. That
/// room arrives after the field was scrolled into view, so the screen
/// brings the field back into view when it shrinks for the bar (Height sat
/// behind Continue).
@MainActor @Observable
final class NumberPadFocus {
    static let shared = NumberPadFocus()

    private(set) var isNumberPad = false
    /// Any text field or view is being edited, from its begin editing to
    /// its end (kept while focus moves between fields). Set before the
    /// keyboard starts to rise, and with a hardware keyboard too, so a bar
    /// docked at the bottom (W01's) can step aside.
    private(set) var isEditingText = false
    /// A software keyboard is on screen or on its way: from keyboardWillShow
    /// to keyboardDidHide, so a bar docked at the bottom comes back only
    /// once the keyboard is fully down.
    private(set) var isKeyboardShown = false
    /// The field being edited has a number pad (Done may still be waiting).
    @ObservationIgnored private var editsNumberPad = false
    @ObservationIgnored private var isKeyboardUp = false
    /// keyboardWillShow arrived: a keyboard is on its way, wait for it.
    @ObservationIgnored private var isKeyboardComing = false
    #if canImport(UIKit)
    @ObservationIgnored private weak var field: UIView?
    #endif

    #if canImport(UIKit)
    /// How long Done waits for the keyboard before it is added anyway.
    nonisolated static let keyboardShowFallback: TimeInterval = 0.6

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
                    let focus = NumberPadFocus.shared
                    focus.field = note.object as? UIView
                    if !focus.isEditingText { focus.isEditingText = true }
                    focus.editsNumberPad = type.map(NumberPadFocus.isNumberPad) ?? false
                    if !focus.editsNumberPad {
                        focus.isNumberPad = false
                    } else if focus.isKeyboardUp || focus.isNumberPad {
                        // Keyboard up, or from one number field to the next
                        // (Done still shown): at once, without a flicker.
                        focus.isNumberPad = true
                    } else {
                        // No keyboard comes up with a hardware keyboard, so
                        // no keyboardDidShow: Done is added anyway.
                        let field = focus.field
                        DispatchQueue.main.asyncAfter(deadline: .now() + NumberPadFocus.keyboardShowFallback) {
                            MainActor.assumeIsolated {
                                let focus = NumberPadFocus.shared
                                if focus.editsNumberPad, !focus.isNumberPad, !focus.isKeyboardComing, focus.field === field {
                                    focus.isNumberPad = true
                                }
                            }
                        }
                    }
                }
            }
        }
        for name in [UITextField.textDidEndEditingNotification, UITextView.textDidEndEditingNotification] {
            center.addObserver(forName: name, object: nil, queue: .main) { note in
                MainActor.assumeIsolated {
                    let focus = NumberPadFocus.shared
                    // A late end for a field that is no longer edited changes nothing.
                    guard focus.field == nil || note.object as? UIView === focus.field else { return }
                    focus.field = nil
                    focus.editsNumberPad = false
                    // Cleared on the next turn unless another field begins
                    // editing (focus moving between number fields keeps Done).
                    DispatchQueue.main.async {
                        MainActor.assumeIsolated {
                            let focus = NumberPadFocus.shared
                            if focus.field == nil {
                                focus.isNumberPad = false
                                if focus.isEditingText { focus.isEditingText = false }
                            }
                        }
                    }
                }
            }
        }
        center.addObserver(forName: UIResponder.keyboardWillShowNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated {
                let focus = NumberPadFocus.shared
                focus.isKeyboardComing = true
                if !focus.isKeyboardShown { focus.isKeyboardShown = true }
            }
        }
        center.addObserver(forName: UIResponder.keyboardDidHideNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated {
                let focus = NumberPadFocus.shared
                if focus.isKeyboardShown { focus.isKeyboardShown = false }
            }
        }
        center.addObserver(forName: UIResponder.keyboardDidShowNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated {
                let focus = NumberPadFocus.shared
                focus.isKeyboardComing = false
                focus.isKeyboardUp = true
                if focus.isNumberPad != focus.editsNumberPad { focus.isNumberPad = focus.editsNumberPad }
            }
        }
        center.addObserver(forName: UIResponder.keyboardWillHideNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated {
                NumberPadFocus.shared.isKeyboardUp = false
                NumberPadFocus.shared.isKeyboardComing = false
            }
        }
    }

    /// Scrolls the number field being edited into view in its scroll view,
    /// with a field's spacing around it (a no-op when it is in view).
    func revealField() {
        guard isNumberPad, let field else { return }
        var ancestor = field.superview
        while let view = ancestor, !(view is UIScrollView) { ancestor = view.superview }
        guard let scrollView = ancestor as? UIScrollView else { return }
        let rect = field.convert(field.bounds, to: scrollView).insetBy(dx: 0, dy: -VESSSpacing.md)
        scrollView.scrollRectToVisible(rect, animated: true)
    }
    #else
    private init() {}
    #endif
}

import SwiftUI

/// A search field: the composer's glass capsule with a thin light edge
/// (`vessInputSurface`), magnifier, field, and round buttons inside it at
/// the right: clear once something is typed, then an optional accessory
/// (the food search's barcode, a `VESSInputButton`).
struct VESSSearchField<Accessory: View>: View {
    let prompt: LocalizedStringResource
    @Binding var text: String
    /// Focus for a screen that moves it here (after the scanner).
    var isFocused: FocusState<Bool>.Binding?
    /// The text field's own identifier, for UI tests that type into it.
    var fieldIdentifier: String?
    @ViewBuilder var accessory: Accessory

    /// The field's focus when the screen doesn't pass its own.
    @FocusState private var ownFocus: Bool

    init(
        prompt: LocalizedStringResource,
        text: Binding<String>,
        isFocused: FocusState<Bool>.Binding? = nil,
        fieldIdentifier: String? = nil,
        @ViewBuilder accessory: () -> Accessory
    ) {
        self.prompt = prompt
        self._text = text
        self.isFocused = isFocused
        self.fieldIdentifier = fieldIdentifier
        self.accessory = accessory()
    }

    var body: some View {
        let hasButtons = !text.isEmpty || Accessory.self != EmptyView.self
        HStack(spacing: VESSSpacing.sm) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(VESSColor.secondaryText)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .accessibilityHidden(true)
            // The placeholder is drawn here: the system one is under 4.5:1,
            // and a custom prompt loses the scaled font at large sizes.
            TextField(text: $text, prompt: Text(verbatim: "")) { Text(prompt) }
                .vessTextStyle(.bodyM)
                .foregroundStyle(VESSColor.text)
                .background(alignment: .leading) {
                    if text.isEmpty {
                        Text(prompt)
                            .vessTextStyle(.bodyM)
                            .foregroundStyle(VESSColor.tertiaryText)
                            .lineLimit(1)
                            .accessibilityHidden(true)
                    }
                }
                .focused(focus)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .modifier(OptionalIdentifier(identifier: fieldIdentifier))
            if hasButtons {
                HStack(spacing: VESSInput.buttonGap) {
                    if !text.isEmpty {
                        VESSInputButton(systemImage: "xmark", label: "Clear search", ink: VESSColor.secondaryText) {
                            text = ""
                        }
                    }
                    accessory
                }
            }
        }
        .padding(.leading, VESSInput.textInset)
        .padding(.trailing, hasButtons ? VESSInput.buttonHitInset : VESSInput.textInset)
        // The round buttons' circles 6 pt from the edge; taller with large text.
        .padding(.vertical, VESSInput.buttonHitInset)
        .frame(minHeight: VESSInput.height)
        // A tap on the padding or the magnifier focuses the field; the
        // round buttons inside keep their own taps.
        .contentShape(Capsule())
        .onTapGesture { focus.wrappedValue = true }
        .vessInputSurface(in: Capsule())
    }

    private var focus: FocusState<Bool>.Binding { isFocused ?? $ownFocus }
}

extension VESSSearchField where Accessory == EmptyView {
    init(
        prompt: LocalizedStringResource,
        text: Binding<String>,
        isFocused: FocusState<Bool>.Binding? = nil,
        fieldIdentifier: String? = nil
    ) {
        self.init(prompt: prompt, text: text, isFocused: isFocused, fieldIdentifier: fieldIdentifier) { EmptyView() }
    }
}

private struct OptionalIdentifier: ViewModifier {
    let identifier: String?

    func body(content: Content) -> some View {
        if let identifier { content.accessibilityIdentifier(identifier) } else { content }
    }
}

#if DEBUG
private struct VESSSearchFieldSamples: View {
    @State private var empty = ""
    @State private var query = "Skyr"

    var body: some View {
        VStack(spacing: VESSSpacing.md) {
            VESSSearchField(prompt: "Search foods or brands", text: $empty) {
                VESSInputButton(systemImage: "barcode", label: "Scan a barcode") {}
            }
            VESSSearchField(prompt: "Search foods or brands", text: $query) {
                VESSInputButton(systemImage: "barcode", label: "Scan a barcode") {}
            }
            VESSSearchField(prompt: "Search countries", text: $empty)
        }
        .padding(VESSSpacing.screenInset)
        .frame(maxHeight: .infinity)
        .background(VESSColor.card)
    }
}

#Preview("Search field · Dark") {
    VESSSearchFieldSamples().preferredColorScheme(.dark)
}

#Preview("Search field · Light") {
    VESSSearchFieldSamples().preferredColorScheme(.light)
}

#Preview("Search field · AX5") {
    VESSSearchFieldSamples().dynamicTypeSize(.accessibility5).preferredColorScheme(.dark)
}
#endif

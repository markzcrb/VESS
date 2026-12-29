import SwiftUI

/// A one-time code as separate boxes over one real text field (polish
/// round 14): the active box is outlined with a caret, each digit springs
/// in, and a rejected code shakes the row with a calm line below.
///
/// The text field underneath is what's focused, typed into, pasted into
/// and autofilled (`.oneTimeCode`), and the one element VoiceOver sees:
/// the boxes are only drawn over it.
///
///     VESSCodeField("Verification code", code: $code, length: 6,
///                   error: message, fieldIdentifier: "account.code")
struct VESSCodeField: View {
    let title: LocalizedStringResource
    @Binding var code: String
    let length: Int
    /// Set when the code was rejected: the boxes outline in amber, the row
    /// shakes once (with an error haptic) and this reads below them.
    var error: LocalizedStringResource?
    /// Focus the field (and so bring up the keyboard) when it appears.
    var focusesOnAppear = true
    /// The text field's accessibility identifier, for UI tests.
    var fieldIdentifier: String?

    @FocusState private var isFocused: Bool
    @State private var rejections = 0
    /// Set by a rejection: the next keypress, paste or autofill starts a new
    /// code instead of being cut off by the full boxes.
    @State private var startsOver = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .title) private var scaledBoxHeight = VESSCodeBox.height

    init(
        _ title: LocalizedStringResource,
        code: Binding<String>,
        length: Int,
        error: LocalizedStringResource? = nil,
        focusesOnAppear: Bool = true,
        fieldIdentifier: String? = nil
    ) {
        self.title = title
        self._code = code
        self.length = length
        self.error = error
        self.focusesOnAppear = focusesOnAppear
        self.fieldIdentifier = fieldIdentifier
    }

    private var boxHeight: CGFloat { min(scaledBoxHeight, VESSCodeBox.maxHeight) }
    /// The box that takes the next digit; the last one once the code is full.
    private var activeIndex: Int { min(code.count, length - 1) }

    var body: some View {
        let shakes = !reduceMotion
        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            ZStack {
                field
                boxes
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .frame(height: boxHeight)
            .contentShape(Rectangle())
            .onTapGesture { isFocused = true }
            .keyframeAnimator(initialValue: CGFloat.zero, trigger: rejections) { row, offset in
                row.offset(x: shakes ? offset : 0)
            } keyframes: { _ in
                KeyframeTrack {
                    LinearKeyframe(VESSCodeBox.shakeDistance, duration: VESSMotion.codeShakeStep)
                    LinearKeyframe(-VESSCodeBox.shakeDistance, duration: VESSMotion.codeShakeStep)
                    LinearKeyframe(VESSCodeBox.shakeDistance / 2, duration: VESSMotion.codeShakeStep)
                    LinearKeyframe(-VESSCodeBox.shakeDistance / 2, duration: VESSMotion.codeShakeStep)
                    SpringKeyframe(0, duration: VESSMotion.codeShakeStep * 2)
                }
            }
            .vessHaptic(.error, trigger: rejections)

            if let error {
                Text(error)
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.warningText)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
                    // The field carries it as a hint, and it's announced.
                    .accessibilityHidden(true)
            }
        }
        .animation(VESSMotion.fade, value: error != nil)
        .onChange(of: error != nil) { _, rejected in
            guard rejected else { return }
            rejections += 1
            startsOver = true
            if let error { AccessibilityNotification.Announcement(String(localized: error)).post() }
        }
        .task {
            if focusesOnAppear { isFocused = true }
        }
    }

    /// The real field: invisible text and caret, full size under the boxes.
    private var field: some View {
        TextField(text: $code, prompt: Text(verbatim: "")) { Text(title) }
            .focused($isFocused)
            .keyboardType(.numberPad)
            .textContentType(.oneTimeCode)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .foregroundStyle(.clear)
            .tint(.clear)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // Digits only, never more than the boxes: a pasted "123 456" fills them.
            // After a rejection the old digits stay in view until the next
            // keypress, paste or autofill, which starts a new code.
            .onChange(of: code) { old, new in
                let added = startsOver && new.count > old.count && new.hasPrefix(old)
                startsOver = false
                let typed = added ? String(new.dropFirst(old.count)) : new
                let digits = String(typed.filter { $0.isASCII && $0.isNumber }.prefix(length))
                if digits != new { code = digits }
            }
            .accessibilityLabel(Text(title))
            .accessibilityHint(error.map { Text($0) } ?? Text(verbatim: ""))
            .accessibilityIdentifier(fieldIdentifier ?? "")
    }

    private var boxes: some View {
        let digits = Array(code)
        return HStack(spacing: VESSCodeBox.gap) {
            ForEach(0..<length, id: \.self) { index in
                box(digit: index < digits.count ? digits[index] : nil, isActive: isFocused && index == activeIndex)
            }
        }
        .animation(reduceMotion ? VESSMotion.reducedCrossfade : VESSMotion.codeDigit, value: code)
        .animation(VESSMotion.selection, value: isFocused)
    }

    private func box(digit: Character?, isActive: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: VESSCodeBox.radius, style: .continuous)
        return ZStack {
            if let digit {
                Text(String(digit))
                    .vessTextStyle(.timerBar)
                    .foregroundStyle(VESSColor.text)
                    .minimumScaleFactor(VESSCodeBox.digitMinimumScale)
                    .lineLimit(1)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                    .transition(reduceMotion
                        ? .opacity
                        : .scale(scale: VESSCodeBox.digitScaleFrom)
                            .combined(with: .offset(y: VESSCodeBox.digitRise))
                            .combined(with: .opacity))
            } else if isActive {
                VESSCodeCaret(height: boxHeight * VESSCodeBox.caretHeightRatio)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(VESSColor.fill, in: shape)
        .overlay(shape.strokeBorder(outline(isActive: isActive),
                                    lineWidth: isActive || error != nil ? VESSCodeBox.activeStroke : VESSCodeBox.stroke))
    }

    private func outline(isActive: Bool) -> Color {
        if error != nil { return VESSColor.warning }
        return isActive ? VESSColor.borderStrong : VESSColor.divider
    }
}

/// The blinking caret in the active box; steady with Reduce Motion.
private struct VESSCodeCaret: View {
    let height: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Capsule()
            .fill(VESSColor.text)
            .frame(width: VESSCodeBox.caretWidth, height: height)
            .phaseAnimator(reduceMotion ? [1.0] : [1.0, 0.0]) { caret, opacity in
                caret.opacity(opacity)
            } animation: { _ in
                VESSMotion.codeCaretBlink
            }
    }
}

#Preview("Code field") {
    @Previewable @State var empty = ""
    @Previewable @State var partial = "482"
    @Previewable @State var rejected = "482915"
    VStack(spacing: VESSSpacing.xxl) {
        VESSCodeField("Verification code", code: $empty, length: 6, focusesOnAppear: false)
        VESSCodeField("Verification code", code: $partial, length: 6)
        VESSCodeField("Verification code", code: $rejected, length: 6,
                      error: "That code didn't work. Check it, or send a new one.", focusesOnAppear: false)
    }
    .padding(VESSSpacing.screenInset)
    .background(VESSColor.background)
}

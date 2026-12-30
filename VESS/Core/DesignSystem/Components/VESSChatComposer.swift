import SwiftUI

/// A chat's composer (`References/polish-round/chat-composer.jpg`): a tall
/// capsule with a thin border, the field at the left and a round send
/// button at the right. Liquid Glass on iOS 26, the `fill` surface before
/// it. The button is solid (`accentFill`) once there's something to send,
/// quiet before. No attachment or voice buttons.
///
/// With more lines the capsule grows into a rounded rectangle and the
/// button stays at the bottom.
struct VESSChatComposer<Field: View>: View {
    /// Whether the draft can be sent: the button is solid and enabled.
    let canSend: Bool
    var sendIdentifier = "composer.send"
    let send: () -> Void
    @ViewBuilder let field: Field

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: VESSComposer.minHeight / 2, style: .continuous)
        HStack(alignment: .bottom, spacing: VESSSpacing.xxs) {
            field
                .padding(.leading, VESSSpacing.lg)
                .padding(.vertical, VESSSpacing.sm)
                .frame(maxWidth: .infinity, minHeight: VESSComposer.minHeight, alignment: .leading)
            sendButton
                .padding(.trailing, VESSComposer.buttonInset)
                .padding(.bottom, VESSComposer.buttonInset)
        }
        .modifier(VESSComposerSurface(shape: shape))
        .overlay(shape.strokeBorder(VESSColor.borderStrong, lineWidth: VESSSize.hairline))
    }

    private var sendButton: some View {
        Button(action: send) {
            Image(systemName: "arrow.up")
                .font(.body.weight(.semibold))
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .foregroundStyle(canSend ? VESSColor.onAccent : VESSColor.tertiaryText)
                .frame(width: VESSComposer.sendButton, height: VESSComposer.sendButton)
                .background(canSend ? VESSColor.accentFill : VESSColor.fill, in: Circle())
                .frame(minWidth: VESSHitTarget.minimum, minHeight: VESSHitTarget.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!canSend)
        // A colour change only, so it stays with Reduce Motion.
        .animation(VESSMotion.fade, value: canSend)
        .accessibilityLabel("Send")
        .accessibilityIdentifier(sendIdentifier)
    }
}

/// The composer's surface: glass on iOS 26, a solid `fill` before and with
/// Reduce Transparency. Also every input's (`vessInputSurface`).
struct VESSComposerSurface<S: Shape>: ViewModifier {
    let shape: S
    /// Tints the glass, so text on it keeps its contrast over a coloured
    /// backdrop (the capsule text field on the brand gradient).
    var tint: Color?

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        if reduceTransparency {
            content.background(VESSColor.fill, in: shape)
        } else if #available(iOS 26, *) {
            content.glassEffect(.regular.tint(tint), in: shape)
        } else {
            content.background(VESSColor.fill, in: shape)
        }
    }
}

#if DEBUG
private struct VESSChatComposerPreview: View {
    @State var draft: String

    var body: some View {
        VESSChatComposer(canSend: !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, send: {}) {
            TextField("Ask Coach", text: $draft, axis: .vertical)
                .vessTextStyle(.bodyM)
                .foregroundStyle(VESSColor.text)
                .lineLimit(1...5)
        }
    }
}

#Preview("Chat composer") {
    VStack(spacing: VESSSpacing.md) {
        VESSChatComposerPreview(draft: "")
        VESSChatComposerPreview(draft: "What could I add at lunch?")
        VESSChatComposerPreview(draft: "Ideas for a nut-free dinner with salmon, rice and greens that fits what's left of today?")
    }
    .padding(VESSSpacing.screenInset)
    .frame(maxHeight: .infinity)
    .background(VESSColor.background)
    .preferredColorScheme(.dark)
}

#Preview("Chat composer · Light") {
    VStack(spacing: VESSSpacing.md) {
        VESSChatComposerPreview(draft: "")
        VESSChatComposerPreview(draft: "What could I add at lunch?")
    }
    .padding(VESSSpacing.screenInset)
    .frame(maxHeight: .infinity)
    .background(VESSColor.background)
    .preferredColorScheme(.light)
}
#endif

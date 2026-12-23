import SwiftUI

/// A chat bubble (`References/coach/chat-bubbles.jpg`): one shape and
/// padding for both sides. The user's bubbles are quiet grey on the right;
/// the other side (Coach) is the strong one on the left: light in Dark,
/// white in Light. The content inherits the bubble's foreground, so
/// `.secondary` inside it stays readable.
struct VESSChatBubble<Content: View>: View {
    enum Side {
        case user
        case other
    }

    let side: Side
    @ViewBuilder let content: Content

    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: .body) private var scaledRadius = VESSBubble.radius

    var body: some View {
        let radius = min(scaledRadius, VESSBubble.radius * VESSBubble.radiusMaxScale)
        content
            .foregroundStyle(foreground)
            .padding(.horizontal, VESSBubble.horizontalPadding)
            .padding(.vertical, VESSBubble.verticalPadding)
            .background(fill, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .frame(maxWidth: .infinity, alignment: side == .user ? .trailing : .leading)
            .padding(side == .user ? .leading : .trailing, VESSBubble.freeSide)
    }

    private var fill: Color {
        switch side {
        case .user: VESSColor.fill
        case .other: colorScheme == .dark ? VESSColor.accentFill : VESSColor.card
        }
    }

    private var foreground: Color {
        switch side {
        case .user: VESSColor.text
        case .other: colorScheme == .dark ? VESSColor.onAccent : VESSColor.text
        }
    }
}

#if DEBUG
#Preview("Chat bubbles") {
    VStack(spacing: VESSSpacing.xs) {
        VESSChatBubble(side: .user) {
            Text(verbatim: "What could I add at lunch?").vessTextStyle(.bodyM)
        }
        VESSChatBubble(side: .other) {
            Text(verbatim: "A bowl with salmon or tofu, rice and greens would bring lunch close to your usual share.")
                .vessTextStyle(.bodyM)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
    .padding(VESSSpacing.screenInset)
    .background(VESSColor.background)
    .preferredColorScheme(.dark)
}
#endif

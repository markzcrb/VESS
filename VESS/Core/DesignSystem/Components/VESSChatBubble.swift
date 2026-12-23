import SwiftUI

/// A chat bubble (`References/coach/chat-bubbles.jpg`): one shape and
/// padding for both sides. The user's bubbles are quiet grey on the right;
/// the other side (Coach) is the strong one on the left: light in Dark,
/// white in Light. The content inherits the bubble's foreground, so
/// `.secondary` inside it stays readable. The last bubble of a run of the
/// user's gets a tail at the bottom right (`hasTail`).
struct VESSChatBubble<Content: View>: View {
    enum Side {
        case user
        case other
    }

    let side: Side
    var hasTail = false
    @ViewBuilder let content: Content

    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: .body) private var scaledRadius = VESSBubble.radius

    var body: some View {
        let radius = min(scaledRadius, VESSBubble.radius * VESSBubble.radiusMaxScale)
        content
            .foregroundStyle(foreground)
            .padding(.horizontal, VESSBubble.horizontalPadding)
            .padding(.vertical, VESSBubble.verticalPadding)
            .background(fill, in: VESSChatBubbleShape(radius: radius, hasTail: hasTail && side == .user))
            .frame(maxWidth: .infinity, alignment: side == .user ? .trailing : .leading)
            .padding(side == .user ? .leading : .trailing, VESSBubble.freeSide)
            .padding(.trailing, side == .user ? VESSBubble.userTrailingInset : 0)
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

/// The bubble, and for the user's last one a small tail at the bottom
/// right that reaches `VESSBubble.tailReach` past the edge.
struct VESSChatBubbleShape: Shape {
    let radius: CGFloat
    var hasTail = false

    func path(in rect: CGRect) -> Path {
        // No more than a capsule, for the body and the tail's anchor alike.
        let r = min(radius, rect.height / 2)
        let bubble = RoundedRectangle(cornerRadius: r, style: .continuous).path(in: rect)
        guard hasTail else { return bubble }
        let reach = VESSBubble.tailReach
        let x = rect.maxX, y = rect.maxY
        var tail = Path()
        tail.move(to: CGPoint(x: x - reach / 2, y: y - r * 0.75))
        tail.addQuadCurve(to: CGPoint(x: x + reach, y: y), control: CGPoint(x: x - reach / 6, y: y - reach / 4))
        tail.addQuadCurve(to: CGPoint(x: x - reach * 1.5, y: y - reach / 3), control: CGPoint(x: x - reach / 6, y: y + reach / 9))
        tail.closeSubpath()
        return bubble.union(tail)
    }
}

#if DEBUG
#Preview("Chat bubbles") {
    VStack(spacing: VESSSpacing.xs) {
        VESSChatBubble(side: .user) {
            Text(verbatim: "I had skyr with berries for breakfast.").vessTextStyle(.bodyM)
        }
        VESSChatBubble(side: .user, hasTail: true) {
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

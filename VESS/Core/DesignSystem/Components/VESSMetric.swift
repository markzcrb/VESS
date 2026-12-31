import SwiftUI

/// A number with its unit or context set beside it on the same baseline,
/// such as "1,840 of 2,400 kcal" or "1.4 L".
struct VESSMetric: View {
    let value: Text
    var context: Text?
    var style: VESSTextStyle = .metricHero
    /// Overrides the context's size; nil keeps the size picked from `style`.
    var contextStyle: VESSTextStyle? = nil
    var spacing: CGFloat = VESSSpacing.xs

    var body: some View {
        // Context sits beside the number when it fits on one line, otherwise
        // directly below it (large text sizes).
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: spacing) {
                valueText
                contextText?.fixedSize()
            }
            VStack(alignment: .leading, spacing: 0) {
                valueText
                contextText
            }
        }
    }

    private var valueText: some View {
        value
            .vessTextStyle(style)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }

    private var contextText: (some View)? {
        // Beside a hero number the context steps up to body size,
        // so the target reads as part of the figure, not a footnote.
        context.map { context in
            Group {
                if let contextStyle {
                    context.vessTextStyle(contextStyle)
                } else {
                    context.font(style == .metricHero || style == .metricLarge ? .body : .subheadline)
                }
            }
            .foregroundStyle(VESSColor.secondaryText)
        }
    }
}

/// A small dot plus label, as used at the top of metric cards ("● Calories").
struct VESSDotLabel: View {
    let title: LocalizedStringKey
    let tint: Color

    var body: some View {
        HStack(spacing: VESSSpacing.xs - 2) {
            Circle()
                .fill(tint)
                .frame(width: 6, height: 6)
                .accessibilityHidden(true)
            Text(title)
                .vessTextStyle(.label)
        }
    }
}

/// A small tracked-caps tag, such as "Recorded", "Entered", "Use by Thu" or
/// "New". The text always carries the meaning; tint is secondary.
///
/// A tag never wraps ("MISSI / NG"): it takes its own width, so the text
/// beside it is what gives. Only when even the whole line is too narrow (a
/// long tag at accessibility sizes) does it scale down, still on one line.
/// To put a tag under a row's title when the row is narrow, pass it to
/// `VESSRow(tag:)`.
struct VESSTag: View {
    enum Tone {
        case neutral
        case positive
        case warning
        case accent
    }

    let text: Text
    var tone: Tone = .neutral

    /// The smallest a tag scales to when its line is narrower than it.
    private static let minimumScale: CGFloat = 0.6

    var body: some View {
        ViewThatFits(in: .horizontal) {
            label.fixedSize()
            label.minimumScaleFactor(Self.minimumScale)
        }
        .padding(.horizontal, VESSSpacing.xs - 1)
        .padding(.vertical, VESSSpacing.xxs)
        .background(background, in: RoundedRectangle(cornerRadius: VESSRadius.tag, style: .continuous))
    }

    private var label: some View {
        text
            .vessTextStyle(.labelCapsS)
            .foregroundStyle(foreground)
            .lineLimit(1)
    }

    private var foreground: Color {
        switch tone {
        case .neutral: VESSColor.secondaryText
        case .positive: VESSColor.statusOptimalText
        case .warning: VESSColor.warningText
        case .accent: VESSColor.accent
        }
    }

    private var background: Color {
        switch tone {
        case .neutral: VESSColor.fill
        case .positive: VESSColor.tintOptimal
        case .warning: VESSColor.tintPoor
        case .accent: VESSColor.tintLink
        }
    }
}

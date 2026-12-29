import SwiftUI

/// A day in the Plan week strip and month grid (17, 18; Figma PlanDay).
///
/// - State: Default, Selected (filled), Today (a ring, only when not
///   selected: Selected wins), Muted (outside the month).
/// - Dot: filled when all main meals are planned or eaten, half-filled for
///   some, none for nothing. Neutral colours only, never a metric hue.
/// - With `showsWeekday` (the week strip) the selected day is a tall pill;
///   without it (the month grid) a circle.
struct VESSPlanDay: View {
    enum Dot: Equatable { case none, some, all }

    let date: Date
    var dot: Dot = .none
    var isSelected = false
    var isToday = false
    var isMuted = false
    var showsWeekday = true
    /// Spoken after the date: "2 of 3 meals planned".
    var spokenStatus: Text?
    /// Shared by the days of one strip or grid page, so the selected marker
    /// is one view that slides to a newly picked day; `nil` (Reduce
    /// Motion) lets it fade instead.
    var selectionGroup: SelectionGroup?
    let action: () -> Void

    struct SelectionGroup {
        let namespace: Namespace.ID
        let id: AnyHashable
    }

    @ScaledMetric(relativeTo: .body) private var scaledSize: CGFloat = 44

    /// Seven across must fit the width; the week strip scrolls at AX sizes.
    private var size: CGFloat { min(scaledSize, 52) }

    var body: some View {
        Button { action() } label: {
            VStack(spacing: VESSSpacing.xxs) {
                if showsWeekday {
                    Text(date, format: .dateTime.weekday(.narrow))
                        .vessTextStyle(.labelCapsS)
                        .foregroundStyle(isSelected ? VESSColor.onAccent : VESSColor.tertiaryText)
                }
                Text(date, format: .dateTime.day())
                    .vessTextStyle(.numberS)
                    .monospacedDigit()
                    .foregroundStyle(numberColor)
                dotView
            }
            .lineLimit(1)
            .padding(.vertical, VESSSpacing.xs)
            // Narrow screens (SE at large sizes) shrink the shape, never overlap.
            .frame(maxWidth: size)
            // The design's height, or taller when the text needs it, so the
            // pill always holds the letter, the number and the dot.
            .frame(minHeight: showsWeekday ? size * 1.45 : size)
            .background {
                DayMarkerLayout(isRound: !showsWeekday) { selectionShape }
            }
            .frame(maxWidth: .infinity, minHeight: VESSHitTarget.minimum)
            // Always its full height: probed with a small height, the min
            // frame alone answers 44 pt, so the strip reserved less than it
            // drew and the pill ran into the title and the line below.
            .fixedSize(horizontal: false, vertical: true)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityShowsLargeContentViewer { Text(date, format: .dateTime.weekday(.abbreviated).day()) }
    }

    private var numberColor: Color {
        if isSelected { return VESSColor.onAccent }
        return isMuted ? VESSColor.tertiaryText : VESSColor.text
    }

    private var dotView: some View {
        DotMark(dot: dot, color: isSelected ? VESSColor.onAccent : VESSColor.text)
    }

    /// The meal marker under a day, also drawn in the calendar's legend:
    /// a full dot for all main meals, a half-filled one for some. Primary
    /// ink, so it reads in Light and Dark; it keeps its height when empty.
    struct DotMark: View {
        let dot: Dot
        var color: Color = VESSColor.text

        @ScaledMetric(relativeTo: .caption) private var scaledSize: CGFloat = 7
        /// Grows a little with the text, never past the legend's line.
        private var size: CGFloat { min(scaledSize, 11) }

        var body: some View {
            Group {
                switch dot {
                case .all:
                    Circle().fill(color)
                case .some:
                    Circle()
                        .strokeBorder(color, lineWidth: 1.25)
                        .background {
                            // The left half filled.
                            Circle().fill(color).mask(alignment: .leading) {
                                Rectangle().frame(width: size / 2)
                            }
                        }
                case .none:
                    Color.clear
                }
            }
            .frame(width: size, height: size)
            .accessibilityHidden(true)
        }
    }

    /// One capsule for both, so the strip's pill reshapes into the grid's
    /// circle as the month opens. `DayMarkerLayout` sizes it: the whole cell
    /// in the strip, a square in the grid, where a capsule is a true circle.
    @ViewBuilder
    private var selectionShape: some View {
        if isSelected {
            if let selectionGroup {
                Capsule().fill(VESSColor.accentFill)
                    .matchedGeometryEffect(id: selectionGroup.id, in: selectionGroup.namespace)
            } else {
                Capsule().fill(VESSColor.accentFill)
            }
        } else if isToday {
            Capsule().strokeBorder(VESSColor.text, lineWidth: 1.5)
        }
    }

    /// "Friday 23 October, today, 2 of 3 meals planned".
    private var accessibilityText: Text {
        var text = Text(date, format: .dateTime.weekday(.wide).day().month(.wide))
        if isToday { text = Text("\(text), today") }
        if let spokenStatus { text = Text("\(text), \(spokenStatus)") }
        return text
    }
}

/// The day's marker: the whole cell (the strip's pill) or, with `isRound`,
/// the largest centred square (the grid's circle), so it's round at every
/// text size and screen width. A change of `isRound` inside an animation
/// moves between the two; at rest it's one or the other.
private struct DayMarkerLayout: Layout {
    var isRound: Bool

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let side = min(bounds.width, bounds.height)
        let size = isRound ? CGSize(width: side, height: side) : bounds.size
        for subview in subviews {
            subview.place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center, proposal: ProposedViewSize(size))
        }
    }
}

#Preview("States") {
    let day = AppClock.now
    HStack(spacing: 0) {
        VESSPlanDay(date: day, dot: .none, action: {})
        VESSPlanDay(date: day, dot: .some, action: {})
        VESSPlanDay(date: day, dot: .all, action: {})
        VESSPlanDay(date: day, dot: .some, isSelected: true, action: {})
        VESSPlanDay(date: day, dot: .some, isToday: true, action: {})
        VESSPlanDay(date: day, isMuted: true, showsWeekday: false, action: {})
        VESSPlanDay(date: day, dot: .all, isSelected: true, showsWeekday: false, action: {})
    }
    .padding()
    .background(VESSColor.background)
    .preferredColorScheme(.dark)
}

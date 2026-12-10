import ActivityKit
import SwiftUI
import WidgetKit

/// The strength session's rest (W02) on the Lock Screen and in the Dynamic
/// Island. The app sends finished strings (`RestActivityAttributes`); this
/// only lays them out and counts down by the system clock.
///
/// One hierarchy everywhere: timer glyph and "Rest" with the countdown on
/// the same row, then the next set and a bar draining with the rest. Once
/// over: one checkmark and "Rest is over", the next set, no bar; "Go" in
/// the compact island.
struct VESSRestActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RestActivityAttributes.self) { context in
            RestLockScreenView(context: context)
                .activityBackgroundTint(Palette.background)
                .activitySystemActionForegroundColor(Palette.text)
        } dynamicIsland: { context in
            let rest = RestPhase(context: context)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    RestTitle(rest: rest)
                        .font(.headline)
                        .frame(maxHeight: .infinity, alignment: .center)
                        .padding(.leading, Metrics.expandedInset)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    RestCountdown(rest: rest, placeholder: Metrics.wideCountdown)
                        .font(.title.weight(.semibold))
                        .foregroundStyle(Palette.accent)
                        .frame(maxHeight: .infinity, alignment: .center)
                        .padding(.trailing, Metrics.expandedInset)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    RestDetail(context: context, rest: rest)
                        .padding(.horizontal, Metrics.expandedInset)
                }
            } compactLeading: {
                RestGlyph(rest: rest)
            } compactTrailing: {
                Group {
                    if rest.isRunning {
                        RestCountdown(rest: rest, placeholder: Metrics.compactCountdown)
                    } else {
                        Text("Go", comment: "Live Activity, compact Dynamic Island: the rest is over, time for the next set. Keep it very short.")
                            .accessibilityLabel(Text("Rest is over", comment: "Live Activity: the rest between strength sets has ended."))
                    }
                }
                .font(.body.weight(.semibold))
                .foregroundStyle(Palette.accent)
            } minimal: {
                RestRing(rest: rest)
            }
            .keylineTint(Palette.accent)
        }
    }
}

/// Running (with the interval to count down) or over: no rest, the app
/// marked it stale at its end, or the end date has passed.
private enum RestPhase {
    case running(ClosedRange<Date>)
    case over

    init(context: ActivityViewContext<RestActivityAttributes>) {
        if let interval = context.state.restInterval, !context.isStale, interval.upperBound > .now {
            self = .running(interval)
        } else {
            self = .over
        }
    }

    var isRunning: Bool {
        if case .running = self { true } else { false }
    }
}

private struct RestLockScreenView: View {
    let context: ActivityViewContext<RestActivityAttributes>

    var body: some View {
        let rest = RestPhase(context: context)
        VStack(alignment: .leading, spacing: Metrics.rowSpacing) {
            HStack(alignment: .firstTextBaseline) {
                RestTitle(rest: rest)
                    .font(.headline)
                Spacer(minLength: Metrics.rowSpacing)
                RestCountdown(rest: rest, placeholder: Metrics.wideCountdown)
                    .font(.largeTitle.weight(.semibold))
                    .foregroundStyle(Palette.text)
            }
            RestDetail(context: context, rest: rest)
        }
        .padding(Metrics.lockPadding)
    }
}

/// The timer glyph in the accent; a checkmark once the rest is over.
private struct RestGlyph: View {
    let rest: RestPhase

    var body: some View {
        Image(systemName: rest.isRunning ? "timer" : "checkmark")
            .fontWeight(.semibold)
            .foregroundStyle(Palette.accent)
            .accessibilityHidden(true)
    }
}

/// Glyph and "Rest", or glyph and "Rest is over".
private struct RestTitle: View {
    let rest: RestPhase

    var body: some View {
        HStack(spacing: Metrics.glyphSpacing) {
            RestGlyph(rest: rest)
            Group {
                if rest.isRunning {
                    Text("Rest", comment: "Live Activity: the rest between strength sets.")
                } else {
                    Text("Rest is over", comment: "Live Activity: the rest between strength sets has ended.")
                }
            }
            .foregroundStyle(Palette.text)
            .lineLimit(1)
            // Large text sizes: shrink rather than truncate "Rest is over".
            .minimumScaleFactor(0.6)
            .layoutPriority(1)
        }
    }
}

/// "Next: Bench press · set 3 · 72.5 kg × 8" (or, resting after the last
/// set, the exercise) over a bar that drains with the rest. Once over: the
/// next set alone, nothing when every set is done.
private struct RestDetail: View {
    let context: ActivityViewContext<RestActivityAttributes>
    let rest: RestPhase

    var body: some View {
        VStack(alignment: .leading, spacing: Metrics.rowSpacing) {
            if let line = context.state.nextSetFull ?? (rest.isRunning ? context.state.exerciseName : nil) {
                Text(verbatim: line)
                    .font(.subheadline)
                    .foregroundStyle(Palette.secondaryText)
                    .monospacedDigit()
                    .lineLimit(1)
            }
            if case .running(let interval) = rest {
                RestBar(interval: interval)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// "1:43" counting down, trailing-aligned in a slot as wide as `placeholder`
/// at the current font: the digits don't shift and the timer text doesn't
/// claim the whole row. Nothing once over: the title's checkmark says it.
private struct RestCountdown: View {
    let rest: RestPhase
    let placeholder: String

    var body: some View {
        switch rest {
        case .running(let interval):
            Text(verbatim: placeholder)
                .hidden()
                .overlay(alignment: .trailing) {
                    Text(timerInterval: interval, countsDown: true, showsHours: false)
                        .multilineTextAlignment(.trailing)
                }
                .monospacedDigit()
        case .over:
            EmptyView()
        }
    }
}

/// The share of the rest still to go as a ring (minimal island); the
/// checkmark once over.
private struct RestRing: View {
    let rest: RestPhase

    var body: some View {
        switch rest {
        case .running(let interval):
            ProgressView(timerInterval: interval, countsDown: true) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .progressViewStyle(.circular)
            .tint(Palette.accent)
            .accessibilityHidden(true)
        case .over:
            // The glyph is hidden from VoiceOver elsewhere; here it's all there is.
            Image(systemName: "checkmark")
                .fontWeight(.semibold)
                .foregroundStyle(Palette.accent)
                .accessibilityLabel(Text("Rest is over", comment: "Live Activity: the rest between strength sets has ended."))
        }
    }
}

/// The share of the rest still to go as a line.
private struct RestBar: View {
    let interval: ClosedRange<Date>

    var body: some View {
        ProgressView(timerInterval: interval, countsDown: true) {
            EmptyView()
        } currentValueLabel: {
            EmptyView()
        }
        .progressViewStyle(.linear)
        .tint(Palette.accent)
        .accessibilityHidden(true)
    }
}

/// The app's colour tokens, copied into this extension's asset catalog
/// under the same names, so Light and Dark match the app.
private enum Palette {
    static let accent = Color(.vessAccent)
    static let text = Color(.vessText)
    static let secondaryText = Color(.vessSecondaryText)
    static let background = Color(.vessCard)
}

private enum Metrics {
    static let lockPadding: CGFloat = 16
    static let rowSpacing: CGFloat = 8
    static let glyphSpacing: CGFloat = 6
    static let expandedInset: CGFloat = 6
    /// Width slots for the countdown (monospaced digits): up to 59:59 where
    /// there is room, up to 9:59 in the compact island.
    static let wideCountdown = "00:00"
    static let compactCountdown = "0:00"
}

// MARK: - Previews

private extension RestActivityAttributes {
    static let preview = RestActivityAttributes(sessionTitle: "Upper body")
}

private extension RestActivityAttributes.ContentState {
    /// Chest dip, set 2 next, 1:43 of a 2:00 rest left.
    static let resting = RestActivityAttributes.ContentState(
        restStartedAt: .now.addingTimeInterval(-17), restEndsAt: .now.addingTimeInterval(103),
        exerciseName: "Chest dip", nextSetFull: "Next: Chest dip · set 2 · 8 reps"
    )
    static let over = RestActivityAttributes.ContentState(
        restStartedAt: nil, restEndsAt: nil,
        exerciseName: "Chest dip", nextSetFull: "Next: Chest dip · set 2 · 8 reps"
    )
    /// Over after the last set: no next set.
    static let allDone = RestActivityAttributes.ContentState(
        restStartedAt: nil, restEndsAt: nil, exerciseName: "Chest dip", nextSetFull: nil
    )
}

#Preview("Lock Screen", as: .content, using: RestActivityAttributes.preview) {
    VESSRestActivity()
} contentStates: {
    RestActivityAttributes.ContentState.resting
    RestActivityAttributes.ContentState.over
    RestActivityAttributes.ContentState.allDone
}

#Preview("Island compact", as: .dynamicIsland(.compact), using: RestActivityAttributes.preview) {
    VESSRestActivity()
} contentStates: {
    RestActivityAttributes.ContentState.resting
    RestActivityAttributes.ContentState.over
    RestActivityAttributes.ContentState.allDone
}

#Preview("Island expanded", as: .dynamicIsland(.expanded), using: RestActivityAttributes.preview) {
    VESSRestActivity()
} contentStates: {
    RestActivityAttributes.ContentState.resting
    RestActivityAttributes.ContentState.over
    RestActivityAttributes.ContentState.allDone
}

#Preview("Island minimal", as: .dynamicIsland(.minimal), using: RestActivityAttributes.preview) {
    VESSRestActivity()
} contentStates: {
    RestActivityAttributes.ContentState.resting
    RestActivityAttributes.ContentState.over
    RestActivityAttributes.ContentState.allDone
}

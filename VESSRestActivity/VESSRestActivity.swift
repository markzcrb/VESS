import ActivityKit
import SwiftUI
import WidgetKit

/// The strength session's rest (W02) on the Lock Screen and in the Dynamic
/// Island. The app sends finished strings (`RestActivityAttributes`); this
/// only lays them out and counts down by the system clock.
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
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Rest", comment: "Live Activity: the rest between strength sets.")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Palette.secondaryText)
                        RestCountdown(rest: rest)
                            .font(.title.weight(.bold))
                    }
                    .padding(.leading, Metrics.expandedInset)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    RestRing(rest: rest)
                        .frame(width: Metrics.expandedRing, height: Metrics.expandedRing)
                        .padding(.trailing, Metrics.expandedInset)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: context.state.exerciseName)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Palette.text)
                        if let nextSet = context.state.nextSet {
                            Text(verbatim: nextSet)
                                .font(.subheadline)
                                .foregroundStyle(Palette.secondaryText)
                        }
                    }
                    .lineLimit(1)
                    .monospacedDigit()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Metrics.expandedInset)
                }
            } compactLeading: {
                RestRing(rest: rest)
                    .frame(width: Metrics.compactRing, height: Metrics.compactRing)
            } compactTrailing: {
                RestCountdown(rest: rest, isCompact: true)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Palette.accent)
                    .frame(width: Metrics.compactCountdown)
            } minimal: {
                RestRing(rest: rest)
                    .frame(width: Metrics.compactRing, height: Metrics.compactRing)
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
}

private struct RestLockScreenView: View {
    let context: ActivityViewContext<RestActivityAttributes>

    var body: some View {
        let rest = RestPhase(context: context)
        HStack(alignment: .center, spacing: Metrics.lockSpacing) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: context.state.exerciseName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.secondaryText)
                    .lineLimit(1)
                RestCountdown(rest: rest)
                    .font(.system(.largeTitle, weight: .bold))
                    .foregroundStyle(Palette.text)
                if let nextSetFull = context.state.nextSetFull {
                    Text(verbatim: nextSetFull)
                        .font(.subheadline)
                        .foregroundStyle(Palette.secondaryText)
                        .monospacedDigit()
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            RestRing(rest: rest)
                .frame(width: Metrics.lockRing, height: Metrics.lockRing)
        }
        .padding(Metrics.lockPadding)
    }
}

/// "1:12" counting down, or "Rest is over".
private struct RestCountdown: View {
    let rest: RestPhase
    var isCompact = false

    var body: some View {
        switch rest {
        case .running(let interval):
            Text(timerInterval: interval, countsDown: true, showsHours: false)
                .monospacedDigit()
                .multilineTextAlignment(isCompact ? .trailing : .leading)
        case .over:
            if isCompact {
                Image(systemName: "checkmark")
                    .accessibilityLabel(Text("Rest is over", comment: "Live Activity: the rest between strength sets has ended."))
            } else {
                Text("Rest is over", comment: "Live Activity: the rest between strength sets has ended.")
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
    }
}

/// The share of the rest still to go, in the accent; an empty track once over.
private struct RestRing: View {
    let rest: RestPhase

    var body: some View {
        Group {
            switch rest {
            case .running(let interval):
                ProgressView(timerInterval: interval, countsDown: true) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
            case .over:
                ProgressView(value: 0)
            }
        }
        .progressViewStyle(.circular)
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
    static let lockSpacing: CGFloat = 16
    static let lockRing: CGFloat = 52
    static let expandedRing: CGFloat = 44
    static let expandedInset: CGFloat = 4
    static let compactRing: CGFloat = 20
    /// Fits "0:00" at the compact font; the timer text otherwise claims more.
    static let compactCountdown: CGFloat = 44
}

#Preview("Lock Screen", as: .content, using: RestActivityAttributes(sessionTitle: "Upper body")) {
    VESSRestActivity()
} contentStates: {
    RestActivityAttributes.ContentState(restStartedAt: .now.addingTimeInterval(-48), restEndsAt: .now.addingTimeInterval(72),
                                        exerciseName: "Bench press", nextSet: "Set 3 · 72.5 kg × 8",
                                        nextSetFull: "Next: Bench press · set 3 · 72.5 kg × 8")
    RestActivityAttributes.ContentState(restStartedAt: nil, restEndsAt: nil,
                                        exerciseName: "Bench press", nextSet: "Set 3 · 72.5 kg × 8",
                                        nextSetFull: "Next: Bench press · set 3 · 72.5 kg × 8")
}

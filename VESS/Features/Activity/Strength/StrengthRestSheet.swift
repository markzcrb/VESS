import SwiftUI

/// W02: the rest after a checked set, opened from W01's rest bar. The time
/// left in a ring, −15 s, +15 s and Skip, and the set that comes next.
/// Closes itself once the rest is over, skipped or gone.
struct StrengthRestSheet: View {
    let display: StrengthDisplay

    @Environment(StrengthSessionEngine.self) private var engine
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The content's height, so the sheet fits it.
    @State private var contentHeight: CGFloat = 520

    var body: some View {
        ScrollView {
            VStack(spacing: VESSSpacing.xl) {
                Text("Rest")
                    .vessTextStyle(.titleL)
                    .foregroundStyle(VESSColor.text)
                    .accessibilityAddTraits(.isHeader)
                if let rest = engine.rest {
                    TimelineView(.periodic(from: AppClock.now, by: 1)) { _ in
                        ring(rest, now: AppClock.now)
                    }
                }
                buttons
                VStack(spacing: VESSSpacing.lg) {
                    if let next = engine.nextSet {
                        Text(verbatim: display.nextSetFull(next.set, in: next.exercise))
                            .vessTextStyle(.bodyM)
                            .foregroundStyle(VESSColor.secondaryText)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text("The timer keeps running on the Lock Screen and in the Dynamic Island, with a gentle haptic at the end.")
                        .vessTextStyle(.bodyS)
                        .foregroundStyle(VESSColor.tertiaryText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, VESSSpacing.screenInset)
            .padding(.top, VESSSpacing.xl)
            .padding(.bottom, VESSSpacing.xxl)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .accessibilityIdentifier("strength.restSheet")
        // Skipped, un-checked or replaced: nothing left to show.
        .onChange(of: engine.rest == nil, initial: true) { _, isGone in
            if isGone { dismiss() }
        }
        // Over: the sheet goes at zero, whoever clears the rest.
        .task(id: engine.restEndsAt) {
            guard let endsAt = engine.restEndsAt else { return }
            let left = endsAt.timeIntervalSince(AppClock.now)
            if left > 0 {
                do { try await Task.sleep(for: .seconds(left)) } catch { return }
            }
            dismiss()
        }
        .presentationDetents(dynamicTypeSize.isAccessibilitySize ? [.large] : [.height(contentHeight)])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(VESSRadius.sheet)
        .presentationBackground(VESSColor.card)
    }

    // MARK: Ring

    private func ring(_ rest: RestTimer, now: Date) -> some View {
        let left = rest.remaining(at: now).rounded(.up)
        // Animated, the arc glides to where it will be at the next tick.
        let progress = reduceMotion ? rest.fractionLeft(at: now) : rest.fractionLeft(at: now.addingTimeInterval(1))
        return ZStack {
            VESSRingShape(progress: progress, tint: VESSColor.accent,
                          lineWidth: VESSRing.lineWidth(diameter: VESSSize.restRing))
                .animation(reduceMotion ? nil : .linear(duration: 1), value: progress)
            VStack(spacing: VESSSpacing.xxs) {
                Text(verbatim: StrengthDisplay.clock(left))
                    .vessTextStyle(.displayTimer)
                    .foregroundStyle(VESSColor.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text("Left", comment: "W02: under the rest's time left, as tracked caps.")
                    .vessTextStyle(.labelCaps)
                    .foregroundStyle(VESSColor.text)
                Text("of \(StrengthDisplay.clock(rest.duration))", comment: "W02: the rest's whole length under the time left, such as of 2:00.")
                    .vessTextStyle(.caption)
                    .foregroundStyle(VESSColor.secondaryText)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, VESSSpacing.xl)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
        .frame(width: VESSSize.restRing, height: VESSSize.restRing)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Rest"))
        .accessibilityValue(Text("\(StrengthDisplay.spoken(left)) left of \(StrengthDisplay.spoken(rest.duration))",
                                 comment: "VoiceOver, the W02 ring: 1 minute, 12 seconds left of 2 minutes."))
        .accessibilityAddTraits(.updatesFrequently)
    }

    // MARK: Buttons

    private var buttons: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: VESSSpacing.sm))
            : AnyLayout(HStackLayout(spacing: VESSSpacing.sm))
        return layout {
            Button {
                engine.adjustRest(by: -RestTimer.step)
            } label: {
                Text("−15 s", comment: "W02: takes 15 seconds off the rest.")
                    .monospacedDigit()
            }
            .buttonStyle(.vessSecondary)
            .accessibilityLabel(Text("15 seconds less"))
            .accessibilityIdentifier("strength.rest.minus")

            Button {
                engine.adjustRest(by: RestTimer.step)
            } label: {
                Text("+15 s", comment: "W02: adds 15 seconds to the rest.")
                    .monospacedDigit()
            }
            .buttonStyle(.vessSecondary)
            .accessibilityLabel(Text("15 seconds more"))
            .accessibilityIdentifier("strength.rest.plus")

            Button {
                engine.skipRest()
            } label: {
                Text("Skip", comment: "W02: ends the rest now.")
            }
            .buttonStyle(.vessPrimary)
            .accessibilityLabel(Text("Skip rest"))
            .accessibilityIdentifier("strength.rest.skip")
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }
}

/// The rest in W01's docked bar: a small ring and the countdown, which opens
/// W02, then −15 s, +15 s and Skip. Only the countdown ticks each second
/// (its own timeline); the layout and the buttons stay put.
struct StrengthRestBar: View {
    let rest: RestTimer
    let onExpand: () -> Void

    @Environment(StrengthSessionEngine.self) private var engine
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let isStacked = dynamicTypeSize.isAccessibilitySize
        Group {
            if isStacked {
                VStack(alignment: .leading, spacing: VESSSpacing.xs) {
                    countdown(showsRing: true)
                    controls
                }
            } else {
                // The countdown never truncates: without room, the small ring goes first.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: VESSSpacing.sm) {
                        countdown(showsRing: true)
                        Spacer(minLength: 0)
                        controls
                    }
                    HStack(spacing: VESSSpacing.sm) {
                        countdown(showsRing: false)
                        Spacer(minLength: 0)
                        controls
                    }
                }
            }
        }
    }

    private func countdown(showsRing: Bool) -> some View {
        TimelineView(.periodic(from: AppClock.now, by: 1)) { _ in
            countdown(showsRing: showsRing, now: AppClock.now)
        }
    }

    private func countdown(showsRing: Bool, now: Date) -> some View {
        let left = rest.remaining(at: now).rounded(.up)
        // Animated, the arc glides to where it will be at the next tick.
        let progress = reduceMotion ? rest.fractionLeft(at: now) : rest.fractionLeft(at: now.addingTimeInterval(1))
        return Button(action: onExpand) {
            HStack(spacing: VESSSpacing.sm) {
                if showsRing {
                    VESSRingShape(progress: progress, tint: VESSColor.accent,
                                  lineWidth: VESSRing.lineWidth(diameter: VESSDock.ring, innerRadiusRatio: VESSDock.ringInnerRadiusRatio))
                        .animation(reduceMotion ? nil : .linear(duration: 1), value: progress)
                        .frame(width: VESSDock.ring, height: VESSDock.ring)
                }
                Text(verbatim: StrengthDisplay.clock(left))
                    .vessTextStyle(.timerBar)
                    .foregroundStyle(VESSColor.text)
                    .lineLimit(1)
                    .fixedSize()
                    .vessNumericText(value: left)
            }
            .frame(minHeight: VESSHitTarget.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Rest"))
        .accessibilityValue(Text("\(StrengthDisplay.spoken(left)) left", comment: "VoiceOver, W01's rest bar: 1 minute, 43 seconds left."))
        .accessibilityHint(Text("Opens the rest timer."))
        .accessibilityAddTraits([.isButton, .updatesFrequently])
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: engine.adjustRest(by: RestTimer.step)
            case .decrement: engine.adjustRest(by: -RestTimer.step)
            @unknown default: break
            }
        }
        .accessibilityIdentifier("strength.rest")
    }

    private var controls: some View {
        HStack(spacing: VESSSpacing.xs) {
            // Text, as in the full rest timer (W02).
            Button {
                engine.adjustRest(by: -RestTimer.step)
            } label: {
                Text("−15 s", comment: "W02: takes 15 seconds off the rest.")
                    .monospacedDigit()
            }
            .buttonStyle(.vessQuick)
            .lineLimit(1)
            .fixedSize()
            .accessibilityLabel(Text("15 seconds less"))
            .accessibilityIdentifier("strength.rest.minus")
            Button {
                engine.adjustRest(by: RestTimer.step)
            } label: {
                Text("+15 s", comment: "W02: adds 15 seconds to the rest.")
                    .monospacedDigit()
            }
            .buttonStyle(.vessQuick)
            .lineLimit(1)
            .fixedSize()
            .accessibilityLabel(Text("15 seconds more"))
            .accessibilityIdentifier("strength.rest.plus")
            Button {
                engine.skipRest()
            } label: {
                Text("Skip", comment: "W02: ends the rest now.")
            }
            .buttonStyle(.vessQuick)
            .lineLimit(1)
            .fixedSize()
            .accessibilityLabel(Text("Skip rest"))
            .accessibilityIdentifier("strength.rest.skip")
        }
    }
}

#if DEBUG
#Preview("W02") {
    let store = LocalStore.preview()
    let engine = StrengthSessionEngine(store: store)
    Color.clear
        .sheet(isPresented: .constant(true)) {
            StrengthRestSheet(display: StrengthDisplay(unit: nil))
        }
        .environment(engine)
        .previewEnvironment(store)
        .onAppear {
            engine.start(title: "Upper body")
            if let bench = ExerciseLibrary.exercise(id: "bench-press") {
                engine.addExercise(bench, targetSets: 3, restSeconds: 120)
            }
            if let exercise = engine.session?.exercises.first {
                for set in exercise.sets.prefix(2) {
                    engine.setWeight(72.5, setID: set.id, exerciseID: exercise.id)
                    engine.setReps(8, setID: set.id, exerciseID: exercise.id)
                }
                engine.setWeight(72.5, setID: exercise.sets[2].id, exerciseID: exercise.id)
                engine.setReps(8, setID: exercise.sets[2].id, exerciseID: exercise.id)
                engine.toggleDone(setID: exercise.sets[0].id, exerciseID: exercise.id)
                engine.toggleDone(setID: exercise.sets[1].id, exerciseID: exercise.id)
            }
        }
        .preferredColorScheme(.dark)
}
#endif

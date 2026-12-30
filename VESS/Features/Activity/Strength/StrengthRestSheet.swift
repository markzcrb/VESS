import SwiftUI

/// W02: the rest after a checked set, opened from W01's rest bar. The time
/// left in a ring, −15 s, +15 s and Skip, and the set that comes next.
/// Closes itself once the rest is over (after a short fill of the ring),
/// skipped or gone.
///
/// The ring drains frame by frame from the rest's end date (read only);
/// −15 s and +15 s ease it to its new length. In the last 10 s it pulses
/// once a second, with a light tick on each of the last 3 (the zero haptic
/// stays the app root's). Reduce Motion: the ring moves once a second, no
/// easing, pulse or bounce; the ticks stay.
struct StrengthRestSheet: View {
    let display: StrengthDisplay

    /// Set once W02 has been opened: the Lock Screen note shows only then.
    static let lockScreenNoteSeenKey = "strength.rest.lockScreenNoteSeen"

    @Environment(StrengthSessionEngine.self) private var engine
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The content's height, so the sheet fits it.
    @State private var contentHeight: CGFloat = 0
    /// The rest on screen: kept once the engine clears it at zero, for the
    /// completion fill.
    @State private var shownRest: RestTimer?
    /// −15 s or +15 s just now: the ring's share it still has to ease
    /// through, and when (real time, so it eases under the demo clock too).
    @State private var adjustment: (offset: Double, at: Date)?
    @State private var isComplete = false
    /// The next set's line, kept from while the rest ran: at zero the
    /// engine's next set no longer knows which exercise rested.
    @State private var nextLine: String?
    @AppStorage(Self.lockScreenNoteSeenKey) private var lockScreenNoteSeen = false
    /// Read once, so the note stays for the whole first visit.
    @State private var showsLockScreenNote = !UserDefaults.standard.bool(forKey: Self.lockScreenNoteSeenKey)

    var body: some View {
        ScrollView {
            VStack(spacing: VESSSpacing.xl) {
                Text("Rest")
                    .vessTextStyle(.titleL)
                    .foregroundStyle(VESSColor.text)
                    .accessibilityAddTraits(.isHeader)
                if let rest = engine.rest ?? shownRest {
                    // A capped frame rate (smooth for a slow drain, kinder to
                    // the battery than 120 Hz), or once a second with Reduce Motion.
                    TimelineView(.animation(minimumInterval: reduceMotion ? 1 : VESSMotion.restFrameInterval)) { context in
                        ring(rest, now: AppClock.now, frame: context.date)
                    }
                }
                buttons
                VStack(spacing: VESSSpacing.lg) {
                    if let nextLine {
                        Text(verbatim: nextLine)
                            .vessTextStyle(.bodyM)
                            .foregroundStyle(VESSColor.secondaryText)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if showsLockScreenNote {
                        Text("The timer keeps running on the Lock Screen and in the Dynamic Island, with a gentle haptic at the end.")
                            .vessTextStyle(.bodyS)
                            .foregroundStyle(VESSColor.tertiaryText)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.horizontal, VESSSpacing.screenInset)
            .padding(.top, VESSSpacing.xl)
            .padding(.bottom, VESSSpacing.xxl)
            .vessMeasuresFloatingSheet($contentHeight)
        }
        .scrollBounceBehavior(.basedOnSize)
        .vessFloatingSheetBackground(dense: true)
        .accessibilityIdentifier("strength.restSheet")
        .onAppear { lockScreenNoteSeen = true }
        .onChange(of: engine.rest, initial: true) { old, new in
            if let new {
                // −15 s or +15 s on the same rest: ease from where the ring was.
                if let old, old.setID == new.setID, old.endsAt != new.endsAt, !reduceMotion {
                    let now = AppClock.now
                    let carried = adjustment.map { $0.offset * Self.remainingEase(since: $0.at, now: .now) } ?? 0
                    adjustment = (old.fractionLeft(at: now) + carried - new.fractionLeft(at: now), .now)
                }
                // A new rest during the completion hold starts over.
                if new.setID != shownRest?.setID { isComplete = false }
                shownRest = new
                nextLine = engine.nextSet.map { display.nextSetFull($0.set, in: $0.exercise) }
            } else if let shownRest, shownRest.isOver(at: AppClock.now) {
                complete()
            } else {
                // Skipped, un-checked or replaced: nothing left to show.
                dismiss()
            }
        }
        // Over: the sheet goes at zero, whoever clears the rest.
        .task(id: engine.restEndsAt) {
            guard let endsAt = engine.restEndsAt else { return }
            let left = endsAt.timeIntervalSince(AppClock.now)
            if left > 0 {
                do { try await Task.sleep(for: .seconds(left)) } catch { return }
            }
            complete()
        }
        // The hold after the fill; cancelled with the view or a new rest.
        .task(id: isComplete) {
            guard isComplete else { return }
            do { try await Task.sleep(for: VESSMotion.restCompleteHold) } catch { return }
            dismiss()
        }
        .vessFloatingSheet("strength.rest", contentHeight: contentHeight)
    }

    /// The ring fills and settles, then the sheet goes (see the hold task).
    private func complete() {
        guard !isComplete else { return }
        withAnimation(reduceMotion ? VESSMotion.reducedCrossfade : VESSMotion.fade) { isComplete = true }
    }

    /// The share of an adjustment's easing still to go: 1 at `at`, 0 after
    /// `restAdjustDuration`, on an ease-out curve.
    private static func remainingEase(since at: Date, now: Date) -> Double {
        let t = min(max(now.timeIntervalSince(at) / VESSMotion.restAdjustDuration, 0), 1)
        return pow(1 - t, 3)
    }

    // MARK: Ring

    /// Each of the last 10 s: a swell to `restPulseScale` and back, at the
    /// start of the second. Computed per frame, so it follows the clock.
    private func pulseScale(remaining: TimeInterval, left: TimeInterval) -> CGFloat {
        guard !reduceMotion, !isComplete, left > 0, left <= VESSMotion.restPulseSeconds else { return 1 }
        let intoSecond = min(max(left - remaining, 0), 1)
        let swell = intoSecond < 0.6 ? sin(.pi * intoSecond / 0.6) : 0
        return 1 + (VESSMotion.restPulseScale - 1) * swell
    }

    private func ring(_ rest: RestTimer, now: Date, frame: Date) -> some View {
        let left = isComplete ? 0 : rest.remaining(at: now).rounded(.up)
        let eased = adjustment.map { $0.offset * Self.remainingEase(since: $0.at, now: frame) } ?? 0
        let progress = isComplete ? 0 : rest.fractionLeft(at: now) + eased
        let scale = pulseScale(remaining: rest.remaining(at: now), left: left)
        return ringFace(rest, left: left, progress: progress)
            .frame(width: VESSSize.restRing, height: VESSSize.restRing)
            .scaleEffect(scale)
            .modifier(RestCompleteBounce(isComplete: isComplete, peak: reduceMotion ? 1 : VESSMotion.restCompleteScale))
            // A light tick on each of the last 3 s, counting down only.
            .vessHaptic(.threshold, trigger: left) { old, new in
                new < old && new >= 1 && new <= 3
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Rest"))
            .accessibilityValue(Text("\(StrengthDisplay.spoken(left)) left of \(StrengthDisplay.spoken(rest.duration))",
                                     comment: "VoiceOver, the W02 ring: 1 minute, 12 seconds left of 2 minutes."))
            .accessibilityAddTraits(.updatesFrequently)
    }

    private func ringFace(_ rest: RestTimer, left: TimeInterval, progress: Double) -> some View {
        let lineWidth = VESSRing.lineWidth(diameter: VESSSize.restRing)
        return ZStack {
            // Drawn per frame from the end date, never interpolated by SwiftUI.
            VESSRingShape(progress: progress, tint: VESSColor.accent, lineWidth: lineWidth)
                .transaction { $0.animation = nil }
            VESSRingShape(progress: 1, tint: VESSColor.accent, lineWidth: lineWidth, showsTrack: false)
                .opacity(isComplete ? 1 : 0)
            VStack(spacing: VESSSpacing.xxs) {
                Text(verbatim: StrengthDisplay.clock(left))
                    .vessTextStyle(.displayTimer)
                    .foregroundStyle(VESSColor.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .vessNumericText(value: left)
                Text("Left", comment: "W02: under the rest's time left, as tracked caps.")
                    .vessTextStyle(.labelCaps)
                    .foregroundStyle(VESSColor.text)
                Text("of \(StrengthDisplay.clock(rest.duration))", comment: "W02: the rest's whole length under the time left, such as of 2:00.")
                    .vessTextStyle(.caption)
                    .foregroundStyle(VESSColor.secondaryText)
                    .vessNumericText(value: rest.duration)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, VESSSpacing.xl)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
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
            .buttonStyle(.vessGlass)
            .accessibilityLabel(Text("15 seconds less"))
            .accessibilityIdentifier("strength.rest.minus")

            Button {
                engine.adjustRest(by: RestTimer.step)
            } label: {
                Text("+15 s", comment: "W02: adds 15 seconds to the rest.")
                    .monospacedDigit()
            }
            .buttonStyle(.vessGlass)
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
        // Over: nothing left to adjust or skip during the fill.
        .disabled(isComplete)
    }
}

/// W02's ring at zero: a bounce to `peak` and back (`peak` 1: none).
private struct RestCompleteBounce: ViewModifier {
    let isComplete: Bool
    let peak: CGFloat

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: CGFloat(1), trigger: isComplete) { view, scale in
            view.scaleEffect(scale)
        } keyframes: { _ in
            KeyframeTrack(\CGFloat.self) {
                SpringKeyframe(peak, duration: 0.2)
                SpringKeyframe(1, duration: 0.4, spring: .bouncy)
            }
        }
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
        // Set per tick, never interpolated: the ring redraws once a second.
        let progress = rest.fractionLeft(at: now)
        return Button(action: onExpand) {
            HStack(spacing: VESSSpacing.sm) {
                if showsRing {
                    VESSRingShape(progress: progress, tint: VESSColor.accent,
                                  lineWidth: VESSRing.lineWidth(diameter: VESSDock.ring, innerRadiusRatio: VESSDock.ringInnerRadiusRatio))
                        .transaction { $0.animation = nil }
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

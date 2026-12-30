import OSLog
import SwiftUI

/// One action behind a swiped row: a round button with a symbol and a short
/// label under it.
struct VESSSwipeAction: Identifiable {
    enum Role {
        /// Deletes something: `criticalFill`.
        case destructive
        /// Anything else ("Remove" from Favourites deletes nothing): `actionFill`.
        case neutral
    }

    /// The row's VoiceOver action, and the label under the button unless
    /// `caption` is set.
    let title: LocalizedStringResource
    /// A shorter label under the button, when `title` doesn't fit the
    /// button's width ("Last glass" for "Delete last glass").
    var caption: LocalizedStringResource?
    let systemImage: String
    var role: Role = .neutral
    /// The row goes away when this runs (Delete, Remove): the row collapses
    /// first, and as the trailing action a full swipe runs it.
    var removesRow = false
    let action: () -> Void

    var id: String { title.key }

    /// Delete, in red, with a full swipe.
    static func delete(_ title: LocalizedStringResource = "Delete", action: @escaping () -> Void) -> Self {
        Self(title: title, systemImage: "trash", role: .destructive, removesRow: true, action: action)
    }
}

/// Swipe a row left to reveal up to three round actions, for rows in a
/// hairline list (not a `List`), as in iOS 26 Notes. It draws the same on
/// iOS 18, 26 and 27: no `.swipeActions`, nothing version-dependent.
///
/// - The buttons follow the finger: each scales 0.5 → 1 and fades in over
///   the whole open width, the trailing one first. On release the row springs open or
///   closed.
/// - When the trailing action removes the row (Delete), a full swipe past
///   `VESSSwipeLayout.fullSwipeFraction` stretches it across the row with a
///   light haptic and a bounce of its symbol; on release the row slides out,
///   collapses to no height, and the action runs. No confirmation: callers
///   offer Undo (`FoodLogUndo.showDeleted`).
/// - Horizontal drags only, so the page still scrolls. Scrolling, or a tap
///   on the row or (inside `vessSwipeActionsGroup()`) anywhere else, closes
///   an open row; in a group only one row is open at a time.
/// - VoiceOver gets every action as a named action on the row; the revealed
///   buttons are hidden from it. Hints set by the caller stay.
/// - Reduce Motion: no springs and no scaling; the buttons only fade, the row
///   settles at once, and a full swipe fades the row out.
///
/// Tapping the row calls `onTap`. The row must not be a `Button`: a button
/// takes the touch before the drag can, so the swipe never starts. A tap
/// gesture fails as soon as the finger moves, and the drag runs alongside
/// the scroll view's own pan.
struct VESSSwipeActions<Content: View>: View {
    /// Painted only while the row is swiped, so the buttons stay behind it;
    /// at rest the row sits on the page's own background.
    var background: Color = VESSColor.background
    var onTap: (() -> Void)?
    /// Leading to trailing; at most three.
    let actions: [VESSSwipeAction]
    /// What VoiceOver's double-tap does, when it isn't `onTap` (a habit
    /// row ticks with its toggle, but a tap on the row does nothing).
    var accessibilityActivate: (() -> Void)?
    /// `false` for rows with several controls of their own (supplements):
    /// they stay separate for VoiceOver, and the caller puts the actions on
    /// one of them.
    var combinesForAccessibility = true
    /// `false` for rows too short for a label under the button (a set row in
    /// a card): the symbol alone, the action's title stays for VoiceOver.
    var showsCaptions = true
    @ViewBuilder let content: Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// On a card row the card slides with the row, clipped to its radius.
    @Environment(\.vessRowStyle) private var rowStyle
    @Environment(\.vessRowCardRadius) private var rowCardRadius
    @Environment(VESSSwipeGroup.self) private var group: VESSSwipeGroup?
    @ScaledMetric(relativeTo: .body) private var scaledDiameter = VESSSwipeLayout.buttonDiameter
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .caption2) private var scaledLabelLine = VESSSwipeLayout.labelLineHeight

    @State private var rowID = UUID()
    /// The row's offset, in an object so the body doesn't read it: only
    /// `SwipeOffsetReader` does, so a drag or spring frame re-renders the
    /// offset layer, not the row and its content.
    @State private var motion = SwipeOffset()
    private var offset: CGFloat {
        get { motion.x }
        nonmutating set { motion.x = newValue }
    }
    @State private var isOpen = false
    @State private var axis: Axis?
    @State private var isPastCommit = false
    @State private var committing: VESSSwipeAction.ID?
    @State private var isFaded = false
    @State private var isCollapsed = false
    /// A full swipe's slide off the screen: moves the row and its pill together.
    @State private var exit: CGFloat = 0
    @State private var size: CGSize = .zero
    /// Where the row is on screen, without re-rendering on every scroll.
    @State private var position = Position()

    var body: some View {
        SwipeOffsetReader(motion: motion) { x in
            let shownReveal = -x
            ZStack(alignment: .trailing) {
                // Always in the hierarchy, invisible at rest: nothing is
                // inserted on the drag's first frame.
                buttons(reveal: shownReveal)
                    .offset(x: exit)
                    .allowsHitTesting(shownReveal > 0 && committing == nil)
                    .accessibilityHidden(true)
                rowContent(reveal: shownReveal)
                    .contentShape(Rectangle())
                    .offset(x: x + exit)
                    .onTapGesture(perform: tapRow)
                    .simultaneousGesture(drag)
            }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { new in
            if committing == nil { size = new }
        }
        .onGeometryChange(for: CGPoint.self) { $0.frame(in: .global).origin } action: { origin in
            moved(to: origin)
        }
        .modifier(SwipeCollapse(progress: isCollapsed ? 1 : 0, height: size.height))
        .opacity(isFaded ? 0 : 1)
        // Vertically only: the row slides into the page margin, as a
        // full-width row would, instead of being cut at the text inset.
        .clipShape(VerticalClip())
        #if DEBUG
        .onAppear(perform: playDemoIfFirst)
        #endif
        .modifier(SwipeAccessibility(combines: combinesForAccessibility, activate: accessibilityActivate ?? onTap, actions: actions))
        // Gone for VoiceOver once committed: its actions rotor would run the
        // delete a second time while the row collapses.
        .accessibilityHidden(committing != nil)
        // Its group doesn't draw a card behind: the card moves with the row.
        .containerValue(\.vessDrawsOwnRowCard, rowStyle == .cards)
        // Put back in an animation (Undo): the delete in reverse.
        // Only a row an Undo brings back opens its height; other inserts
        // (a new log, a week change, a section appearing) just fade in.
        .transition(VESSSwipeRestore.isActive && !reduceMotion ? .vessSwipeRowOpen : .opacity)
    }

    /// The row as it slides: a card row with its own card, clipped to the
    /// card's radius; a hairline row on the page background while swiped,
    /// its corners rounding as it travels.
    @ViewBuilder private func rowContent(reveal: CGFloat) -> some View {
        if rowStyle == .cards {
            content
                .clipShape(RoundedRectangle(cornerRadius: rowCardRadius, style: .continuous))
                .vessRowCardBackground()
        } else {
            content
                .background(reveal > 0 ? background : .clear)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius(reveal: reveal), style: .continuous))
        }
    }

    // MARK: Buttons

    private func buttons(reveal: CGFloat) -> some View {
        SwipeButtons(
            reveal: reveal,
            revealWidth: revealWidth,
            actions: actions,
            diameter: diameter,
            showsCaptions: captionsShown,
            pill: committing ?? fullSwipeAction?.id,
            arm: isPastCommit || committing != nil ? 1 : 0,
            reduceMotion: reduceMotion,
            armed: isPastCommit,
            tap: tap
        )
    }

    // MARK: Geometry

    private var reveal: CGFloat { -offset }

    /// The buttons fit the row: never more than the scaled 52 pt, and smaller
    /// in a short row, leaving room for the label.
    private var diameter: CGFloat {
        let label = captionsShown ? scaledLabelLine + VESSSwipeLayout.labelGap : 0
        let room = size.height - label - 2 * VESSSwipeLayout.verticalInset
        return min(scaledDiameter, max(VESSSwipeLayout.minimumButtonDiameter, room))
    }

    /// At accessibility sizes the captions go; VoiceOver has the titles.
    private var captionsShown: Bool { showsCaptions && !dynamicTypeSize.isAccessibilitySize }

    private var revealWidth: CGFloat {
        let count = CGFloat(actions.count)
        return 2 * VESSSwipeLayout.edgeInset + count * diameter + max(0, count - 1) * VESSSwipeLayout.buttonSpacing
    }

    /// The trailing action, when it removes the row.
    private var fullSwipeAction: VESSSwipeAction? {
        actions.last.flatMap { $0.removesRow ? $0 : nil }
    }

    private var commitDistance: CGFloat {
        max(size.width * VESSSwipeLayout.fullSwipeFraction, revealWidth + VESSSwipeLayout.fullSwipeMinimumExtra)
    }

    private func cornerRadius(reveal: CGFloat) -> CGFloat {
        VESSSwipeLayout.rowCornerRadius * min(1, reveal / VESSSwipeLayout.cornerRampDistance)
    }

    // MARK: Gestures

    private var drag: some Gesture {
        DragGesture(minimumDistance: VESSSwipeLayout.minimumDragDistance)
            .onChanged { value in
                #if DEBUG
                SwipeTrace.changed(value.translation.width, at: value.time)
                #endif
                gestureChanged(value.translation)
            }
            .onEnded { value in
                gestureEnded(predictedWidth: value.predictedEndTranslation.width, velocity: value.velocity.width)
            }
    }

    /// Gesture updates don't arrive in step with the display (touches at
    /// 120 Hz, frames at 60, or each a little late): applied as they come,
    /// some frames moved the row twice as far as the next. The first one
    /// (which decides the axis) applies at once; after that the latest
    /// one applies once per display frame, so the row moves with the
    /// finger evenly, frame by frame.
    private func gestureChanged(_ translation: CGSize) {
        guard axis != nil else {
            dragChanged(translation)
            return
        }
        guard axis == .horizontal, committing == nil else { return }
        #if DEBUG
        // `-swipeTraceDirect`: as before, each update applied as it comes.
        if SwipeTrace.isDirect {
            dragChanged(translation)
            return
        }
        #endif
        position.latest = translation
        position.frames.start { [self] in
            guard let latest = position.latest else { return false }
            position.latest = nil
            dragChanged(latest)
            return true
        }
    }

    private func gestureEnded(predictedWidth: CGFloat, velocity: CGFloat) {
        position.frames.stop()
        if let latest = position.latest {
            position.latest = nil
            dragChanged(latest)
        }
        dragEnded(predictedWidth: predictedWidth, velocity: velocity)
    }

    private func dragChanged(_ translation: CGSize) {
        guard committing == nil else { return }
        if axis == nil {
            axis = abs(translation.width) > abs(translation.height) ? .horizontal : .vertical
            guard axis == .horizontal else { return }
            // The gesture starts `minimumDragDistance` in: the row moves from
            // where it is, not with a jump.
            position.activation = translation.width
            position.haptic.prepare()
            // Only if another row is open (it closes now); this one joins
            // the group when it settles open, so the first frame changes
            // nothing else on screen.
            if let group, group.openRow != nil, group.openRow != rowID { group.opening(rowID, close: closeFromGroup) }
        }
        guard axis == .horizontal else { return }
        let start: CGFloat = isOpen ? -revealWidth : 0
        var x = min(0, start + translation.width - position.activation)
        if fullSwipeAction == nil, x < -revealWidth {
            x = -revealWidth + (x + revealWidth) * VESSSwipeLayout.rubberBand
        }
        // Straight from the finger: nothing may animate the offset here.
        var direct = Transaction()
        direct.disablesAnimations = true
        withTransaction(direct) { offset = max(x, -size.width) }
        #if DEBUG
        SwipeTrace.offset = offset
        #endif
        let past = fullSwipeAction != nil && reveal > commitDistance
        if past != isPastCommit {
            // Armed or not, on a spring (the button morphs, its symbol moves
            // to the pill's leading edge, the caption fades); the pill's width
            // keeps following the finger meanwhile.
            withAnimation(reduceMotion ? VESSMotion.swipeReduced : VESSMotion.swipeArm) { isPastCommit = past }
            if past { position.haptic.play() }
        }
    }

    private func dragEnded(predictedWidth: CGFloat, velocity: CGFloat) {
        #if DEBUG
        SwipeDemo.mark("release")
        #endif
        defer { axis = nil }
        guard committing == nil, axis == .horizontal else { return }
        if isPastCommit, let action = fullSwipeAction {
            commit(action)
            return
        }
        let start: CGFloat = isOpen ? -revealWidth : 0
        settle(open: start + predictedWidth - position.activation < -revealWidth / 2, velocity: velocity)
    }

    private func tapRow() {
        #if DEBUG
        SwipeDemo.mark("tap")
        #endif
        if isOpen || offset != 0 {
            close()
        } else if let group, group.openRow != nil {
            // Another row is open: this tap only closes it.
            group.closeAll()
        } else {
            onTap?()
        }
    }

    private func tap(_ action: VESSSwipeAction) {
        if action.removesRow {
            commit(action)
        } else {
            close()
            // A delete that keeps the row ("Delete last glass"): what it
            // changes counts down in one animation with the list.
            withAnimation(action.role == .destructive && !reduceMotion ? VESSMotion.swipeCollapse : nil) {
                action.action()
            }
        }
    }

    /// A scroll (or anything else that moves the row) closes it.
    private func moved(to origin: CGPoint) {
        let y = origin.y
        position.x = origin.x
        defer { position.y = y }
        guard isOpen, axis == nil, committing == nil, let openY = position.openY else { return }
        if abs(y - openY) > VESSSwipeLayout.scrollCloseDistance { close() }
    }

    // MARK: States

    /// Springs open or closed from where the row is, carrying on at the
    /// finger's `velocity` (pt/s) rather than starting from rest.
    private func settle(open: Bool, velocity: CGFloat = 0) {
        let target = open ? -revealWidth : 0
        let distance = target - offset
        // The spring's initial velocity is relative to the distance left.
        // Only towards the target, and capped: a row released past the
        // open position while still moving out doesn't carry on further,
        // and a flick that ends close to the target doesn't overshoot it.
        let relative = abs(distance) < 1 ? 0 : min(max(velocity / distance, 0), VESSMotion.swipeMaximumSnapVelocity)
        withAnimation(reduceMotion ? nil : VESSMotion.swipeSnap(initialVelocity: relative)) {
            isOpen = open
            offset = target
            isPastCommit = false
        }
        if open {
            position.openY = position.y
            group?.opening(rowID, close: closeFromGroup)
        } else {
            position.openY = nil
            group?.closed(rowID)
        }
    }

    private func close() { settle(open: false) }

    /// Another row opened, or a tap elsewhere closed them all. Called by
    /// the group rather than observed: every row observing the open row
    /// re-rendered the whole list on each open and close.
    private func closeFromGroup() {
        if isOpen || offset != 0, axis == nil, committing == nil { close() }
    }

    /// Slides the row and its pill off the screen and, before that ends,
    /// collapses its height so the rows below move up: view state only,
    /// nothing is written yet. Once the collapse has finished, the action
    /// runs (the store delete, the Undo toast) in the collapse's curve, so
    /// the numbers it changes count down. Reduce Motion: the row fades, then
    /// the action runs. Runs the action exactly once
    /// (`VESSSwipePendingActions`), also if the app leaves the foreground
    /// or the row goes away first.
    private func commit(_ action: VESSSwipeAction) {
        guard committing == nil else { return }
        #if DEBUG
        SwipeDemo.mark("commit")
        #endif
        // From a tap on an open row: the other buttons make way on the arm spring.
        withAnimation(reduceMotion ? nil : VESSMotion.swipeArm) { committing = action.id }
        position.openY = nil
        group?.closed(rowID)
        let pending = VESSSwipePendingActions.shared.add(action.action)
        if reduceMotion {
            withAnimation(VESSMotion.swipeReduced) {
                isFaded = true
            } completion: {
                isCollapsed = true
                finish(pending)
            }
            return
        }
        withAnimation(VESSMotion.swipeExit) {
            // Past the screen's leading edge, from wherever the row sits.
            exit = -(position.x + size.width)
        }
        withAnimation(VESSMotion.swipeCollapse.delay(VESSMotion.swipeExitDuration - VESSMotion.swipeCollapseOverlap)) {
            isCollapsed = true
        } completion: {
            finish(pending)
        }
    }

    /// Runs the committed action, unless it already ran. The row goes with
    /// its data; if it stays (the action failed), it comes back on the next
    /// turn, once the action's own changes are on screen.
    private func finish(_ pending: VESSSwipePendingActions.ID) {
        #if DEBUG
        SwipeDemo.mark("action")
        #endif
        withAnimation(reduceMotion ? nil : VESSMotion.swipeCollapse) {
            VESSSwipePendingActions.shared.run(pending)
        }
        Task { reset() }
    }

    /// The row is usually gone by now. If it stays (the action failed), it
    /// comes back closed, at rest, without animation.
    private func reset() {
        var instant = Transaction()
        instant.disablesAnimations = true
        withTransaction(instant) {
            committing = nil
            isFaded = false
            isCollapsed = false
            isPastCommit = false
            isOpen = false
            offset = 0
            exit = 0
        }
    }

    #if DEBUG
    /// `-swipeDemo`, for the clip: the first row on screen plays a slow
    /// partial swipe released with some speed, a tap that closes it, then a
    /// full swipe that arms, disarms, arms again and deletes, through the
    /// same code as a finger (the toast then undoes itself,
    /// `FoodUndoToastModifier`). `-swipeDemo food` plays it on the
    /// Nutrition diary instead of Hydration.
    private func playDemoIfFirst() {
        // Food: a meal entry (tappable), not a drink group in the same diary.
        guard SwipeDemo.isOn, !SwipeDemo.claimed, !SwipeDemo.isFood || onTap != nil else { return }
        // Unstructured: the row goes away before the sequence ends.
        Task {
            var finger = SwipeDemo.Finger()
            // After the Add sheet's pre-warm (`RootTabView`, 4 s after
            // launch), which would land on the clip.
            await SwipeDemo.wait(5)
            // The first row that is well on screen by then plays it.
            guard !SwipeDemo.claimed, SwipeDemo.band.contains(position.y) else { return }
            SwipeDemo.claimed = true
            SwipeDemo.startFrameLog()
            SwipeTrace.beginIfNeeded()
            // Slow, then a quick flick past the open width (about
            // 800 pt/s, as a real quick swipe), released while moving.
            await drive(&finger, to: -revealWidth * 0.5, over: 0.7)
            await drive(&finger, to: -revealWidth * 1.5, over: 0.08, easing: false)
            demoEnded(finger)
            await SwipeDemo.wait(1.4)
            tapRow()
            await SwipeDemo.wait(1.2)
            finger = SwipeDemo.Finger()
            await drive(&finger, to: -size.width * 0.75, over: 0.9)
            await SwipeDemo.wait(0.3)
            await drive(&finger, to: -size.width * 0.45, over: 0.35)
            await SwipeDemo.wait(0.3)
            await drive(&finger, to: -size.width * 0.85, over: 0.4, easing: false)
            demoEnded(finger)
        }
    }

    /// The finger moving to `width` (the gesture's translation), one step
    /// per display frame. The gesture reports only once the finger is
    /// `minimumDragDistance` in, as a real one.
    private func drive(_ finger: inout SwipeDemo.Finger, to width: CGFloat, over seconds: Double, easing: Bool = true) async {
        let from = finger.translation
        var steps: [(CGFloat, CFTimeInterval)] = []
        // `-swipeTrace`: as a real finger on ProMotion, updates at 120 Hz
        // through the gesture's own path, not in step with the frames.
        let step: (Double, CFTimeInterval) -> Void = { t, time in
            // Ease in and out, or constant speed for a flick.
            let eased = easing ? t * t * (3 - 2 * t) : t
            let x = from + (width - from) * eased
            steps.append((x, time))
            if SwipeTrace.isOn { gestureChanged(CGSize(width: x, height: 0)) } else { dragChanged(CGSize(width: x, height: 0)) }
        }
        if SwipeTrace.isOn {
            await SwipeDemo.touches(over: seconds, step)
        } else {
            await SwipeDemo.frames(over: seconds, step)
        }
        for (x, time) in steps { finger.move(to: x, at: time) }
    }

    private func demoEnded(_ finger: SwipeDemo.Finger) {
        if SwipeTrace.isOn {
            gestureEnded(predictedWidth: finger.predicted, velocity: finger.velocity)
        } else {
            dragEnded(predictedWidth: finger.predicted, velocity: finger.velocity)
        }
    }
    #endif

    /// Not observed: updated on every scroll frame, and per drag.
    private final class Position {
        var y: CGFloat = 0
        var x: CGFloat = 0
        var openY: CGFloat?
        /// The translation when the drag activated.
        var activation: CGFloat = 0
        /// The newest gesture translation not yet applied.
        var latest: CGSize?
        let frames = SwipeFrameClock()
        let haptic = VESSThresholdHaptic()
    }
}

/// Calls `tick` once per display frame while a drag lasts (as fast as the
/// display goes), so the row moves once per frame.
/// Calls `tick` once per display frame while a drag lasts (as fast as the
/// display goes), so the row moves once per frame. Stops by itself a few
/// frames after `tick` last had something to do (a drag the scroll view
/// took over ends without `onEnded`), and when the drag ends.
@MainActor
private final class SwipeFrameClock: NSObject {
    private var link: CADisplayLink?
    /// Returns whether it applied anything.
    private var tick: (() -> Bool)?
    private var idleFrames = 0

    func start(_ tick: @escaping () -> Bool) {
        self.tick = tick
        idleFrames = 0
        guard link == nil else { return }
        let link = CADisplayLink(target: self, selector: #selector(frame))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    func stop() {
        link?.invalidate()
        link = nil
        tick = nil
    }

    @objc private func frame() {
        if tick?() == true {
            idleFrames = 0
        } else {
            idleFrames += 1
            if idleFrames >= 4 { stop() }
        }
    }
}

/// The buttons behind a swiped row, drawn from how far it is open. Animatable
/// over `reveal`, so while the row springs open or closed they follow it
/// frame by frame instead of animating to the end state on their own curve.
private struct SwipeButtons: View, Animatable {
    var reveal: CGFloat
    let revealWidth: CGFloat
    let actions: [VESSSwipeAction]
    let diameter: CGFloat
    let showsCaptions: Bool
    /// The action that becomes the pill on a full swipe (or a commit).
    let pill: VESSSwipeAction.ID?
    /// 1 when armed or committing: animated on its own (`ArmedSwipeButtons`).
    let arm: CGFloat
    let reduceMotion: Bool
    let armed: Bool
    let tap: (VESSSwipeAction) -> Void

    var animatableData: CGFloat {
        get { reveal }
        set { reveal = newValue }
    }

    var body: some View {
        ArmedSwipeButtons(reveal: reveal, revealWidth: revealWidth, arm: arm, actions: actions, diameter: diameter, showsCaptions: showsCaptions, pill: pill,
                          reduceMotion: reduceMotion, armed: armed, tap: tap)
    }
}

/// Animatable over `arm` alone, a separate attribute from `reveal`: the arm
/// spring keeps running while the finger moves the row each frame.
private struct ArmedSwipeButtons: View, Animatable {
    let reveal: CGFloat
    let revealWidth: CGFloat
    var arm: CGFloat
    let actions: [VESSSwipeAction]
    let diameter: CGFloat
    let showsCaptions: Bool
    let pill: VESSSwipeAction.ID?
    let reduceMotion: Bool
    let armed: Bool
    let tap: (VESSSwipeAction) -> Void

    var animatableData: CGFloat {
        get { arm }
        set { arm = newValue }
    }

    var body: some View {
        HStack(spacing: VESSSwipeLayout.buttonSpacing) {
            ForEach(Array(actions.enumerated()), id: \.element.id) { index, action in
                let progress = progress(fromTrailing: actions.count - 1 - index)
                if action.id == pill {
                    button(action, progress: progress, arm: arm)
                } else {
                    // Make way for the pill.
                    button(action, progress: progress, arm: 0)
                        .frame(width: diameter * (1 - arm), alignment: .trailing)
                        .opacity(1 - arm)
                }
            }
        }
        .padding(.horizontal, VESSSwipeLayout.edgeInset)
    }

    /// From the row's open edge to the trailing inset, beside what's left
    /// of the other buttons.
    private var pillWidth: CGFloat {
        let others = CGFloat(max(0, actions.count - 1))
        let room = reveal - 2 * VESSSwipeLayout.edgeInset - others * (VESSSwipeLayout.buttonSpacing + diameter * (1 - arm))
        return max(diameter, room)
    }

    private func button(_ action: VESSSwipeAction, progress: CGFloat, arm: CGFloat) -> some View {
        let fill = action.role == .destructive ? VESSColor.criticalFill : VESSColor.actionFill
        // Reduce Motion: no morph; the circle and the pill cross-fade.
        let width = reduceMotion ? (arm > 0 ? pillWidth : diameter) : diameter + (pillWidth - diameter) * arm
        let scale = reduceMotion ? 1 : VESSSwipeLayout.scaleFrom + (1 - VESSSwipeLayout.scaleFrom) * max(progress, arm)
        // The caption follows once the circle is mostly there, and gives
        // way to the pill.
        let threshold = VESSMotion.swipeCaptionThreshold
        let caption = min(1, max(0, (progress - threshold) / (1 - threshold))) * (1 - arm)
        return Button { tap(action) } label: {
            VStack(alignment: .trailing, spacing: VESSSwipeLayout.labelGap) {
                ZStack(alignment: reduceMotion ? .trailing : .leading) {
                    if reduceMotion {
                        Capsule().fill(fill)
                            .frame(width: width, height: diameter)
                            .opacity(arm)
                        Capsule().fill(fill)
                            .frame(width: diameter, height: diameter)
                            .opacity(1 - arm)
                    } else {
                        Capsule().fill(fill)
                            .frame(width: width, height: diameter)
                    }
                    symbol(action, arm: arm)
                }
                .scaleEffect(scale)
                .opacity(max(progress, arm))
                if showsCaptions {
                    // Never wider than the button's column, so it can't run
                    // past the screen edge: shrinks a little, then truncates.
                    Text(action.caption ?? action.title)
                        .font(.caption2)
                        .foregroundStyle(VESSColor.secondaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(VESSSwipeLayout.captionMinimumScale)
                        .truncationMode(.tail)
                        .frame(width: diameter)
                        .opacity(caption)
                }
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// At the pill's leading edge, which is the circle at rest. Arming
    /// bounces it on the arm spring itself (largest halfway, back to 1 when
    /// armed): a `.symbolEffect(.bounce)` cost ~20-25 ms on its first run,
    /// the frame the swipe armed.
    private func symbol(_ action: VESSSwipeAction, arm: CGFloat) -> some View {
        let bounce = armed && !reduceMotion ? 1 + VESSSwipeLayout.symbolBounce * 4 * arm * (1 - arm) : 1
        return Image(systemName: action.systemImage)
            .font(.system(size: diameter * VESSSwipeLayout.symbolScale, weight: .semibold))
            .foregroundStyle(VESSColor.onActionFill)
            .scaleEffect(bounce)
            .frame(width: diameter, height: diameter)
    }

    /// 0 to 1 over the whole open width, so a fast swipe still shows the
    /// buttons growing over several frames. With several, each starts
    /// `swipeStagger` of its share later than the one to its right; all
    /// are whole when the row is fully open.
    private func progress(fromTrailing index: Int) -> CGFloat {
        guard revealWidth > 0 else { return 0 }
        let start = CGFloat(index) / CGFloat(actions.count) * VESSMotion.swipeStagger
        return min(1, max(0, (reveal / revealWidth - start) / (1 - start)))
    }
}

/// A committed row's height, from its own to none, frame by frame: an
/// explicit height every frame, so the rows below follow the curve. (From
/// no fixed height to 0, SwiftUI moved them most of the way in one frame.)
private struct SwipeCollapse: ViewModifier, Animatable {
    var progress: CGFloat
    let height: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        #if DEBUG
        let _ = progress > 0 ? SwipeTrace.event("collapse.frame") : ()
        #endif
        content.frame(height: progress > 0 ? height * (1 - progress) : nil, alignment: .top)
    }
}

/// Set by an Undo just before it restores a row, so the row that comes back
/// (built a moment later) opens its height instead of fading in.
@MainActor
enum VESSSwipeRestore {
    private static var until: CFTimeInterval = 0
    static var isActive: Bool { CACurrentMediaTime() < until }
    static func begin() { until = CACurrentMediaTime() + VESSMotion.swipeRestoreWindow }
}

/// A row inserted in an animation (Undo puts a deleted one back): its height
/// opens from none, frame by frame, so the rows below move down on the
/// animation's curve; the content fades in over the last part. Removal is
/// the usual fade (a swiped row has collapsed by then).
extension AnyTransition {
    static var vessSwipeRowOpen: AnyTransition {
        .asymmetric(
            insertion: .modifier(active: SwipeOpen(progress: 0), identity: SwipeOpen(progress: 1)),
            removal: .opacity
        )
    }
}

extension View {
    /// For the part of a page shown only while its swipe list has rows
    /// (the list, a chart of its rows), in an `if`: when an Undo brings
    /// back the last row, it opens its height and then fades in, as a row
    /// does (`vessSwipeRowOpen`); otherwise, and when it goes, it fades.
    /// The rows' own transition doesn't apply there: the whole section is
    /// what's inserted.
    func vessSwipeListTransition() -> some View {
        modifier(SwipeListTransition())
    }
}

private struct SwipeListTransition: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.transition(VESSSwipeRestore.isActive && !reduceMotion ? .vessSwipeRowOpen : .opacity)
    }
}

/// `progress` 0 (no height, invisible) to 1 (as laid out).
private struct SwipeOpen: ViewModifier, Animatable {
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let height = min(1, max(0, progress / VESSMotion.swipeOpenHeightShare))
        let fade = min(1, max(0, (progress - VESSMotion.swipeOpenFadeStart) / (1 - VESSMotion.swipeOpenFadeStart)))
        SwipeHeightLayout(fraction: progress >= 1 ? nil : height) {
            content.opacity(fade)
        }
        .clipShape(VerticalClip())
    }
}

/// Its content at its own height times `fraction`, from the top; `nil`
/// lays it out as usual.
private struct SwipeHeightLayout: Layout {
    let fraction: CGFloat?

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let subview = subviews.first else { return .zero }
        guard let fraction else { return subview.sizeThatFits(proposal) }
        let size = subview.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: size.width, height: size.height * fraction)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let subview = subviews.first else { return }
        let child = fraction == nil ? proposal : ProposedViewSize(width: bounds.width, height: nil)
        subview.place(at: bounds.origin, anchor: .topLeading, proposal: child)
    }
}

/// The row's offset, observed only by `SwipeOffsetReader`.
@Observable
private final class SwipeOffset {
    var x: CGFloat = 0
}

/// Reads the offset in its own body, so its changes (every drag and spring
/// frame) re-render this layer only; the row's body and content stay put.
private struct SwipeOffsetReader<Layer: View>: View {
    let motion: SwipeOffset
    @ViewBuilder let layer: (CGFloat) -> Layer

    var body: some View {
        layer(motion.x)
    }
}

/// One VoiceOver element with every action, or (not combined) the content's
/// own elements untouched.
private struct SwipeAccessibility: ViewModifier {
    let combines: Bool
    let activate: (() -> Void)?
    let actions: [VESSSwipeAction]

    func body(content: Content) -> some View {
        if combines {
            content
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(activate == nil ? [] : .isButton)
                .accessibilityAction { activate?() }
                .accessibilityActions {
                    ForEach(actions) { action in
                        Button { action.action() } label: { Text(action.title) }
                    }
                }
        } else {
            content.accessibilityElement(children: .contain)
        }
    }
}

/// Clips above and below, never at the sides.
private struct VerticalClip: Shape {
    func path(in rect: CGRect) -> Path {
        Path(rect.insetBy(dx: -rect.width, dy: 0))
    }
}

/// The swipe rows on one screen: only one open at a time, and a tap
/// anywhere closes it. Provided by `vessSwipeActionsGroup()`.
@Observable
final class VESSSwipeGroup {
    /// Observed only by the group's own tap gesture, not by the rows.
    fileprivate(set) var openRow: UUID?
    /// Closes the open row.
    @ObservationIgnored private var closeOpenRow: (() -> Void)?

    /// `row` opens (or starts to): the row open until now closes.
    fileprivate func opening(_ row: UUID, close: @escaping () -> Void) {
        let previous = openRow == row ? nil : closeOpenRow
        closeOpenRow = close
        if openRow != row { openRow = row }
        previous?()
    }

    fileprivate func closed(_ row: UUID) {
        guard openRow == row else { return }
        openRow = nil
        closeOpenRow = nil
    }

    func closeAll() {
        let close = closeOpenRow
        closeOpenRow = nil
        openRow = nil
        close?()
    }
}

/// Full-swipe actions whose row is sliding off and collapsing: the row is
/// hidden in view state first, and the action (a store delete) runs once
/// the motion has finished, so nothing heavy runs while it moves.
///
/// Each action runs exactly once: when its row's collapse ends (`run`),
/// after `deadline` if that never comes (the row went away mid-animation),
/// or, with every other pending one in the order they were added, when the
/// app is about to leave the foreground (`flush`), so a delete is never
/// lost to a suspended app. If the app is killed before then, nothing was
/// written: the row is still there at the next launch.
@MainActor
final class VESSSwipePendingActions {
    typealias ID = UUID

    static let shared = VESSSwipePendingActions()

    /// Well past the slide and collapse (about 0.45 s).
    static let deadline: Duration = .seconds(1.5)

    private var pending: [(id: ID, action: () -> Void)] = []
    private let deadline: Duration
    nonisolated(unsafe) private var observer: NSObjectProtocol?
    private let notificationCenter: NotificationCenter

    init(notificationCenter: NotificationCenter = .default, deadline: Duration = VESSSwipePendingActions.deadline) {
        self.notificationCenter = notificationCenter
        self.deadline = deadline
        observer = notificationCenter.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.flush() }
        }
    }

    deinit {
        if let observer { notificationCenter.removeObserver(observer) }
    }

    /// How many are waiting.
    var count: Int { pending.count }

    /// Holds `action` until `run(_:)`, the deadline or `flush()`.
    func add(_ action: @escaping () -> Void) -> ID {
        let id = ID()
        pending.append((id, action))
        Task { [weak self, deadline] in
            try? await Task.sleep(for: deadline)
            self?.run(id)
        }
        return id
    }

    /// Runs it now, unless it already ran.
    func run(_ id: ID) {
        guard let index = pending.firstIndex(where: { $0.id == id }) else { return }
        #if DEBUG
        let span = SwipeTrace.begin("pending.run")
        defer { SwipeTrace.end(span) }
        #endif
        pending.remove(at: index).action()
    }

    /// Runs every waiting action, oldest first.
    func flush() {
        while !pending.isEmpty {
            pending.removeFirst().action()
        }
    }
}

extension View {
    /// Groups the `VESSSwipeActions` rows inside (one screen's list): one
    /// open at a time, and a tap anywhere else closes the open one. Without
    /// it, rows still close on a scroll or a tap on themselves.
    func vessSwipeActionsGroup() -> some View {
        modifier(VESSSwipeGroupModifier())
    }
}

private struct VESSSwipeGroupModifier: ViewModifier {
    @State private var group = VESSSwipeGroup()

    func body(content: Content) -> some View {
        content
            .environment(group)
            // Only while a row is open, and alongside every other gesture,
            // so buttons and the scroll view work as usual. Closing waits a
            // turn, so a tap on another row only closes the open one.
            .simultaneousGesture(
                TapGesture().onEnded { Task { group.closeAll() } },
                including: group.openRow == nil ? .subviews : .all
            )
    }
}

#if DEBUG
/// `-swipeDemo` (DEBUG only): see `VESSSwipeActions.playDemoIfFirst`.
enum SwipeDemo {
    static let isOn = ProcessInfo.processInfo.arguments.contains("-swipeDemo")
    /// `-swipeDemo food`: a food row in the Nutrition diary; otherwise a
    /// drink in Hydration.
    static let isFood: Bool = {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-swipeDemo"), index + 1 < arguments.count else { return false }
        return arguments[index + 1] == "food"
    }()
    static var claimed = false
    /// Where a row's top must be (pt) to play: clear of the bars.
    static let band: ClosedRange<CGFloat> = 200...600

    static func wait(_ seconds: Double) async {
        try? await Task.sleep(for: .seconds(seconds))
    }

    /// Where the demo's finger is and how fast it moves (pt/s).
    struct Finger {
        var translation: CGFloat = -VESSSwipeLayout.minimumDragDistance
        var velocity: CGFloat = 0
        private var time: CFTimeInterval?

        /// Roughly where `DragGesture` predicts the finger stops.
        var predicted: CGFloat { translation + velocity * 0.2 }

        mutating func move(to x: CGFloat, at now: CFTimeInterval) {
            if let time, now > time { velocity = (x - translation) / (now - time) }
            translation = x
            time = now
        }
    }

    /// Calls `step` once per display frame for `seconds`, with the progress
    /// (0...1) and the time the frame will be shown.
    /// Every display frame's time for 12 s from the clip's start, to
    /// `tmp/swipe-frames.txt` in the app's container: missed frames there
    /// are the app's, not the screen recorder's. `tmp/swipe-events.txt`
    /// gets every main-thread run-loop pass over 8 ms ("busy", with its
    /// length) and the `mark(_:)`s, so a missed frame can be put down to
    /// the main thread or not. `tmp/swipe-started` appears at the start,
    /// for a profiler attached from outside.
    static func startFrameLog() {
        let start = CACurrentMediaTime()
        logStart = start
        var times: [CFTimeInterval] = []
        try? Data().write(to: URL.temporaryDirectory.appending(path: "swipe-started"))
        var woke: CFTimeInterval?
        let activities = CFRunLoopActivity.afterWaiting.rawValue | CFRunLoopActivity.beforeWaiting.rawValue
        let observer = CFRunLoopObserverCreateWithHandler(nil, activities, true, 0) { _, activity in
            let now = CACurrentMediaTime()
            if activity == .afterWaiting {
                woke = now
            } else if let began = woke {
                woke = nil
                if now - began > 0.008 { events.append(String(format: "%.4f busy %.1f", began - start, (now - began) * 1000)) }
            }
        }
        CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
        Task {
            await frames(over: 12) { _, time in times.append(time - start) }
            CFRunLoopRemoveObserver(CFRunLoopGetMain(), observer, .commonModes)
            let text = times.map { String(format: "%.4f", $0) }.joined(separator: "\n")
            try? text.write(to: URL.temporaryDirectory.appending(path: "swipe-frames.txt"), atomically: true, encoding: .utf8)
            try? events.joined(separator: "\n").write(to: URL.temporaryDirectory.appending(path: "swipe-events.txt"), atomically: true, encoding: .utf8)
        }
    }

    private static var logStart: CFTimeInterval?
    private static var events: [String] = []

    /// A named moment in `tmp/swipe-events.txt` (while the clip logs).
    static func mark(_ name: String) {
        SwipeTrace.event(name)
        guard let logStart else { return }
        events.append(String(format: "%.4f %@", CACurrentMediaTime() - logStart, name))
    }

    /// Calls `step` at 120 Hz (a ProMotion touch rate) for `seconds`, on a
    /// timer: not in step with the display frames.
    static func touches(over seconds: Double, _ step: @escaping (Double, CFTimeInterval) -> Void) async {
        let begin = CACurrentMediaTime()
        while true {
            let now = CACurrentMediaTime()
            let t = min(1, (now - begin) / seconds)
            step(t, now)
            if t >= 1 { return }
            try? await Task.sleep(for: .seconds(1.0 / 120))
        }
    }

    static func frames(over seconds: Double, _ step: @escaping (Double, CFTimeInterval) -> Void) async {
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            FrameDriver(seconds: seconds, step: step) { done.resume() }.start()
        }
    }

    private final class FrameDriver: NSObject {
        let seconds: Double
        let step: (Double, CFTimeInterval) -> Void
        let done: () -> Void
        var began: CFTimeInterval?
        var link: CADisplayLink?

        init(seconds: Double, step: @escaping (Double, CFTimeInterval) -> Void, done: @escaping () -> Void) {
            self.seconds = seconds
            self.step = step
            self.done = done
        }

        func start() {
            let link = CADisplayLink(target: self, selector: #selector(tick))
            link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 60, preferred: 60)
            link.add(to: .main, forMode: .common)
            self.link = link
        }

        @objc private func tick(_ link: CADisplayLink) {
            // Not `link.timestamp`: it can be stale on the first callback.
            let begin = began ?? CACurrentMediaTime()
            began = begin
            let t = min(1, (link.targetTimestamp - begin) / seconds)
            step(t, link.targetTimestamp)
            if t >= 1 {
                link.invalidate()
                self.link = nil
                done()
            }
        }
    }
}

/// `-swipeTrace` (DEBUG only): for a real finger, when each `onChanged`
/// arrives and when each display frame starts, from the first drag for
/// 8 s, to `tmp/swipe-trace.txt` and the console. Lines: `c <time>
/// <translation> <touch time>` per gesture update, `f <time> <target>
/// <offset>` per frame (a link that asks for 120 Hz, so a 60 Hz cap shows
/// as 16.7 ms steps), `b <time> <ms>` per main-thread pass over 4 ms.
enum SwipeTrace {
    static let isOn = ProcessInfo.processInfo.arguments.contains("-swipeTrace") || isDirect
    /// `-swipeTraceDirect`: updates applied as they arrive (the old path), to compare.
    static let isDirect = ProcessInfo.processInfo.arguments.contains("-swipeTraceDirect")
    /// The row's offset after the last update, read once per frame.
    static var offset: CGFloat = 0
    private static var lines: [String] = []
    private static var start: CFTimeInterval?

    static func changed(_ translation: CGFloat, at touch: Date) {
        guard isOn else { return }
        let now = CACurrentMediaTime()
        if start == nil { begin(now) }
        guard let start else { return }
        // `value.time` is a wall-clock Date: kept relative to the first one.
        lines.append(String(format: "c %.5f %.2f %.5f", now - start, translation, touch.timeIntervalSinceReferenceDate))
    }

    /// From the demo, which bypasses `onChanged`.
    static func beginIfNeeded() {
        guard isOn, start == nil else { return }
        begin(CACurrentMediaTime())
    }

    private static let signposter = OSSignposter(subsystem: "app.umeva.ios", category: "SwipeTrace")

    /// A timed piece of main-thread work, begun by `begin(_:)`.
    struct Span {
        fileprivate let name: StaticString
        fileprivate let began: CFTimeInterval
        fileprivate let state: OSSignpostIntervalState
    }

    /// Starts a span: an os_signpost interval, and (while the trace runs)
    /// `m <start> <ms> <name>` once `end(_:)` closes it.
    static func begin(_ name: StaticString) -> Span {
        Span(name: name, began: CACurrentMediaTime(), state: signposter.beginInterval(name))
    }

    static func end(_ span: Span) {
        signposter.endInterval(span.name, span.state)
        guard let start else { return }
        let now = CACurrentMediaTime()
        lines.append(String(format: "m %.5f %.2f %@", span.began - start, (now - span.began) * 1000, "\(span.name)"))
    }

    /// A moment (a view body evaluated, a toast shown): `e <time> <name>`.
    static func event(_ name: String) {
        guard let start else { return }
        signposter.emitEvent("event", "\(name, privacy: .public)")
        lines.append(String(format: "e %.5f %@", CACurrentMediaTime() - start, name))
    }

    private static func begin(_ now: CFTimeInterval) {
        start = now
        lines = ["# swipe trace, t=0 at the first onChanged"]
        var woke: CFTimeInterval?
        let activities = CFRunLoopActivity.afterWaiting.rawValue | CFRunLoopActivity.beforeWaiting.rawValue
        let observer = CFRunLoopObserverCreateWithHandler(nil, activities, true, 0) { _, activity in
            let time = CACurrentMediaTime()
            if activity == .afterWaiting {
                woke = time
            } else if let began = woke {
                woke = nil
                if time - began > 0.004 { lines.append(String(format: "b %.5f %.2f", began - now, (time - began) * 1000)) }
            }
        }
        CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
        Link { link in
            lines.append(String(format: "f %.5f %.5f %.2f", CACurrentMediaTime() - now, link.targetTimestamp - now, offset))
            return CACurrentMediaTime() - now < (SwipeDemo.isOn ? 12 : 8)
        } done: {
            CFRunLoopRemoveObserver(CFRunLoopGetMain(), observer, .commonModes)
            let text = lines.joined(separator: "\n")
            try? text.write(to: URL.temporaryDirectory.appending(path: "swipe-trace.txt"), atomically: true, encoding: .utf8)
            print("SWIPE-TRACE-BEGIN\n\(text)\nSWIPE-TRACE-END")
            start = nil
        }.start()
    }

    private final class Link: NSObject {
        let step: (CADisplayLink) -> Bool
        let done: () -> Void
        var link: CADisplayLink?

        init(step: @escaping (CADisplayLink) -> Bool, done: @escaping () -> Void) {
            self.step = step
            self.done = done
        }

        func start() {
            let link = CADisplayLink(target: self, selector: #selector(tick))
            link.preferredFrameRateRange = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)
            link.add(to: .main, forMode: .common)
            self.link = link
        }

        @objc private func tick(_ link: CADisplayLink) {
            guard !step(link) else { return }
            link.invalidate()
            self.link = nil
            done()
        }
    }
}

private struct VESSSwipeActionsPreview: View {
    @State private var drinks = ["Water", "Green tea", "Sparkling water"]

    var body: some View {
        ScrollView {
            VESSRowGroup {
                ForEach(drinks, id: \.self) { name in
                    VESSSwipeActions(actions: [.delete { drinks.removeAll { $0 == name } }]) {
                        VESSListRow(title: Text(verbatim: name), subtitle: Text(verbatim: "08:40 · 250 ml"))
                    }
                }
                VESSSwipeActions(actions: [
                    VESSSwipeAction(title: "Remove", systemImage: "heart.slash", removesRow: true) {},
                ]) {
                    VESSListRow(title: Text(verbatim: "Salmon fillet"), subtitle: Text(verbatim: "150 g · 312 kcal"))
                }
            }
            .vessHairlineBottom()
            .padding(.horizontal, VESSSpacing.screenInset)
        }
        .vessSwipeActionsGroup()
        .background(VESSColor.background)
    }
}

#Preview("Swipe actions") {
    VESSSwipeActionsPreview()
}

#Preview("Swipe actions, dark") {
    VESSSwipeActionsPreview()
        .preferredColorScheme(.dark)
}
#endif

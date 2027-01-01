import SwiftUI

/// Spacing scale. Use these values for all padding and stack spacing.
enum VESSSpacing {
    static let xxs: CGFloat = 4
    static let xs: CGFloat = 8
    static let sm: CGFloat = 12
    static let md: CGFloat = 16
    static let lg: CGFloat = 20
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
    static let xxxl: CGFloat = 40
    static let huge: CGFloat = 48

    /// Horizontal inset for screen content.
    static let screenInset: CGFloat = lg
    /// Vertical gap between top-level sections of a screen (Today uses 36).
    static let section: CGFloat = xxl
}

/// Corner radii. All shapes use the continuous curve.
enum VESSRadius {
    /// Tags.
    static let tag: CGFloat = 5
    /// Legend chips and small elements.
    static let small: CGFloat = 8
    /// Thumbnails, impact rows, quick-add tiles.
    static let thumbnail: CGFloat = 12
    /// Inputs.
    static let control: CGFloat = 16
    /// Insight cards, featured recipe, embedded cards.
    static let large: CGFloat = 16
    /// Cards: stat cards, grouped rows, embedded cards. Same value as
    /// `control` and `large`, which new work no longer uses.
    static let card: CGFloat = 16
    /// Chips and small controls that are not a capsule.
    static let chip: CGFloat = 8
    /// A card row (`settings-rows.png`): each settings row is its own card.
    /// Close to a capsule: a one-line row (56 pt) reads fully round.
    static let rowCard: CGFloat = 30
    /// Today's card rows keep their earlier radius (layout locked).
    static let rowCardToday: CGFloat = 26
    /// Sheet top corners.
    static let sheet: CGFloat = 32
}

/// Fixed component sizes from the design (402 pt wide screen).
enum VESSSize {
    static let heroRing: CGFloat = 248
    /// All set's segmented ring where Today's size would make the page
    /// scroll (an iPhone 17 with Health still to connect).
    static let allSetRing: CGFloat = 216
    static let stripRing: CGFloat = 52
    /// The rest timer's ring (W02).
    static let restRing: CGFloat = 220
    /// One figure of W01's muscle map (front or back), at its full height;
    /// it shrinks to fit narrower columns.
    static let muscleFigure: CGFloat = 176
    /// MetricRow and StatusRow.
    static let rowHeight: CGFloat = 56
    static let iconButton: CGFloat = 40
    /// A chip's narrowest capsule, so a one-letter chip ("g") stays a
    /// capsule beside long ones instead of turning into a circle.
    static let chipMinWidth: CGFloat = 52
    /// `VESSCapsuleButton`'s small size, inside a row (its hit area stays 44).
    static let capsuleButtonSmall: CGFloat = 32
    /// The label inside a system glass icon or capsule button
    /// (`VESSIconButton.Variant.systemGlass`); the glass's own padding
    /// brings the button to the 44 pt hit target.
    static let systemGlassLabel: CGFloat = 30
    /// The monogram in an empty state (Coach).
    static let emptyStateMark: CGFloat = 48
    static let addButton: CGFloat = 62
    /// The camera's round shutter, inside its ring (`VESSCameraShutter`).
    static let cameraShutter: CGFloat = 72
    /// The least a full-screen camera's preview shrinks to before its page
    /// scrolls instead (the receipt camera at large text on an SE).
    static let cameraPreviewMinimum: CGFloat = 200
    static let rowIcon: CGFloat = 20
    /// The rounded-square tile before a meal on Today, and its symbol.
    static let mealTile: CGFloat = 44
    static let mealTileSymbol: CGFloat = 20
    /// The circle around a step's symbol in a timeline (the paywall's trial).
    static let timelineMark: CGFloat = 28
    /// Hairline strokes in charts, such as a resting-rate line.
    static let hairline: CGFloat = 1
    /// A rule that sits behind chart data, such as Heart's resting line.
    static let hairlineThin: CGFloat = 0.5
    /// A dashed goal or guide line in a chart: its width and dash pattern.
    /// Thinner than a 1 pt data line, so the data reads first.
    static let guideLine: CGFloat = 0.5
    static let guideDash: [CGFloat] = [2, 3]
    /// A dot in a chart's legend ("Weighings").
    static let legendDot: CGFloat = 6
    /// The avatar in You's profile row.
    static let profileAvatar: CGFloat = 70
    /// Where it stops growing with Dynamic Type (1.3×), so the name keeps the width.
    static let profileAvatarMax: CGFloat = 91
    /// The avatar over the name on You › Profile.
    static let profileHeaderAvatar: CGFloat = 112
    /// The canvas fade behind the floating tab bar, from the bar's top up.
    static let tabBarFade: CGFloat = 120
    /// The symbol over a floating sheet's title, and where it stops
    /// growing with Dynamic Type.
    static let sheetSymbol: CGFloat = 34
    static let sheetSymbolMaxScale: CGFloat = 1.6
    /// The symbol in an action tile's top corner (`VESSActionTile`), scaled
    /// with Dynamic Type.
    static let actionTileIcon: CGFloat = 28
}

/// A country flag (`VESSFlag`): 5:4, corners 1/6 of its height, a border
/// and top highlight 1/24 of its height (`flag-style.svg`).
enum VESSFlagSize {
    /// In a row's icon slot or beside a header: the row icon's 20 pt column.
    static let small: CGFloat = VESSSize.rowIcon
    /// Where it stops growing with Dynamic Type, so rows keep the width.
    static let maxScale: CGFloat = 1.4
    static let aspectRatio: CGFloat = 5.0 / 4.0
    static let cornerFraction: CGFloat = 1.0 / 6.0
    static let lineFraction: CGFloat = 1.0 / 24.0
}

/// The photo at the top of a page (`VESSHeroImage`), such as the paywall's.
enum VESSHero {
    /// The most room the photo takes above the title, under the header.
    static let maxSpace: CGFloat = 160
    /// Below this much room the photo is left out (iPhone SE): a sliver of
    /// it would only crowd the header.
    static let minSpace: CGFloat = 72
    /// How far the photo runs under the title before it has faded out.
    static let titleOverlap: CGFloat = 48
    /// The share of the photo's height, from the bottom, that fades into the canvas.
    static let fadeFraction: CGFloat = 0.45
}

/// Card rows (`.vessRowStyle(.cards)`, `settings-rows.png`): one card per
/// row, no hairlines. Heights scale with Dynamic Type; insets are from the
/// card's edge.
enum VESSRowCard {
    /// Between two cards.
    static let gap: CGFloat = VESSSpacing.xs
    /// A one-line row, and a row with a subtitle.
    static let height: CGFloat = 56
    static let heightWithSubtitle: CGFloat = 72
    /// Compact card rows (`.vessCompactRowCards()`), for a list that must
    /// fit above a docked button: a subtitle row as tall as a one-line row,
    /// with less padding and a tighter gap. Radius and icons unchanged.
    static let compactHeightWithSubtitle: CGFloat = 56
    static let compactGap: CGFloat = 6
    static let compactVerticalPadding: CGFloat = VESSSpacing.xs
    /// Leading edge to the icon (or to the text, without one).
    static let iconInset: CGFloat = 18
    /// Around a row's photo (a recipe row): the same on every side, so the
    /// photo's corners sit evenly inside the card's.
    static let photoInset: CGFloat = 14
    /// Leading edge to the text, past a 20 pt icon.
    static let textInset: CGFloat = 49
    /// Trailing edge to the chevron (or the last trailing view).
    static let chevronInset: CGFloat = 22
    /// Both sides at accessibility sizes, where icons drop: the text keeps
    /// the width, so long words ("Supplements") don't break at AX5.
    static let accessibilityInset: CGFloat = VESSSpacing.md
    /// Between the value and the chevron.
    static let valueGap: CGFloat = 14
    /// Between a title and its subtitle (the same 2 pt as `VESSRow`).
    static let lineGap: CGFloat = VESSSpacing.xxs / 2
    /// Between the icon and the text: what `textInset` leaves.
    static let iconGap: CGFloat = textInset - iconInset - VESSSize.rowIcon
    /// Above a section header (from the card before) and below it, as
    /// layout spacing: the header's line box adds about 4 pt above its
    /// capitals and 4 pt below its baseline, so the text sits 20 pt under
    /// the card before and 12 pt over its first card, as in the picture.
    static let headerAbove: CGFloat = 16
    static let headerBelow: CGFloat = 8
    /// Extra space under a text block (a page intro, a footnote) that a
    /// section header or the first card follows. Text has no edge, and at
    /// `headerAbove` alone the header read as the paragraph's next line.
    static let afterText: CGFloat = VESSSpacing.xs
    /// A section header's text, past the cards' leading edge.
    static let headerInset: CGFloat = 10
    /// An option card's radio (R05): the ring, its stroke, the dot's inset
    /// inside it, and the outline of the selected card.
    static let radio: CGFloat = 22
    /// Where the radio stops growing with Dynamic Type, so it doesn't
    /// outweigh the title at accessibility sizes.
    static let radioMaxScale: CGFloat = 1.3
    /// Half the title's cap height at the default size: the radio's centre
    /// sits this far above the title's first baseline (scaled with it).
    static let radioBaselineLift: CGFloat = 6
    static let radioStroke: CGFloat = 1.5
    static let radioDotInset: CGFloat = 5
    /// A settings row's radio mark (Appearance): where it stops growing
    /// with Dynamic Type, and the open centre of the selected mark as a
    /// share of its size.
    static let radioMarkMaxScale: CGFloat = 1.4
    static let radioCentreRatio: CGFloat = 0.36
    static let selectedOutline: CGFloat = 1.5
}

/// The strength set table (W01): SET, PREVIOUS, weight, REPS and ✓ columns
/// inside an exercise card on a 362 pt screen. PREVIOUS takes what is left.
enum VESSSetTable {
    static let rowHeight: CGFloat = 48
    /// The weight and reps fields: outlined, a full hit target tall.
    static let fieldHeight: CGFloat = VESSHitTarget.minimum
    static let setColumn: CGFloat = fieldHeight
    /// The outlined circle with the set number, as tall as the fields.
    static let setBadge: CGFloat = fieldHeight
    static let weightColumn: CGFloat = 72
    static let repsColumn: CGFloat = 64
    static let checkSize: CGFloat = fieldHeight
    /// The card's inner inset beside the rows.
    static let cardInset: CGFloat = VESSSpacing.sm
    /// Everything in a row but PREVIOUS: the row's side padding, SET, the
    /// gap before PREVIOUS, the weight and reps columns and ✓ with their gaps.
    static let fixedColumnsWidth: CGFloat = 2 * VESSSpacing.xxs + setColumn + VESSSpacing.sm
        + weightColumn + VESSSpacing.xs + repsColumn + VESSSpacing.xxs + VESSHitTarget.minimum
    /// The caps headers tighten and shrink this far before the table stacks
    /// (as at accessibility sizes) so PREVIOUS is never cut off.
    static let headerMinimumScale: CGFloat = 0.85
}

/// The docked bar at the bottom of W01 (the workout clock or the rest).
enum VESSDock {
    static let minHeight: CGFloat = 64
    /// The rest's small ring in the bar.
    static let ring: CGFloat = 40
    /// The ring's stroke: thicker than the 9.5 % rule, so it reads at 40 pt.
    static let ringInnerRadiusRatio: CGFloat = 0.85
    /// The band above a docked button where the page scrolls out into the
    /// canvas (the paywall), instead of a hard edge.
    static let scrollFade: CGFloat = VESSSpacing.xl
}

/// `VESSSwipeActions` geometry (iOS 26 Notes: round buttons with a label
/// under each, to the right of a row that slides left).
enum VESSSwipeLayout {
    /// The round button, scaled with Dynamic Type (`@ScaledMetric`) and never
    /// taller than the row leaves room for.
    static let buttonDiameter: CGFloat = 52
    /// The smallest a button gets in a short row.
    static let minimumButtonDiameter: CGFloat = 30
    /// The symbol on a button, as a share of its diameter.
    static let symbolScale: CGFloat = 0.38
    /// How much the trash symbol grows halfway through arming (the bounce).
    static let symbolBounce: CGFloat = 0.15
    /// Between two buttons, and from the last one to the row's trailing edge.
    static let buttonSpacing: CGFloat = VESSSpacing.xs
    static let edgeInset: CGFloat = VESSSpacing.xs
    /// Between a button and its label.
    static let labelGap: CGFloat = VESSSpacing.xxs / 2
    /// Above and below the button and label, inside the row.
    static let verticalInset: CGFloat = VESSSpacing.xxs / 2
    /// One label line (caption2), for fitting the button in the row.
    static let labelLineHeight: CGFloat = 13
    /// A label longer than its button shrinks to this before it truncates.
    static let captionMinimumScale: CGFloat = 0.8
    /// The swiped row's corners, reached after `cornerRampDistance` of travel.
    static let rowCornerRadius: CGFloat = VESSRadius.thumbnail
    static let cornerRampDistance: CGFloat = 24
    /// A button arrives `scaleFrom` → 1 and fades in over the whole open
    /// width (one slot took a fast swipe 1-2 frames); with several, each
    /// starts `VESSMotion.swipeStagger` of its share after the one to its
    /// right.
    static let scaleFrom: CGFloat = 0.5
    /// Past the open width without a full-swipe action, travel slows to this.
    static let rubberBand: CGFloat = 0.3
    /// A full swipe commits past this share of the row's width (and never
    /// before the buttons are fully out plus `fullSwipeMinimumExtra`).
    static let fullSwipeFraction: CGFloat = 0.55
    static let fullSwipeMinimumExtra: CGFloat = 56
    /// Horizontal travel before a drag counts as a swipe; less is a tap or a scroll.
    static let minimumDragDistance: CGFloat = 20
    /// A row that moves this far on screen while open (a scroll) closes.
    static let scrollCloseDistance: CGFloat = 2
}

/// Ring geometry. The stroke is 9.5 % of the radius, flat caps, starting at
/// 12 o'clock: 11.8 pt on the 248 pt hero ring.
enum VESSRing {
    static func lineWidth(diameter: CGFloat, innerRadiusRatio: CGFloat = 0.905) -> CGFloat {
        diameter / 2 * (1 - innerRadiusRatio)
    }

    /// The arc's start, as a share of its hue: the gradient runs from this
    /// to the full hue at the leading end.
    static let gradientStartOpacity: Double = 0.7

    /// Below this a ring draws no arc, so a round cap never shows as a lone
    /// dot at ~0 (a rest timer's last moment).
    static let minimumVisibleProgress: Double = 0.002

    /// The gap between two segments of a segmented ring (`VESSSegmentRing`),
    /// measured along the ring's centre line.
    static let segmentGap: CGFloat = 5
}

/// Motion tokens (`Redesign/docs/MOTION.md`). Callers pass `nil` instead
/// when Reduce Motion is on.
/// Timings from Redesign/docs/MOTION.md. With Reduce Motion, every one of
/// them becomes an instant change or `reducedCrossfade`.
enum VESSMotion {
    /// The one spring for new UI movement (overhaul). Existing timings such as
    /// `toast`, `cardInsert`, `dockSwap`, `addSwap` and `addTileScroll` keep
    /// their values: moving them here would change Today, W01 and Add.
    static let spring = Animation.spring(response: 0.35, dampingFraction: 0.86)
    /// The one fade: opacity cross-fades. Under Reduce Motion, callers swap
    /// movement for this (it is not applied automatically).
    static let fade = Animation.easeInOut(duration: 0.25)
    /// Rings sweep from 0 (and between values), and their numbers count
    /// with them: a slow spring with at most a slight overshoot.
    static let ringSweep = Animation.spring(response: 0.9, dampingFraction: 0.75)
    /// Rings in a row or nested start this far apart, outer or leading first.
    static let ringStagger: Double = 0.12
    /// A ring moving between two values after it's on screen.
    static let ringChange = Animation.spring(response: 0.5, dampingFraction: 0.85)
    /// W02's rest ring: −15 s and +15 s ease its arc to the new length over
    /// this long (s), while it keeps draining.
    static let restAdjustDuration: TimeInterval = 0.45
    /// In the last `restPulseSeconds`, the ring swells to `restPulseScale`
    /// and back once a second. Reduce Motion: no pulse.
    static let restPulseSeconds: TimeInterval = 10
    static let restPulseScale: CGFloat = 1.025
    /// At zero the ring fills once and bounces to `restCompleteScale`, and
    /// the sheet closes `restCompleteHold` later. Reduce Motion: the fill
    /// fades in, no bounce.
    static let restCompleteScale: CGFloat = 1.05
    static let restCompleteHold: Duration = .milliseconds(700)
    /// W02's ring redraws at most 30 times a second: smooth for a slow
    /// drain and the pulse, without running at 120 Hz for a whole rest.
    static let restFrameInterval: TimeInterval = 1.0 / 30
    /// Metric and status rows fade and rise `rowRise`, 40 ms apart.
    static let rowStagger: Double = 0.04
    static let rowAppear = Animation.easeOut(duration: 0.35)
    static let rowRise: CGFloat = 6
    /// A one-time reveal's cards (All set's targets), after its hero has
    /// begun to sweep: `revealDelay` in, then this far apart.
    static let revealStagger: Double = 0.06
    static let revealDelay: Double = 0.35
    /// Lines draw left to right; bars grow from the baseline, 20 ms apart.
    static let chart = Animation.easeOut(duration: 0.6)
    static let barStagger: Double = 0.02
    /// The insight card's border brightens once, 0.9 s after it appears.
    static let insightBrighten = Animation.easeInOut(duration: 0.6).delay(0.9)
    /// Segmented pills, tabs, chips and switches.
    static let selection = Animation.snappy(duration: 0.25)
    /// A pressed control: buttons and card rows dim to `pressedOpacity` and
    /// shrink to `pressedScale` on this quick spring, and spring back on
    /// release. Reduce Motion: dim only, no scale.
    static let press = Animation.spring(response: 0.22, dampingFraction: 0.75)
    static let pressedScale: CGFloat = 0.97
    static let pressedOpacity: Double = 0.7
    /// Plan's selected-day marker sliding to a newly picked day.
    static let planDaySlide = Animation.spring(response: 0.38, dampingFraction: 0.8)
    /// A Plan calendar page (week or month) sliding in, and a dragged page
    /// settling back when the swipe was too short.
    static let planPage = Animation.spring(response: 0.42, dampingFraction: 0.9)
    /// Plan's month folding into its selected week, and unfolding from it.
    static let planFold = Animation.spring(response: 0.45, dampingFraction: 0.86)
    /// The Undo toast after logging.
    static let toast = Animation.spring(response: 0.38, dampingFraction: 0.86)
    /// How long every Undo toast stays ("Added …", "Deleted …").
    static let undoDuration: Duration = .seconds(4)
    /// With VoiceOver on: time to hear the toast and reach Undo.
    static let undoDurationVoiceOver: Duration = .seconds(20)
    /// Navigation this soon after a toast appears doesn't take it down: it's
    /// the sheet or page that logged closing (`FoodLogUndo.dismissForNavigation`).
    static let undoNavigationGrace: Duration = .seconds(1)
    /// A full swipe: the row slides off the screen with the pill, and its
    /// height collapses (the rows below move up) from `swipeCollapseOverlap`
    /// before the slide ends. Then the delete runs in `swipeCollapse` too, so
    /// the numbers it changes count down.
    static let swipeExitDuration: TimeInterval = 0.2
    static let swipeExit = Animation.easeOut(duration: swipeExitDuration)
    static let swipeCollapseOverlap: TimeInterval = 0.08
    static let swipeCollapse = Animation.easeOut(duration: 0.3)
    /// Undo of a swipe delete: `swipeCollapse` in reverse (the row's height
    /// opens, then its content fades in). It waits a moment, so the
    /// restore's own update lands before the first frame rather than
    /// cutting into the curve.
    static let swipeRestoreDelay: TimeInterval = 0.05
    static let swipeRestore = swipeCollapse.delay(swipeRestoreDelay)
    /// Of a restored row's opening: its height takes the first 70 %, its
    /// content fades in from 55 %.
    static let swipeOpenHeightShare: CGFloat = 0.7
    static let swipeOpenFadeStart: CGFloat = 0.55
    /// Swipe actions (`VESSSwipeActions`), every timing in one place.
    /// One spring arms the full swipe (the round button morphs into the
    /// pill, its symbol moves to the pill's leading edge, the caption
    /// fades); `swipeSnap(initialVelocity:)` snaps the row open or closed
    /// on release, on a more damped spring.
    static let swipeSpring = Spring(response: 0.3, dampingRatio: 0.8)
    static let swipeArm = Animation.spring(swipeSpring)
    /// `initialVelocity` is the finger's speed over the distance left to
    /// travel (1/s), so the row carries on as fast as it was moving. More
    /// damped than the arm spring: open and close settle within about
    /// 1 pt of their position (0.8 let a quick swipe swing past it).
    static let swipeSnapSpring = Spring(response: 0.3, dampingRatio: 0.9)
    static func swipeSnap(initialVelocity: Double) -> Animation {
        .interpolatingSpring(swipeSnapSpring, initialVelocity: initialVelocity)
    }
    /// That relative speed is capped (1/s), so a flick that ends close to
    /// the target doesn't overshoot it.
    static let swipeMaximumSnapVelocity: CGFloat = 4
    /// A button's caption fades in once the button is this far revealed:
    /// over the last 30 % of the open width.
    static let swipeCaptionThreshold: CGFloat = 0.7
    /// Each button starts revealing this share of its part of the open
    /// width after the one to its right.
    static let swipeStagger: CGFloat = 0.5
    /// Reduce Motion: no slide and no morph, only this cross-fade.
    static let swipeReduced = Animation.easeInOut(duration: 0.15)
    /// How long after an Undo a restored row still counts as restored.
    static let swipeRestoreWindow: CFTimeInterval = 0.5
    /// After a write under a pushed screen, Today refreshes its reused
    /// figures this much later: past a swipe-delete's collapse and toast.
    static let coveredRefreshDelay: Duration = .seconds(0.6)
    /// B01, cold launch only: the wordmark stays still while the store opens,
    /// at least `splashMinimumHold` and never past `splashMaximum` from the
    /// first frame (before Today; B02 next and Reduce Motion don't wait for
    /// the hold), then un-draws
    /// in `splashUndraw`: each letter retracts right to left in
    /// `splashLetterDuration` (`splashLetterCurve`), Λ first and U last,
    /// `splashLetterStagger` apart. One linear `splashUndrawProgress` drives
    /// all five; B01 then fades out (`splashReveal`, delayed by
    /// `splashUndraw` in the same transaction) over the next screen.
    /// Reduce Motion: no un-draw, just `reducedCrossfade`.
    static let splashMaximum: TimeInterval = 1.5
    /// The whole wordmark is seen for at least this long after the first
    /// frame before it un-draws, so a store that opens at once doesn't make
    /// it flicker right as the system's icon zoom ends.
    static let splashMinimumHold: TimeInterval = 0.3
    static let splashLetterDuration: TimeInterval = 0.26
    static let splashLetterStagger: TimeInterval = 0.06
    static let splashLetterCurve = UnitCurve.easeIn
    /// Five letters: the last starts four staggers after the first.
    static let splashUndraw: TimeInterval = splashLetterDuration + 4 * splashLetterStagger
    static let splashUndrawProgress = Animation.linear(duration: splashUndraw)
    static let splashReveal = Animation.easeOut(duration: 0.25)
    /// The root sheet's content swapping in place (Add › Start → W01,
    /// W01 › Finish → summary): a cross-fade, so it stays under Reduce Motion.
    static let sheetContentSwap = Animation.easeInOut(duration: 0.2)
    /// W01: a picked exercise's card fades in from a slightly smaller
    /// size. Reduce Motion: `reducedCrossfade`, opacity only.
    static let cardInsert = Animation.spring(response: 0.35, dampingFraction: 0.9)
    static let cardInsertScale: CGFloat = 0.96
    /// W01's ✓ filling when a set is checked: the fill grows from
    /// `checkFillScale` on a lively spring with a small overshoot.
    /// Reduce Motion: `reducedCrossfade`, no growth.
    static let checkFill = Animation.spring(response: 0.32, dampingFraction: 0.55)
    static let checkFillScale: CGFloat = 0.4
    /// W01's dock swapping the workout clock for the rest and back: one
    /// spring for the cross-fade and the bar's width. Reduce Motion:
    /// `reducedCrossfade`.
    static let dockSwap = Animation.spring(response: 0.35, dampingFraction: 0.9)
    /// W01's dock fading out while a field is edited, and back in after.
    /// Opacity only, so the same with Reduce Motion.
    static let dockKeyboardFade = Animation.easeInOut(duration: 0.15)
    /// What replaces movement under Reduce Motion.
    static let reducedCrossfade = Animation.easeInOut(duration: 0.2)
    /// How long after Plan first shows its other segments are built.
    static let planPrebuildDelay: Duration = .seconds(1)
    /// Add sheet (21): content pages by the full width when the selection
    /// changes (about 0.3 s). Reduce Motion: old fades out, then new fades in.
    static let addSwap = Animation.spring(response: 0.32, dampingFraction: 0.9)
    static let addSwapReduced = Animation.linear(duration: 0.15)
    static let addFadeOutDuration: Double = 0.075
    static let addFadeOut = Animation.easeIn(duration: addFadeOutDuration)
    static let addFadeIn = Animation.easeOut(duration: 0.075)
    /// A tapped tile springs to the centre.
    static let addTileScroll = Animation.spring(response: 0.35, dampingFraction: 0.85)
    /// The type name under the carousel: one cross-fade, starting in the
    /// same frame as the centred tile changes, no delay.
    static let addLabel = Animation.easeOut(duration: 0.12)
}

extension View {
    /// MOTION.md row stagger: fades in and rises 6 pt on first appear, 40 ms
    /// after the row before it. Instant with Reduce Motion.
    func vessRowAppear(index: Int) -> some View {
        modifier(VESSRowAppearModifier(index: index))
    }
}

extension View {
    /// MOTION.md chart bars: grow from the baseline over 0.6 s, 20 ms after
    /// the bar before. Set `isGrown` to true on appear, without animation;
    /// with Reduce Motion the bars appear at full height at once.
    func vessBarGrow(index: Int, isGrown: Bool) -> some View {
        modifier(VESSBarGrowModifier(index: index, isGrown: isGrown))
    }
}

extension View {
    /// A number that rolls to its new value when `value` changes, whether or
    /// not the change was made inside `withAnimation` (a numeric content
    /// transition alone only plays in an animated transaction). A numeric
    /// `value` sets the roll's direction (up when it grows). Instant with
    /// Reduce Motion.
    func vessNumericText<Value: Equatable>(value: Value) -> some View {
        modifier(VESSNumericTextModifier(value: value))
    }
}

extension View {
    /// Numbers inside count to their new value in whatever animation
    /// changed them (a swipe-delete's collapse), instead of cross-fading
    /// one over the other. Without an animation, or with Reduce Motion,
    /// they just change.
    func vessNumericTransition() -> some View {
        modifier(VESSNumericTransitionModifier())
    }
}

private struct VESSNumericTransitionModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.contentTransition(reduceMotion ? .identity : .numericText())
    }
}

private struct VESSNumericTextModifier<Value: Equatable>: ViewModifier {
    let value: Value
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .contentTransition(reduceMotion ? .identity : transition)
            .animation(reduceMotion ? nil : VESSMotion.selection, value: value)
    }

    private var transition: ContentTransition {
        switch value {
        case let number as Double: .numericText(value: number)
        case let number as Int: .numericText(value: Double(number))
        default: .numericText()
        }
    }
}

private struct VESSBarGrowModifier: ViewModifier {
    let index: Int
    let isGrown: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.animation(
            reduceMotion ? nil : VESSMotion.chart.delay(Double(index) * VESSMotion.barStagger),
            value: isGrown
        )
    }
}

private struct VESSRowAppearModifier: ViewModifier {
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown || reduceMotion ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : VESSMotion.rowRise)
            .onAppear {
                guard !shown, !reduceMotion else { return }
                withAnimation(VESSMotion.rowAppear.delay(Double(index) * VESSMotion.rowStagger)) { shown = true }
            }
    }
}

/// Minimum interactive sizes, per Apple's Human Interface Guidelines.
enum VESSHitTarget {
    static let minimum: CGFloat = 44
    /// Height of full-width buttons and text fields.
    static let control: CGFloat = 52
}

extension View {
    /// Applies the one VESS elevation: a very soft shadow in light mode and
    /// none in dark mode, where surfaces are separated by tone instead.
    func vessElevation() -> some View {
        modifier(VESSElevationModifier())
    }
}

private struct VESSElevationModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content.shadow(
            color: .black.opacity(colorScheme == .dark ? 0 : 0.03),
            radius: 12,
            x: 0,
            y: 4
        )
    }
}

/// Chat bubbles (`VESSChatBubble`, `References/coach/chat-bubbles.jpg`):
/// one shape for both sides. A one-line bubble is 44 pt, a capsule.
enum VESSBubble {
    /// Half a one-line bubble at the default size.
    static let radius: CGFloat = 22
    /// Where the radius stops growing with Dynamic Type, so the corners of
    /// tall AX5 bubbles don't cut into their text.
    static let radiusMaxScale: CGFloat = 1.5
    static let horizontalPadding: CGFloat = 15
    static let verticalPadding: CGFloat = 11
    /// Kept free on the side opposite the sender.
    static let freeSide: CGFloat = VESSSpacing.huge
    /// Between bubbles (and cards) from one sender in a row. Groups sit
    /// `VESSSpacing.xl` apart.
    static let groupGap: CGFloat = 10
    /// How far the user's tail reaches past the bubble's edge, and the
    /// extra inset that keeps the tail inside the screen margin (the
    /// bubble's edge 24 pt from the screen's, the tail's tip 15 pt).
    static let tailReach: CGFloat = 9
    static let userTrailingInset: CGFloat = VESSSpacing.xxs
    /// Between a group's last bubble and its time.
    static let timeGap: CGFloat = VESSSpacing.xxs
}

/// The chat composer (`VESSChatComposer`, `References/polish-round/chat-composer.jpg`).
enum VESSComposer {
    /// A one-line composer: a capsule about twice a text field's height.
    static let minHeight: CGFloat = 56
    /// The round send button.
    static let sendButton: CGFloat = VESSSize.iconButton
    /// From the composer's edge to the send button's 44 pt hit area, so
    /// the 40 pt circle sits 8 pt in, centred on one line.
    static let buttonInset: CGFloat = (minHeight - VESSHitTarget.minimum) / 2
}

/// Search and text fields (wave 6, `References/polish-round/wave6/chat-composer.jpg`):
/// a glass capsule with a thin light edge and round buttons inside it
/// (`vessInputSurface`, `VESSInputButton`).
enum VESSInput {
    /// A one-line field's capsule; it grows with Dynamic Type.
    static let height: CGFloat = VESSHitTarget.control
    /// A compact field's capsule (`VESSTextField(compact:)`), for rows of
    /// several fields such as Scan receipt's review: the 44 pt target. In
    /// a card row padded `VESSSpacing.xs`, its ends are concentric with the
    /// card's `VESSRadius.rowCard` corners.
    static let compactHeight: CGFloat = VESSHitTarget.minimum
    /// A round button's circle inside the capsule.
    static let button: CGFloat = VESSSize.iconButton
    /// From the capsule's edge to a round button's circle: 6 pt, centred
    /// on one line.
    static let buttonInset: CGFloat = (height - button) / 2
    /// From the capsule's edge to the circle's 44 pt hit area.
    static let buttonHitInset: CGFloat = buttonInset - (VESSHitTarget.minimum - button) / 2
    /// Between two round buttons' hit areas (8 pt between the circles).
    static let buttonGap: CGFloat = VESSSpacing.xxs
    /// From the capsule's edge to its text or leading glyph, clear of the
    /// round ends.
    static let textInset: CGFloat = VESSSpacing.lg
    /// The same in a row of narrow fields with the title inside (Add
    /// food's Protein, Carbs, Fat), so the title isn't cut.
    static let compactTextInset: CGFloat = VESSSpacing.md
    /// A multiline field's corners: a large rounded rectangle.
    static let multilineRadius: CGFloat = 24
    /// The thin light edge (`VESSColor.borderStrong`).
    static let edge: CGFloat = VESSSize.hairline
    /// The edge while focused or with an error.
    static let edgeActive: CGFloat = 1.5
}

/// The one-time code boxes (`VESSCodeField`, polish round 14): six boxes
/// across the 362 pt content width, each taking an equal share.
enum VESSCodeBox {
    /// Between two boxes.
    static let gap: CGFloat = VESSSpacing.xs
    /// A box's height at the default size; it grows with Dynamic Type up
    /// to `maxHeight`, and the digit stops growing at AX2 (shrinking
    /// before it would clip), so six still fit across at AX5.
    static let height: CGFloat = 56
    static let maxHeight: CGFloat = 76
    static let digitMinimumScale: CGFloat = 0.6
    static let radius: CGFloat = VESSRadius.thumbnail
    /// The outline: idle, and on the active box or a rejected code.
    static let stroke: CGFloat = 1
    static let activeStroke: CGFloat = 1.5
    /// The caret in the active box: its width and its height as a share
    /// of the box's.
    static let caretWidth: CGFloat = 2
    static let caretHeightRatio: CGFloat = 0.42
    /// A typed digit arrives from this scale, this far below its place.
    static let digitScaleFrom: CGFloat = 0.5
    static let digitRise: CGFloat = 8
    /// How far the row swings each way when a code is rejected.
    static let shakeDistance: CGFloat = 8
}

extension VESSMotion {
    /// A typed digit springing into its box: a lively spring with a small
    /// overshoot. Reduce Motion: `reducedCrossfade`, opacity only.
    static let codeDigit = Animation.spring(response: 0.3, dampingFraction: 0.6)
    /// The caret's blink: on and off over this long each. Reduce Motion:
    /// a steady caret.
    static let codeCaretBlink = Animation.easeInOut(duration: 0.5)
    /// One swing of the rejected-code shake (four swings, then settle).
    static let codeShakeStep: TimeInterval = 0.07
}

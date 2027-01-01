import SwiftUI

/// A ring: track plus progress arc. Round caps, starting at 12 o'clock,
/// clockwise, with a subtle same-hue gradient along the arc (softer at the
/// start, the full hue at the leading end). Values above 1 draw a full
/// ring whose end cap overlaps the start, so it still reads as complete.
/// Decorative for VoiceOver; the parent speaks the value.
struct VESSRingShape: View, Animatable {
    /// Progress toward the target, 0...1. Values above 1 draw a full ring.
    var progress: Double
    let tint: Color
    let lineWidth: CGFloat
    /// Off where the track is drawn once below a fading arc.
    var showsTrack = true

    /// Interpolated frame by frame, so the gradient follows the sweep.
    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let shown = min(max(progress, 0), 1)
        let start = tint.opacity(VESSRing.gradientStartOpacity)
        ZStack {
            if showsTrack {
                Circle()
                    .inset(by: lineWidth / 2)
                    .stroke(VESSColor.chartTrack, lineWidth: lineWidth)
            }
            // Nothing at ~0, so a round cap never shows as a lone dot.
            if shown > VESSRing.minimumVisibleProgress {
                // One stroke, so the translucent start never doubles up
                // where the round caps overlap the arc.
                Circle()
                    .inset(by: lineWidth / 2)
                    .trim(from: 0, to: shown)
                    .stroke(gradient(start: start, shown: shown),
                            style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                if shown >= 1 {
                    // A full ring: the end cap lies over the start.
                    RingCap(angle: .zero, lineWidth: lineWidth)
                        .fill(tint)
                }
            }
        }
        .rotationEffect(.degrees(-90))
        .accessibilityHidden(true)
    }
}

extension VESSRingShape {
    /// A full turn: the start hue to the full hue along the arc; the gap
    /// after it stays the full hue for the end cap, then turns back to the
    /// start hue for the start cap (which sits just before 0°).
    private func gradient(start: Color, shown: Double) -> AngularGradient {
        let middle = (shown + 1) / 2
        return AngularGradient(stops: [
            .init(color: start, location: 0),
            .init(color: tint, location: shown),
            .init(color: tint, location: middle),
            .init(color: start, location: min(middle + 0.0001, 1)),
            .init(color: start, location: 1),
        ], center: .center)
    }
}

/// A round cap: a disc of the stroke's width centred on the ring's
/// centre line at `angle` (0° at 3 o'clock, clockwise).
private struct RingCap: Shape {
    let angle: Angle
    let lineWidth: CGFloat

    func path(in rect: CGRect) -> Path {
        let radius = min(rect.width, rect.height) / 2 - lineWidth / 2
        let centre = CGPoint(x: rect.midX + radius * cos(angle.radians),
                             y: rect.midY + radius * sin(angle.radians))
        return Path(ellipseIn: CGRect(x: centre.x - lineWidth / 2, y: centre.y - lineWidth / 2,
                                      width: lineWidth, height: lineWidth))
    }
}

/// What each ring and ring number last showed, keyed by a stable id, so a
/// ring sweeps once per new value: not again on a tab switch, when the lazy
/// strip recreates an item, or when a detail screen is pushed again with
/// the same data. In memory only; a fresh launch sweeps from zero.
enum VESSRingMemory {
    private static var values: [String: Double] = [:]

    static func last(_ id: String) -> Double? { values[id] }

    static func remember(_ value: Double, for id: String) { values[id] = value }

    #if DEBUG
    static func reset() { values = [:] }
    #endif
}

/// How a ring (or its number) moves from `from` to `to` when it appears or
/// its data changes: nothing when the value was already shown, the sweep
/// spring from zero (delayed for the stagger) on new data, and a fade
/// instead of a sweep with Reduce Motion.
enum VESSRingSweep: Equatable {
    case none
    case sweep(delay: Double)
    case change
    case fade

    static func plan(last: Double?, value: Double, reduceMotion: Bool, delay: Double = 0) -> VESSRingSweep {
        guard last != value else { return .none }
        if reduceMotion { return last == nil ? .fade : .none }
        return last == nil ? .sweep(delay: delay) : .change
    }

    /// The animation for the value itself (`nil`: set it instantly).
    var animation: Animation? {
        switch self {
        case .sweep(let delay): VESSMotion.ringSweep.delay(delay)
        case .change: VESSMotion.ringSweep
        case .none, .fade: nil
        }
    }
}

/// A ring that remembers what it showed (`VESSRingMemory`) and sweeps only
/// for new data. `delay` staggers rings in a row or nested rings, outer
/// (or leading) first, `VESSMotion.ringStagger` apart.
struct VESSSweepRing: View {
    let id: String
    let progress: Double
    let tint: Color
    let lineWidth: CGFloat
    var delay: Double = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: Double
    @State private var opacity: Double

    init(id: String, progress: Double, tint: Color, lineWidth: CGFloat, delay: Double = 0) {
        self.id = id
        self.progress = progress
        self.tint = tint
        self.lineWidth = lineWidth
        self.delay = delay
        let last = VESSRingMemory.last(id)
        _shown = State(initialValue: last ?? 0)
        // A first appearance starts hidden, so the Reduce Motion fade has
        // a frame at 0 to animate from; the sweep shows it at once.
        _opacity = State(initialValue: last == nil ? 0 : 1)
    }

    var body: some View {
        ZStack {
            // The track stays put while the arc fades in (Reduce Motion).
            VESSRingShape(progress: 0, tint: tint, lineWidth: lineWidth)
            VESSRingShape(progress: shown, tint: tint, lineWidth: lineWidth, showsTrack: false)
                .opacity(opacity)
        }
        .onAppear { move(to: progress) }
        .onChange(of: progress) { _, new in move(to: new) }
    }

    private func move(to value: Double) {
        let plan = VESSRingSweep.plan(last: VESSRingMemory.last(id), value: value,
                                      reduceMotion: reduceMotion, delay: delay)
        VESSRingMemory.remember(value, for: id)
        withAnimation(plan.animation) { shown = value }
        if plan == .fade {
            withAnimation(VESSMotion.fade) { opacity = 1 }
        } else {
            opacity = 1
        }
    }
}

/// A ring's number that counts up with the sweep (same spring and delay)
/// when it is a whole number in this locale's format ("78", "6,420");
/// anything else ("—", "7h 20m", "1.8") is shown as is. Style it from
/// outside like a `Text`.
struct VESSRingNumber: View {
    let id: String
    let text: String
    var delay: Double = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var count: Double
    @State private var start: Double
    /// The value on screen mid-count, so an interrupted count-up continues
    /// from it instead of snapping to the previous target.
    @State private var displayed: DisplayedNumber

    init(id: String, text: String, delay: Double = 0) {
        self.id = id
        self.text = text
        self.delay = delay
        let last = VESSRingMemory.last(Self.key(id)) ?? 0
        _count = State(initialValue: last)
        _start = State(initialValue: last)
        _displayed = State(initialValue: DisplayedNumber(value: last))
    }

    var body: some View {
        Group {
            if let target = Self.number(in: text) {
                CountingText(number: count, from: start, to: Double(target), displayed: displayed)
            } else {
                Text(verbatim: text)
                    .contentTransition(.numericText())
                    .animation(reduceMotion ? nil : VESSMotion.ringSweep, value: text)
            }
        }
        .monospacedDigit()
        .onAppear { move(to: text) }
        .onChange(of: text) { _, new in move(to: new) }
    }

    private func move(to text: String) {
        guard let target = Self.number(in: text).map(Double.init) else { return }
        // Reduce Motion: the number is shown at once (the ring fades).
        let plan = VESSRingSweep.plan(last: VESSRingMemory.last(Self.key(id)), value: target,
                                      reduceMotion: reduceMotion, delay: delay)
        VESSRingMemory.remember(target, for: Self.key(id))
        start = displayed.value
        withAnimation(plan.animation) { count = target }
    }

    private static func key(_ id: String) -> String { id + "#number" }

    /// The whole number `text` shows in this locale's format, else `nil`.
    static func number(in text: String) -> Int? {
        guard let number = try? Int(text, format: .number), number.formatted() == text else { return nil }
        return number
    }
}

/// The number a `CountingText` last drew. Not observed: written while
/// drawing, read only when a new target arrives.
private final class DisplayedNumber {
    var value: Double
    init(value: Double) { self.value = value }
}

/// A whole number interpolated frame by frame. The spring's slight
/// overshoot moves the ring, never the number past its value.
private struct CountingText: View, Animatable {
    var number: Double
    let from: Double
    let to: Double
    let displayed: DisplayedNumber

    var animatableData: Double {
        get { number }
        set { number = newValue }
    }

    var body: some View {
        let clamped = from <= to ? min(max(number, from), to) : max(min(number, from), to)
        displayed.value = clamped
        return Text(verbatim: Int(clamped.rounded()).formatted())
    }
}

/// The hero ring, such as Fuel on Today: value, caps label and a caption.
/// The arc sweeps in and the number counts up with it once per new value
/// (`VESSSweepRing`); with Reduce Motion the arc fades in.
struct VESSScoreRing: View {
    /// "78", "6,420" or "—".
    let value: String
    var unit: String?
    let label: LocalizedStringResource
    var sublabel: Text?
    /// 0...1. Zero shows the empty track.
    let progress: Double
    var metric: VESSMetricKind = .fuel
    var diameter: CGFloat = VESSSize.heroRing
    /// With no value: only "—" inside the ring and this one line under it
    /// ("No sleep recorded last night"). Without it, the label stays inside.
    var emptyCaption: Text?
    /// A second part of the caption ("last drink 3:49 AM"): beside the
    /// sublabel after " · " when both fit inside the ring, else under it.
    var sublabelDetail: Text?
    var layout: Layout = .standard
    /// What the ring remembers its last value under; defaults to the
    /// metric, label and day ("fuel.Fuel.2026-12-29").
    var animationID: String?
    /// The day the ring shows (today when `nil`), so two days of the same
    /// metric never share a remembered value.
    var day: Date?

    /// `.standard`: value, caps label and caption (Today's hero ring keeps
    /// it). `.centered`, for screens whose title already names the ring
    /// (W01, F01, S01, Energy, Sleep): no label inside; the value and a
    /// caption of short lines (sublabel / detail) centred together, the
    /// caption no wider than the circle's chord at its lower edge, less 16 pt.
    enum Layout { case standard, centered }

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.vessOnBand) private var isOnBand
    @Environment(\.vessScreenBand) private var band
    /// Height of the value and caption group (`.centered`), for the chord.
    @State private var groupHeight: CGFloat = 0

    var body: some View {
        // The ring keeps its size; at accessibility sizes the caption is
        // repeated at full size below it (J04).
        VStack(spacing: VESSSpacing.md) {
            ring
            if isEmptyWithCaption, let emptyCaption {
                emptyCaption
                    .vessTextStyle(.bodyM)
                    .foregroundStyle(VESSColor.secondaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(true)
            } else if dynamicTypeSize.isAccessibilitySize, let sublabel {
                // The two parts on their own lines: "of 2,2 L" / "last drink 5:20 PM".
                VStack(spacing: 0) {
                    sublabel
                    sublabelDetail
                }
                    .vessTextStyle(.bodyM)
                    .foregroundStyle(VESSColor.secondaryText)
                    .multilineTextAlignment(.center)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityValue(accessibilityValue)
    }

    private var ringID: String {
        animationID ?? "\(metric).\(label.key).\(Self.dayKey(day ?? AppClock.now))"
    }

    /// The calendar day, independent of the time of day.
    static func dayKey(_ date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return "\(parts.year ?? 0)-\(parts.month ?? 0)-\(parts.day ?? 0)"
    }

    private var isEmptyWithCaption: Bool { value == Self.empty && emptyCaption != nil }

    /// The metric hue, or its section's darker arc on the band (Light only;
    /// the arc tokens keep the hue in Dark).
    private var tint: Color {
        guard isOnBand, let arc = band.ringArc(for: metric) else { return metric.tint }
        return arc
    }

    private var accessibilityValue: Text {
        if isEmptyWithCaption, let emptyCaption { return emptyCaption }
        // "—" is read as "em dash"; say what it means instead.
        let value = self.value == Self.empty ? Text("No value yet") : Text(verbatim: "\(self.value)\(unit ?? "")")
        guard let sublabel else { return value }
        return Text("\(value), \(joined(sublabel))")
    }

    /// "of 1,6 L · last drink 3:49 AM".
    private func joined(_ sublabel: Text) -> Text {
        guard let sublabelDetail else { return sublabel }
        return Text("\(sublabel) · \(sublabelDetail)")
    }

    /// Inside the ring: as wide as the inner circle less 16 pt, never
    /// touching the track; the detail moves to a second line when needed.
    @ViewBuilder
    private func caption(_ sublabel: Text) -> some View {
        if layout == .centered {
            VStack(spacing: 0) {
                sublabel.lineLimit(1)
                sublabelDetail?.lineLimit(1)
            }
            .minimumScaleFactor(0.85)
            .vessTextStyle(.caption)
            .foregroundStyle(VESSColor.secondaryText)
            .frame(maxWidth: chordWidth)
        } else {
            standardCaption(sublabel)
        }
    }

    /// The inner circle's chord at the caption's lower edge, less 16 pt:
    /// 2·√(r² − d²) − 16, with d half the centred group's height.
    private var chordWidth: CGFloat {
        let radius = diameter / 2 - VESSRing.lineWidth(diameter: diameter)
        let distance = min(groupHeight / 2, radius)
        return max(2 * (radius * radius - distance * distance).squareRoot() - VESSSpacing.md, 0)
    }

    private func standardCaption(_ sublabel: Text) -> some View {
        let inner = diameter - 2 * VESSRing.lineWidth(diameter: diameter) - VESSSpacing.md
        return ViewThatFits(in: .horizontal) {
            joined(sublabel).lineLimit(1)
            VStack(spacing: 0) {
                sublabel.lineLimit(2)
                sublabelDetail?.lineLimit(1)
            }
        }
        .vessTextStyle(.caption)
        .foregroundStyle(VESSColor.secondaryText)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: inner)
    }

    private var ring: some View {
        ZStack {
            VESSSweepRing(id: ringID, progress: progress, tint: tint, lineWidth: VESSRing.lineWidth(diameter: diameter))
            VStack(spacing: VESSSpacing.xxs) {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    if value == Self.empty {
                        // No value yet: a thin en dash, not a heavy bar.
                        Text(verbatim: "\u{2013}")
                            .vessTextStyle(.displayHero)
                            .fontWeight(.ultraLight)
                            .foregroundStyle(VESSColor.secondaryText)
                    } else {
                        // Counts up with the sweep.
                        VESSRingNumber(id: ringID, text: value)
                            .vessTextStyle(value.count > 3 ? .displayL : .displayHero)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                    }
                    if let unit {
                        Text(verbatim: unit)
                            .vessTextStyle(.titleL)
                            .foregroundStyle(VESSColor.secondaryText)
                    }
                }
                .foregroundStyle(VESSColor.text)
                if !isEmptyWithCaption, layout == .standard {
                    Text(label)
                        .vessTextStyle(.labelCaps)
                        .foregroundStyle(VESSColor.text)
                }
                // At accessibility sizes the caption is shown once, below the ring.
                if let sublabel, !dynamicTypeSize.isAccessibilitySize, !isEmptyWithCaption {
                    caption(sublabel)
                }
            }
            .multilineTextAlignment(.center)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { groupHeight = $0 }
            .padding(.horizontal, VESSSpacing.xl)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
        .frame(width: diameter, height: diameter)
    }

    /// The value before there is one.
    private static let empty = "—"
}

/// A small ring with its value inside and a caption below, for Today's
/// metric strip (Fuel · Energy · Protein · Water · Steps).
struct VESSMetricStripItem: View {
    /// "77" or "—".
    let value: String
    let label: LocalizedStringResource
    let progress: Double
    let metric: VESSMetricKind
    /// What VoiceOver reads instead of the bare number, such as
    /// "77 percent of target".
    var spokenValue: Text?
    /// A range marked on the track, 0…1 (BMI's 18.5–25 band).
    var band: ClosedRange<Double>? = nil
    /// Seconds before the first sweep: rings in a row start
    /// `VESSMotion.ringStagger` apart, leading first.
    var sweepDelay: Double = 0
    /// What the ring remembers its last value under; defaults to the
    /// metric and label.
    var animationID: String?

    @ScaledMetric(relativeTo: .body) private var scaledDiameter = VESSSize.stripRing
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Capped so five rings always fit the width.
    private var diameter: CGFloat { min(scaledDiameter, 64) }
    /// The ring beside "Fuel · 78" at accessibility sizes (J03, J04),
    /// large enough for two digits inside the stroke.
    private static let stackedDiameter: CGFloat = 44

    private var ringID: String { animationID ?? "strip.\(metric).\(label.key)" }

    var body: some View {
        // At accessibility sizes: a small ring beside "Fuel · 78" (J04).
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(HStackLayout(spacing: VESSSpacing.sm))
            : AnyLayout(VStackLayout(spacing: VESSSpacing.xs))

        layout {
            ZStack {
                let lineWidth = VESSRing.lineWidth(diameter: diameter, innerRadiusRatio: 0.88)
                VESSSweepRing(id: ringID, progress: progress, tint: metric.tint, lineWidth: lineWidth, delay: sweepDelay)
                if let band {
                    // Under the value: a faint segment of the track.
                    Circle()
                        .inset(by: lineWidth / 2)
                        .trim(from: band.lowerBound, to: band.upperBound)
                        .stroke(VESSColor.statusOptimal.opacity(0.45), style: StrokeStyle(lineWidth: lineWidth / 3, lineCap: .butt))
                        .rotationEffect(.degrees(-90))
                        .accessibilityHidden(true)
                }
                VESSRingNumber(id: ringID, text: value, delay: sweepDelay)
                    .vessTextStyle(.numberS)
                    .foregroundStyle(VESSColor.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.horizontal, VESSSpacing.xxs)
                    .dynamicTypeSize(...DynamicTypeSize.large)
            }
            .frame(width: dynamicTypeSize.isAccessibilitySize ? Self.stackedDiameter : diameter,
                   height: dynamicTypeSize.isAccessibilitySize ? Self.stackedDiameter : diameter)
            if dynamicTypeSize.isAccessibilitySize {
                Text("\(Text(label)) · \(value)")
                    .vessTextStyle(.bodyM)
                    .foregroundStyle(VESSColor.text)
            } else {
                Text(label)
                    .vessTextStyle(.caption)
                    .foregroundStyle(VESSColor.secondaryText)
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityValue(spokenValue ?? Text(verbatim: value))
    }
}

/// Today's metric strip: rings spread across the width, or a vertical list
/// at accessibility sizes.
struct VESSMetricStrip<Content: View>: View {
    @ViewBuilder let content: Content

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: VESSSpacing.sm) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(alignment: .top, spacing: 0) {
                Group(subviews: content) { subviews in
                    ForEach(subviews) { subview in
                        subview
                        if subview.id != subviews.last?.id { Spacer(minLength: VESSSpacing.xs) }
                    }
                }
            }
        }
    }
}

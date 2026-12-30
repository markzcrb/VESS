import OSLog
import SwiftUI

extension AddType {
    var title: LocalizedStringResource {
        switch self {
        case .photo: "Photo"
        case .quickAdd: "Quick add"
        case .food: "Food"
        case .drink: "Drink"
        case .supplements: "Supplements"
        case .workout: "Workout"
        case .habits: "Habits"
        case .weight: "Weight"
        case .cycle: "Cycle"
        }
    }

    /// One filled family (wave 6). Fork and knife and the checkmark have
    /// no fill variant: the fork and knife is solid already; Habits and
    /// Cycle use their filled circle forms (there is no `calendar.fill`).
    var symbol: String {
        switch self {
        case .photo: "camera.fill"
        case .quickAdd: "bolt.fill"
        case .food: "fork.knife"
        case .drink: "waterbottle.fill"
        case .supplements: "pills.fill"
        case .workout: "dumbbell.fill"
        case .habits: "checkmark.circle.fill"
        case .weight: "scalemass.fill"
        case .cycle: CycleCopy.addMenuSymbol
        }
    }

    /// The type colour; `nil` is neutral (Photo, Habits, Weight).
    var hue: Color? {
        switch self {
        case .food: VESSColor.calories
        case .quickAdd: VESSColor.carbs
        case .drink: VESSColor.water
        case .supplements: VESSColor.fat
        case .workout: VESSColor.activity
        case .cycle: VESSColor.cycle
        case .photo, .habits, .weight: nil
        }
    }
}

/// The type carousel under the Add sheet's nav bar (21, 22). It snaps; the
/// centred tile is the selection, with its name under it in the type
/// colour. Every tile is 72 pt and scales down to 0.78 (opacity 0.85) with
/// its distance from the centre, continuously while dragging. Tapping a
/// tile springs it to the centre. The selection changes once the scroll
/// settles, so the content swaps (and the haptic plays) once, not per tile
/// passed. The edges fade. Reduce Motion: no scaling or springs; the
/// centred tile is full size, the others 0.78.
///
/// VoiceOver hears one adjustable element ("Add type, Food, 3 of 9"). From
/// the AX3 text size the tiles give way to a row of text chips.
struct AddTypeCarousel: View {
    let types: [AddType]
    @Binding var selection: AddType

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Set to scroll a type to the centre once (tap, VoiceOver, opening).
    /// One-shot on purpose: a bound scroll position re-applies itself when
    /// the selection re-renders the view and pulls against the finger.
    @State private var scrollRequest: ScrollRequest?
    @State private var width: CGFloat = 0
    /// The tile at the centre; becomes the selection when the scroll settles.
    @State private var centred: AddType?
    /// Off until the first layout has scrolled to the selection: that
    /// layout asks for a target too, from the first tile.
    @State private var isReady = false
    /// A layout pass (a screen pushed over the sheet) asks for a target too,
    /// still measured from the first tile, so landings only count while
    /// the carousel is actually scrolling.
    @State private var phase: ScrollPhase = .idle
    /// The tile a tap or an outside selection is scrolling to: the tiles
    /// passed on the way don't become the centred one (or the label).
    @State private var scrollTarget: AddType?

    /// Each tile sits in an equal slot, so snapping is exact: 10 pt beside
    /// the centred tile, 18 pt between the smaller ones.
    private static let slot: CGFloat = VESSAddTypeTile.size + 2
    private static let minScale: CGFloat = 0.78
    private static let minOpacity: Double = 0.85

    var body: some View {
        Group {
            if dynamicTypeSize >= .accessibility3 {
                textRow
            } else {
                tiles
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Add type")
        .accessibilityValue(Text("\(Text(selection.title)), \(index(of: selection) + 1) of \(types.count)"))
        .accessibilityAdjustableAction { direction in
            let index = index(of: selection)
            switch direction {
            case .increment: if index + 1 < types.count { selectNow(types[index + 1]) }
            case .decrement: if index > 0 { selectNow(types[index - 1]) }
            @unknown default: break
            }
        }
        .accessibilityIdentifier("add.types")
        #if DEBUG
        .onChange(of: selection) { _, new in Self.log.debug("selection \(new.rawValue)") }
        #endif
    }

    private var tiles: some View {
        let slot = Self.slot, minScale = Self.minScale, minOpacity = Self.minOpacity
        let reduceMotion = reduceMotion
        return VStack(spacing: VESSSpacing.xs) {
            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    HStack(spacing: 0) {
                        ForEach(types, id: \.self) { type in
                            let isSelected = type == selection
                            Button { tap(type) } label: {
                                VESSAddTypeTile(systemImage: type.symbol, hue: type.hue, isSelected: isSelected)
                                    // 0 at the centre, 1 a slot or more away.
                                    .visualEffect { content, proxy in
                                        let t: CGFloat
                                        if reduceMotion {
                                            t = isSelected ? 0 : 1
                                        } else {
                                            let bounds = proxy.bounds(of: .scrollView) ?? .zero
                                            let midX = proxy.frame(in: .scrollView).midX
                                            t = min(abs(midX - bounds.midX) / slot, 1)
                                        }
                                        return content
                                            .scaleEffect(1 - (1 - minScale) * t)
                                            .opacity(1 - (1 - minOpacity) * Double(t))
                                    }
                                    .frame(width: slot, height: VESSAddTypeTile.size)
                                    .contentShape(Rectangle())
                                    // Reduce Motion: the size swap is instant.
                                    .transaction { if reduceMotion { $0.animation = nil } }
                            }
                            .buttonStyle(.plain)
                            .id(type)
                        }
                    }
                    .scrollTargetLayout()
                }
                // Snaps to whole slots and reports where it will land the moment
                // the finger lifts, so the selection doesn't wait for the
                // deceleration to finish.
                .scrollTargetBehavior(SlotSnapping(slot: slot) { index in
                    land(on: index)
                })
                .scrollIndicators(.hidden)
                // The centre circle's glass edge and shadow reach past the
                // tile; the carousel spans the sheet, so nothing else shows.
                .scrollClipDisabled()
                // (width − tile) / 2 on both sides, so the first and last tiles
                // can sit in the centre too.
                .contentMargins(.horizontal, margin, for: .scrollContent)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
                .onScrollGeometryChange(for: Int.self) { geometry in
                    Int(((geometry.contentOffset.x + geometry.contentInsets.leading) / slot).rounded())
                } action: { _, index in
                    let type = types[min(max(index, 0), types.count - 1)]
                    if let scrollTarget {
                        if type == scrollTarget { self.scrollTarget = nil }
                        return
                    }
                    centred = type
                }
                .onScrollPhaseChange { old, phase in
                    #if DEBUG
                    Self.log.debug("phase \(String(describing: old)) →\u{00A0}\(String(describing: phase)), centred \(centred?.rawValue ?? "-")")
                    #endif
                    self.phase = phase
                    if phase == .idle { scrollTarget = nil }
                    // Fallback: whatever is centred once everything stops.
                    if isReady, phase == .idle, let centred, centred != selection { selection = centred }
                }
                .mask {
                    LinearGradient(stops: [
                        .init(color: .clear, location: 0),
                        .init(color: .black, location: 0.12),
                        .init(color: .black, location: 0.88),
                        .init(color: .clear, location: 1),
                    ], startPoint: .leading, endPoint: .trailing)
                    // Taller than the carousel, so the fade only works
                    // sideways and the circles' glass edge isn't cut.
                    .padding(.vertical, -VESSSpacing.md)
                }
                .onChange(of: scrollRequest) { _, request in
                    guard let request else { return }
                    withAnimation(request.animated && !reduceMotion ? VESSMotion.addTileScroll : nil) {
                        proxy.scrollTo(request.type, anchor: .center)
                    }
                }
                .onAppear {
                    proxy.scrollTo(selection, anchor: .center)
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(300))
                        centred = selection
                        isReady = true
                    }
                }
                // A selection made elsewhere (VoiceOver, the text row) re-centres.
                .onChange(of: selection) { _, new in
                    guard new != centred else { return }
                    // The name changes now, with the tile, not when the
                    // scroll gets there.
                    scrollTarget = new
                    centred = new
                    scrollRequest = ScrollRequest(type: new, animated: true)
                }
            }

            // The name of the tile at the centre, so it changes in the same
            // frame as the tile's own size and colour, cross-fading in one
            // animation. Every name is laid out hidden underneath, so the
            // label's space never changes and nothing below it shifts.
            let shown = centred ?? selection
            ZStack {
                ForEach(types, id: \.self) { type in
                    label(type).hidden()
                }
                label(shown)
                    .id(shown)
                    .transition(.opacity)
            }
            .animation(reduceMotion ? nil : VESSMotion.addLabel, value: shown)
            .accessibilityHidden(true)
        }
        // Once per settled change. The chips of the text row play their own.
        .vessHaptic(.selection, trigger: selection)
    }

    private func label(_ type: AddType) -> some View {
        Text(type.title)
            .vessTextStyle(.bodyMStrong)
            .foregroundStyle(type.hue ?? VESSColor.text)
            .fixedSize(horizontal: false, vertical: true)
            .multilineTextAlignment(.center)
    }

    /// AX3 and up: the names as chips, bleeding off the edges.
    private var textRow: some View {
        ScrollViewReader { proxy in
            VESSBleedingRow {
                HStack(spacing: VESSSpacing.xs) {
                    ForEach(types, id: \.self) { type in
                        VESSChip(title: type.title, isSelected: type == selection) { selection = type }
                            .id(type)
                    }
                }
            }
            // The carousel spans the full width, so the bleeding row (which
            // expects a padded screen) needs the inset back to keep its
            // 20 pt end margins on screen.
            .padding(.horizontal, VESSSpacing.screenInset)
            .onAppear { proxy.scrollTo(selection, anchor: .center) }
            .onChange(of: selection) { _, new in proxy.scrollTo(new, anchor: .center) }
        }
    }

    #if DEBUG
    /// Carousel timing, for checking selection against the snap.
    private static let log = Logger(subsystem: AppLog.subsystem, category: "AddCarousel")
    #endif

    /// (width − slot) / 2 on both sides.
    private var margin: CGFloat { max(0, (width - Self.slot) / 2) }

    /// The tile a swipe will settle on: selected as the finger lifts.
    private func land(on index: Int) {
        #if DEBUG
        Self.log.debug("land \(index), ready \(isReady)")
        #endif
        guard isReady, phase != .idle else { return }
        let type = types[min(max(index, 0), types.count - 1)]
        // At once, not in a Task: a main-actor task waits for the scroll's
        // deceleration to finish (0.8–1.7 s late in the logs).
        centred = type
        if type != selection { selection = type }
    }

    private func index(of type: AddType) -> Int {
        types.firstIndex(of: type) ?? 0
    }

    /// Springs the tile to the centre and selects it.
    private func tap(_ type: AddType) {
        guard type != selection else { return }
        selectNow(type)
    }

    /// Tap and VoiceOver: centre the tile (with the spring) and select it.
    private func selectNow(_ type: AddType) {
        scrollRequest = ScrollRequest(type: type, animated: true)
        scrollTarget = type
        centred = type
        selection = type
    }

    private struct ScrollRequest: Equatable {
        let id = UUID()
        let type: AddType
        let animated: Bool
    }
}

/// Snaps the carousel to whole slots (one tile centred) and reports the
/// slot it will land on as soon as the target is known. The target's x is
/// measured from the first tile (the margins aren't part of it), so slot n
/// is centred at x = n × slot.
private struct SlotSnapping: ScrollTargetBehavior {
    let slot: CGFloat
    let onLanding: (Int) -> Void

    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        guard slot > 0 else { return }
        let index = max(0, (target.rect.minX / slot).rounded())
        target.rect.origin.x = index * slot
        onLanding(Int(index))
    }
}

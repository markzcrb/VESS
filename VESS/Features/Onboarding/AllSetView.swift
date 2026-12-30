import SwiftUI

/// B03, once, right after onboarding, on the brand gradient: the targets
/// that were set, then Open Today, or Connect Apple Health first (hidden
/// once Health is connected or where there's no Health). R06's structure: a centred
/// kicker, title and kcal hero, then the targets as in
/// all-set-target-ready.png: protein, water and steps as three tiles, sleep
/// as a card row, the note centred under them. The hero sits in a full
/// ring in Today's style, one segment per target in its hue, drawn in once
/// per appearance; a legend, not progress. No macro shares, no goal date:
/// nothing UMEVA didn't calculate.
struct AllSetView: View {
    let profile: UserProfile
    /// Restored from the user's iCloud: "Welcome back" and the targets.
    var isWelcomeBack = false
    let showsConnectHealth: Bool
    let onOpenToday: () -> Void
    let onConnectHealth: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// The reveal on each appearance: title, then the energy hero (the
    /// segments draw in, the number counts up), then the rows.
    @State private var isRevealed = false
    /// The kcal the hero shows while counting.
    @State private var shownKcal: Double = 0

    var body: some View {
        // The page fits on one screen without scrolling where it can: with
        // Today's ring size and the roomy spacing, then tighter, then a
        // smaller ring, then without the ring.
        // Only past that, and at accessibility sizes, it scrolls. Open Today
        // stays docked at the bottom, so it is on screen at every text size.
        // A stack rather than a safe-area inset: the page ends above the
        // buttons and fades out there (a mask), so the dock needs no
        // background of its own over the gradient.
        VStack(spacing: 0) {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    scrolling(page(ring: nil, spacing: VESSSpacing.xl))
                } else {
                    ViewThatFits(in: .vertical) {
                        page(ring: VESSSize.heroRing, spacing: VESSSpacing.xl)
                        page(ring: VESSSize.heroRing, spacing: VESSSpacing.md)
                        page(ring: VESSSize.allSetRing, spacing: VESSSpacing.md)
                        page(ring: VESSSize.allSetRing, spacing: VESSSpacing.sm)
                        page(ring: nil, spacing: VESSSpacing.md)
                        page(ring: nil, spacing: VESSSpacing.sm)
                        scrolling(page(ring: nil, spacing: VESSSpacing.sm))
                    }
                    .frame(maxHeight: .infinity, alignment: .top)
                }
            }
            .vessFadeAboveDock()

            actions
                .padding(.horizontal, VESSSpacing.screenInset)
                .padding(.top, VESSSpacing.sm)
                .padding(.bottom, VESSSpacing.md)
        }
        // At accessibility sizes the text runs edge to edge and scrolls: the
        // blobs stay in the band at the top.
        .background {
            VESSBrandGradient(placement: dynamicTypeSize.isAccessibilitySize ? .topBand : .allSet)
                .ignoresSafeArea()
        }
        .animation(reveal(delay: 0), value: isRevealed)
        .onAppear {
            isRevealed = true
            // The segments draw in on their own springs (VESSSegmentRing);
            // the number counts with VESSNumberWithUnit's numeric text.
            // Reduce Motion: the ring and number fade in.
            shownKcal = energy ?? 0
        }
        // Once per appearance: back to the start for the next one.
        .onDisappear {
            isRevealed = false
            shownKcal = 0
        }
    }

    /// Title, energy hero and targets, `spacing` apart and inset by it at
    /// the top; at the bottom at least the fade above the dock, so the note
    /// is never under it.
    private func page(ring diameter: CGFloat?, spacing: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: spacing) {
            titleBlock
                .opacity(isRevealed ? 1 : 0)
            if let energy {
                hero(kcal: energy, ringDiameter: diameter)
                    .opacity(isRevealed ? 1 : 0)
                    .offset(y: isRevealed || reduceMotion ? 0 : VESSSpacing.xs)
                    .animation(reveal(delay: VESSMotion.rowStagger), value: isRevealed)
            }
            targets
            // At accessibility sizes it scrolls with the page; only Open
            // Today stays pinned.
            connectHealthButton
                .brandActionSlot(accessibility: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, VESSSpacing.screenInset)
        .padding(.top, spacing)
        .padding(.bottom, max(spacing, VESSDock.scrollFade))
    }

    private func scrolling(_ page: some View) -> some View {
        ScrollView { page }
            .scrollBounceBehavior(.basedOnSize)
    }

    private var titleBlock: some View {
        VStack(alignment: .center, spacing: VESSSpacing.xs) {
            Text(isWelcomeBack ? "Welcome back" : "All set")
                .vessTextStyle(.labelCaps)
                .foregroundStyle(VESSColor.secondaryText)
            Text(welcome)
                .vessTextStyle(.editorialL)
                .foregroundStyle(VESSColor.text)
                .accessibilityAddTraits(.isHeader)
            Text(isWelcomeBack
                 ? "Your answers and targets are back from your iCloud. Your log stays on the iPhone it was made on."
                 : "Your daily targets are ready. They're a starting point, not a rule.")
                .vessTextStyle(.bodyM)
                .foregroundStyle(VESSColor.secondaryText)
                .padding(.top, VESSSpacing.xxs)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
    }

    /// Daily energy, the one big number, inside Today's hero ring split
    /// into one segment per target (energy first). From larger text sizes
    /// on the number would crowd the ring, and where the page wouldn't fit
    /// on the screen there's no room for it, so the number stands alone.
    @ViewBuilder
    private func hero(kcal: Double, ringDiameter: CGFloat?) -> some View {
        if let diameter = ringDiameter, dynamicTypeSize < .xxxLarge {
            let lineWidth = VESSRing.lineWidth(diameter: diameter)
            ZStack {
                VESSSegmentRing(tints: AllSetTargets.rows(for: profile).map(hue),
                                lineWidth: lineWidth, isDrawn: isRevealed, delay: VESSMotion.rowStagger)
                heroText(kcal: kcal)
                    // The inner circle, less 16 pt.
                    .frame(maxWidth: diameter - 2 * lineWidth - VESSSpacing.md)
            }
            .frame(width: diameter, height: diameter)
            .frame(maxWidth: .infinity)
        } else {
            heroText(kcal: kcal)
        }
    }

    private func heroText(kcal: Double) -> some View {
        let number = VESSFormat.calories(kcal)
        let shown = VESSFormat.calories(shownKcal)
        return VStack(alignment: .center, spacing: VESSSpacing.xxs) {
            Text("Daily energy")
                .vessTextStyle(.labelCaps)
                .foregroundStyle(VESSColor.secondaryText)
            // "kcal" on the number's line, never under it: the line shrinks
            // to fit instead.
            VESSNumberWithUnit(String(localized: "\(shown)\u{00A0}kcal"), numbers: [shown], style: .display,
                               stacksAtAccessibilitySizes: false)
                // The target, never a number mid-count.
                .accessibilityLabel(Text(verbatim: String(localized: "\(number)\u{00A0}kcal")))
            // A restored profile's targets may have been set by hand.
            if !isWelcomeBack {
                Text("Estimated target")
                    .vessTextStyle(.caption)
                    .foregroundStyle(VESSColor.secondaryText)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("allSet.energy")
    }

    /// Protein, water and steps as three tiles in a row (stacked at
    /// accessibility sizes, or where a row of three doesn't fit), sleep as a
    /// card row under them, then the note. Each tile and row draws its own
    /// card, so the card fades and rises with it.
    private var targets: some View {
        let rows = AllSetTargets.rows(for: profile)
        let tiles = rows.filter { ring(for: $0).map { $0 != .sleep } ?? false }
        let sleep = rows.first { ring(for: $0) == .sleep }
        return VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
                // Flush with the tiles' leading edge, not inset as over cards.
                VESSSectionHeader(title: "Daily targets")
                    .vessRowStyle(.hairline)
                    .vessSentenceCaseHeaders()
                    .opacity(isRevealed ? 1 : 0)
                    .animation(reveal(delay: rowDelay(0)), value: isRevealed)
                if !tiles.isEmpty {
                    tileGroup(tiles)
                }
            }
            if let sleep {
                sleepRow(sleep)
                    .modifier(RowReveal(isRevealed: isRevealed, reduceMotion: reduceMotion,
                                        animation: reveal(delay: rowDelay(tiles.count + 1))))
            }
            // Steps and sleep are defaults, not estimates; sleep isn't in Goals.
            Text(isWelcomeBack
                 ? "Your targets as you left them. You can change them anytime."
                 : "Energy, protein and water are estimated from your answers. You can change your targets anytime.")
                .vessTextStyle(.caption)
                .foregroundStyle(VESSColor.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .padding(.top, VESSSpacing.xs)
                .opacity(isRevealed ? 1 : 0)
                .animation(reveal(delay: rowDelay(tiles.count + 2)), value: isRevealed)
        }
        .vessRowStyle(.cards)
    }

    @ViewBuilder
    private func tileGroup(_ tiles: [AllSetTargets.Kind]) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: VESSSpacing.xs) { tileViews(tiles) }
        } else {
            ViewThatFits(in: .horizontal) {
                // Equal heights: each tile fills the row's height.
                HStack(spacing: VESSSpacing.xs) { tileViews(tiles) }
                    .fixedSize(horizontal: false, vertical: true)
                VStack(spacing: VESSSpacing.xs) { tileViews(tiles) }
            }
        }
    }

    /// The tiles, one after another in the reveal.
    private func tileViews(_ tiles: [AllSetTargets.Kind]) -> some View {
        ForEach(Array(tiles.enumerated()), id: \.offset) { index, row in
            if let ring = ring(for: row) {
                VESSTargetTile(systemImage: ring.symbol, metric: ring.metric,
                               value: value(row, style: .displayS), label: title(row))
                    .modifier(RowReveal(isRevealed: isRevealed, reduceMotion: reduceMotion,
                                        animation: reveal(delay: rowDelay(index + 1))))
            }
        }
    }

    /// Sleep, full width, with Today's moon in the sleep hue (dropped at
    /// accessibility sizes, as row icons are).
    private func sleepRow(_ row: AllSetTargets.Kind) -> some View {
        VESSRow(title: title(row), leading: {
            if !dynamicTypeSize.isAccessibilitySize {
                VESSRowIcon(systemImage: TodayRing.sleep.symbol, tint: TodayRing.sleep.metric.tint)
            }
        }, trailing: {
            value(row, style: .numberRow)
        })
        .accessibilityElement(children: .combine)
        .vessRowCardBackground()
    }

    private var actions: some View {
        VStack(spacing: VESSSpacing.xs) {
            Button("Open Today", action: onOpenToday)
                .buttonStyle(.vessPrimary)
                .accessibilityIdentifier("allSet.openToday")
            connectHealthButton
                .brandActionSlot(accessibility: false)
        }
    }

    @ViewBuilder
    private var connectHealthButton: some View {
        if showsConnectHealth {
            Button("Connect Apple Health first", action: onConnectHealth)
                .buttonStyle(.brandText)
                .accessibilityIdentifier("allSet.connectHealth")
        }
    }

    // MARK: Reveal

    /// The spring, `delay` late; under Reduce Motion the fade, all at once.
    private func reveal(delay: Double) -> Animation {
        reduceMotion ? VESSMotion.fade : VESSMotion.spring.delay(delay)
    }

    /// Once the arc is under way, `revealStagger` apart (header, rows,
    /// note), never more than eight steps in.
    private func rowDelay(_ index: Int) -> Double {
        VESSMotion.revealDelay + VESSMotion.revealStagger * Double(min(index, 7))
    }

    // MARK: Values

    private var energy: Double? {
        for row in AllSetTargets.rows(for: profile) {
            if case .energy(let kcal) = row { return kcal }
        }
        return nil
    }

    private var welcome: LocalizedStringResource {
        if let name = AllSetTargets.firstName(profile.name) {
            return isWelcomeBack ? "Welcome back, \(name)." : "Welcome, \(name)."
        }
        return isWelcomeBack ? "Welcome back." : "Welcome."
    }

    private func title(_ row: AllSetTargets.Kind) -> Text {
        switch row {
        case .energy: Text("Energy")
        case .protein: Text("Protein")
        case .water: Text("Water")
        case .steps: Text("Steps")
        case .sleep: Text("Sleep")
        }
    }

    /// A target's segment hue: its Today ring's, as on the tiles.
    private func hue(_ row: AllSetTargets.Kind) -> Color {
        (ring(for: row) ?? .energy).metric.tint
    }

    /// Today's ring for a target: its icon and hue.
    private func ring(for row: AllSetTargets.Kind) -> TodayRing? {
        switch row {
        case .energy: nil
        case .protein: .protein
        case .water: .water
        case .steps: .steps
        case .sleep: .sleep
        }
    }

    /// The whole localised phrase, with its numbers set large.
    private func value(_ row: AllSetTargets.Kind, style: VESSTextStyle) -> VESSNumberWithUnit {
        switch row {
        case .energy(let kcal):
            let number = VESSFormat.calories(kcal)
            return VESSNumberWithUnit(String(localized: "\(number)\u{00A0}kcal"), number: number, style: style)
        case .protein(let grams):
            let number = VESSFormat.grams(grams)
            return VESSNumberWithUnit(String(localized: "\(number)\u{00A0}g"), number: number, style: style)
        case .water(let milliliters):
            let number = VESSFormat.liters(fromMilliliters: milliliters)
            return VESSNumberWithUnit(String(localized: "\(number)\u{00A0}L"), number: number, style: style)
        case .steps(let steps):
            // The number alone ("8 000"): the tile's label already says Steps.
            // VESSFormat's grouping, as the other rows.
            let number = VESSFormat.steps(Double(steps))
            return VESSNumberWithUnit(number, number: number, style: style)
        case .sleep(let minutes):
            // "8 h" for whole hours, "7 h 30" otherwise.
            let hours = (minutes / 60).formatted()
            if minutes % 60 == 0 {
                return VESSNumberWithUnit(String(localized: "\(hours)\u{00A0}h"), number: hours, style: style)
            }
            let rest = (minutes % 60).formatted(.number.precision(.integerLength(2)))
            return VESSNumberWithUnit(VESSFormat.duration(minutes: Double(minutes)), numbers: [hours, rest], style: style)
        }
    }
}

/// A target row fades in and rises `VESSMotion.rowRise`; under Reduce
/// Motion it only fades.
private struct RowReveal: ViewModifier {
    let isRevealed: Bool
    let reduceMotion: Bool
    let animation: Animation

    func body(content: Content) -> some View {
        content
            .opacity(isRevealed ? 1 : 0)
            .offset(y: isRevealed || reduceMotion ? 0 : VESSMotion.rowRise)
            .animation(animation, value: isRevealed)
    }
}

#if DEBUG
#Preview("B03 Light") {
    if let profile = LocalStore.preview().profile {
        AllSetView(profile: profile, showsConnectHealth: true, onOpenToday: {}, onConnectHealth: {})
            .preferredColorScheme(.light)
    }
}

#Preview("B03 Dark") {
    if let profile = LocalStore.preview().profile {
        AllSetView(profile: profile, showsConnectHealth: true, onOpenToday: {}, onConnectHealth: {})
            .preferredColorScheme(.dark)
    }
}
#endif

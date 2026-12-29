import SwiftUI

/// B03, once, right after onboarding, on the brand gradient: the targets
/// that were set, then Open Today, or Connect Apple Health first (hidden
/// once Health is connected or where there's no Health). R06's structure: a centred
/// kicker, title and kcal hero, the targets as card rows, the note centred
/// under them. The hero sits in an open arc that sweeps in once per
/// appearance (all-set-target-ready.png); the arc is the target itself, not
/// progress. No macro shares, no goal date: nothing UMEVA didn't calculate.
struct AllSetView: View {
    let profile: UserProfile
    /// Restored from the user's iCloud: "Welcome back" and the targets.
    var isWelcomeBack = false
    let showsConnectHealth: Bool
    let onOpenToday: () -> Void
    let onConnectHealth: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// The reveal on each appearance: title, then the energy hero (the arc
    /// sweeps, the number counts up), then the rows.
    @State private var isRevealed = false
    /// The arc's sweep, 0...1, and the kcal the hero shows while counting.
    @State private var gaugeProgress: Double = 0
    @State private var shownKcal: Double = 0

    var body: some View {
        // The content scrolls; Open Today stays docked at the bottom, so it
        // is on screen at every text size. A stack rather than a safe-area
        // inset: the scroll view ends above the buttons and fades out there
        // (a mask), so the dock needs no background of its own over the
        // gradient.
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: VESSSpacing.xl) {
                    titleBlock
                        .opacity(isRevealed ? 1 : 0)
                    if let energy {
                        hero(kcal: energy)
                            .opacity(isRevealed ? 1 : 0)
                            .offset(y: isRevealed || reduceMotion ? 0 : VESSSpacing.xs)
                            .animation(reveal(delay: VESSMotion.rowStagger), value: isRevealed)
                    }
                    targets
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, VESSSpacing.screenInset)
                .padding(.top, VESSSpacing.huge)
                .padding(.bottom, VESSSpacing.xl)
            }
            .scrollBounceBehavior(.basedOnSize)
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
            // The arc animates on its own spring (below); the number counts
            // with VESSNumberWithUnit's numeric text. Reduce Motion: both
            // are simply there, and the hero fades in.
            gaugeProgress = 1
            shownKcal = energy ?? 0
        }
        // Once per appearance: back to the start for the next one.
        .onDisappear {
            isRevealed = false
            gaugeProgress = 0
            shownKcal = 0
        }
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

    /// Daily energy, the one big number, inside the open arc. From larger
    /// text sizes on the number would crowd the arc, so it stands alone.
    @ViewBuilder
    private func hero(kcal: Double) -> some View {
        if dynamicTypeSize >= .xxxLarge {
            heroText(kcal: kcal)
        } else {
            let diameter = VESSSize.heroRing
            let lineWidth = VESSRing.lineWidth(diameter: diameter)
            ZStack {
                VESSGaugeArc(progress: gaugeProgress, tint: VESSMetricKind.fuel.tint, lineWidth: lineWidth)
                    .animation(reduceMotion ? nil : VESSMotion.ringSweep, value: gaugeProgress)
                heroText(kcal: kcal)
                    // The inner circle, less 16 pt.
                    .frame(maxWidth: diameter - 2 * lineWidth - VESSSpacing.md)
            }
            .frame(width: diameter, height: diameter)
            // Only as tall as the arc: its open bottom takes no extra room.
            .frame(height: VESSGauge.height(diameter: diameter, lineWidth: lineWidth), alignment: .top)
            .frame(maxWidth: .infinity)
        }
    }

    private func heroText(kcal: Double) -> some View {
        let number = VESSFormat.calories(kcal)
        let shown = VESSFormat.calories(shownKcal)
        return VStack(alignment: .center, spacing: VESSSpacing.xxs) {
            Text("Daily energy")
                .vessTextStyle(.labelCaps)
                .foregroundStyle(VESSColor.secondaryText)
            VESSNumberWithUnit(String(localized: "\(shown)\u{00A0}kcal"), number: shown, style: .display)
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

    /// Protein, water, steps and sleep as card rows. Each row draws its own
    /// card, so the card fades and rises with it.
    private var targets: some View {
        let rows = AllSetTargets.rows(for: profile).filter { if case .energy = $0 { false } else { true } }
        return VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            // Header and rows together, in the card-row style.
            VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
                VESSSectionHeader(title: "Daily targets")
                    .opacity(isRevealed ? 1 : 0)
                    .animation(reveal(delay: rowDelay(0)), value: isRevealed)
                VESSRowGroup {
                    ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                        VESSRow(title: title(row)) {
                            value(row)
                        }
                        .accessibilityElement(children: .combine)
                        .vessRowCardBackground()
                        .modifier(RowReveal(isRevealed: isRevealed, reduceMotion: reduceMotion,
                                            animation: reveal(delay: rowDelay(index + 1))))
                        .containerValue(\.vessDrawsOwnRowCard, true)
                    }
                }
            }
            .vessRowStyle(.cards)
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
                .animation(reveal(delay: rowDelay(rows.count + 1)), value: isRevealed)
        }
    }

    private var actions: some View {
        VStack(spacing: VESSSpacing.xs) {
            Button("Open Today", action: onOpenToday)
                .buttonStyle(.vessPrimary)
                .accessibilityIdentifier("allSet.openToday")
            if showsConnectHealth {
                Button("Connect Apple Health first", action: onConnectHealth)
                    .buttonStyle(.brandText)
                    .accessibilityIdentifier("allSet.connectHealth")
            }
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

    /// The whole localised phrase, with its numbers set large.
    private func value(_ row: AllSetTargets.Kind) -> VESSNumberWithUnit {
        switch row {
        case .energy(let kcal):
            let number = VESSFormat.calories(kcal)
            return VESSNumberWithUnit(String(localized: "\(number)\u{00A0}kcal"), number: number, style: .numberRow)
        case .protein(let grams):
            let number = VESSFormat.grams(grams)
            return VESSNumberWithUnit(String(localized: "\(number)\u{00A0}g"), number: number, style: .numberRow)
        case .water(let milliliters):
            let number = VESSFormat.liters(fromMilliliters: milliliters)
            return VESSNumberWithUnit(String(localized: "\(number)\u{00A0}L"), number: number, style: .numberRow)
        case .steps(let steps):
            // The number alone ("8 000"): the row title already says Steps.
            // VESSFormat's grouping, as the other rows.
            let number = VESSFormat.steps(Double(steps))
            return VESSNumberWithUnit(number, number: number, style: .numberRow)
        case .sleep(let minutes):
            // "8 h" for whole hours, "7 h 30" otherwise.
            let hours = (minutes / 60).formatted()
            if minutes % 60 == 0 {
                return VESSNumberWithUnit(String(localized: "\(hours)\u{00A0}h"), number: hours, style: .numberRow)
            }
            let rest = (minutes % 60).formatted(.number.precision(.integerLength(2)))
            return VESSNumberWithUnit(VESSFormat.duration(minutes: Double(minutes)), numbers: [hours, rest], style: .numberRow)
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

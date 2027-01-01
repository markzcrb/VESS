import SwiftUI
import UIKit

/// Content that sits on the strong part of the screen's top band
/// (`VESSSectionGradient`) at rest: a screen's header and hero block
/// (Wave 10, 2027-01-01, Mark). In Light the band is too strong for the
/// grey inks, so there `secondaryText`, `tertiaryText` and `accent` resolve
/// to `text`; `warningText`, `statusOptimalText` and `alcohol` take darker
/// shades that keep their meaning (4.5:1 for the texts, 3:1 for the alcohol
/// marks); and a hero ring takes its section's darker arc
/// (`VESSSectionGradient.ringArc`). Dark, and everything off the band, keep
/// their colours.
///
/// Set it on whole blocks, not on pixel positions: at accessibility sizes
/// the block moves down with its content and keeps the flag. Content that
/// scrolls up through the band later keeps its grey ink (accepted).
extension View {
    /// Nothing on a screen without a band (`.plain`, the Add sheet), or
    /// when `isOnBand` is false.
    func vessOnBand(_ isOnBand: Bool = true) -> some View {
        modifier(VESSOnBandModifier(isOnBand: isOnBand))
    }
}

private struct VESSOnBandModifier: ViewModifier {
    let isOnBand: Bool
    @Environment(\.vessScreenBand) private var band

    func body(content: Content) -> some View {
        content.environment(\.vessOnBand, isOnBand && band != .plain)
    }
}

/// The trait behind `vessOnBand`, so the dynamic text colours in
/// `VESSColor` can resolve against it.
struct VESSOnBandTrait: UITraitDefinition {
    static let defaultValue = false
    static let affectsColorAppearance = true
}

struct VESSOnBandKey: UITraitBridgedEnvironmentKey {
    static let defaultValue = false

    static func read(from traitCollection: UITraitCollection) -> Bool {
        traitCollection[VESSOnBandTrait.self]
    }

    static func write(to mutableTraits: inout any UIMutableTraits, value: Bool) {
        mutableTraits[VESSOnBandTrait.self] = value
    }
}

extension EnvironmentValues {
    /// True inside a block set with `vessOnBand()`.
    var vessOnBand: Bool {
        get { self[VESSOnBandKey.self] }
        set { self[VESSOnBandKey.self] = newValue }
    }

    /// The band the screen draws (`vessScreenBackground`), for a hero ring's
    /// arc on it. Moves no colour by itself.
    @Entry var vessScreenBand: VESSSectionGradient = .plain
}

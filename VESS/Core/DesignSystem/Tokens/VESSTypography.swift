import SwiftUI

/// VESS type scale. SF Pro everywhere, monospaced digits for numbers, and the
/// system serif (New York) for editorial lines, at most one per screen.
///
/// Every style scales with Dynamic Type relative to a system text style, up
/// to AX5. Tracking is a percentage of the font size, as in the design.
enum VESSTextStyle: CaseIterable {
    // MARK: Redesign scale

    /// A stat or summary headline number, such as "1 963" on a summary.
    /// SF Pro Rounded Heavy, tabular. Not for Today, whose styles are locked.
    case display
    /// A stat card's number, such as "11 570" on a My statistics card.
    case displayS
    /// Hero ring value, such as "78".
    case displayHero
    /// A countdown inside a ring, such as the rest timer's "1:12" (W02).
    case displayTimer
    /// A workout's running clock, such as W01's "32:15". SF Pro Rounded.
    /// Callers cap it at `.accessibility2` and keep it on one line.
    case timerHero
    /// A clock in a docked bar, such as W01's rest countdown "1:43". SF Pro Rounded.
    case timerBar
    /// A stat tile's value, such as W01's "480 kg": the hero clock's SF Pro Rounded Heavy.
    case statValue
    /// A My statistics card's number, such as "11 570" on You. SF Pro Rounded.
    case statCardValue
    /// The unit beside it, such as "steps": near the number's size but
    /// regular weight in `statUnitText`, so it reads paler. SF Pro Rounded.
    case statCardUnit
    /// The unit a size down, where value and unit would otherwise wrap in a
    /// half-width tile (and at accessibility sizes).
    case statCardUnitCompact
    /// Large values, such as "312" on Food detail.
    case displayL
    /// Medium values, such as "1,840" on Today's intake.
    case displayM
    /// The one big input on an onboarding question, such as the name or
    /// "29" years (outsiders-1/2): SF Pro Bold, tabular.
    case inputHero
    /// Greetings and sheet titles, such as "Good evening, Mark".
    case titleL
    /// A small floating sheet's large leading title, such as "Calories".
    case sheetTitle
    /// Values in metric rows, such as "108 g".
    case numberRow
    /// Small values, such as "620" kcal or strip ring values.
    case numberS
    case bodyM
    case bodyMStrong
    case bodyS
    case caption
    /// Tracked caps labels, such as "ENERGY".
    case labelCaps
    case labelCapsS
    /// A prominent section heading in primary ink, such as You's "MY STATISTICS".
    case labelCapsStrong
    /// A small disclosure chevron beside caps labels, such as on a stat card.
    case chevronS
    /// Tracked caps link, such as "BREAK DOWN MY DAY".
    case labelCapsLink
    /// A card row's title, such as "Language" (`settings-rows.png`).
    case rowCardTitle
    /// A card row's value on the right, such as "English", in secondary grey.
    case rowCardValue
    /// A card row's second line, such as "Access for your coach".
    case rowCardSubtitle
    /// A card row's thin chevron (about 6 pt wide, as in `settings-rows.png`).
    case rowCardChevron
    /// Today's meal card: the meal's name, a step above a card row title.
    case mealRowTitle
    /// Today's meal card: the kcal number, larger than its name.
    case mealRowValue
    /// A section header over card rows, sentence case in primary ink, such as "General".
    case sectionHeader
    /// The screen's one editorial line, such as "A steady day.".
    case editorialL
    case editorialM

    // MARK: Legacy names
    // Mapped onto the scale above until each screen is migrated. Deprecated:
    // each is removed as its screens are rebuilt (design overhaul Phases 2–6).

    /// Deprecated, do not use in new code: `dayWord`, `heroTitle` → `editorialL`;
    /// `detailTitle` → `titleL`; `sectionTitle`, `badge` → `labelCaps`;
    /// `rowTitle`, `metric`, `metricInline` → `bodyMStrong`; `body` → `bodyM`;
    /// `secondary` → `bodyS`; `label` → `caption`; `metricHero` → `display`;
    /// `metricLarge` → `displayS`.
    case dayWord, heroTitle, detailTitle, sectionTitle, rowTitle, body
    case secondary, label, badge, metricHero, metricLarge, metric, metricInline

    struct Spec {
        let size: CGFloat
        let weight: Font.Weight
        let trackingPercent: CGFloat
        /// Line height in points at the base size; `nil` uses the default.
        let lineHeight: CGFloat?
        let relativeTo: Font.TextStyle
        var serif = false
        var rounded = false
        var uppercase = false
        var numeric = false

        /// The font at `size` (already scaled for Dynamic Type).
        func font(size: CGFloat) -> Font {
            let font = Font.system(size: size, weight: weight, design: serif ? .serif : (rounded ? .rounded : .default))
            return numeric ? font.monospacedDigit() : font
        }
    }

    var spec: Spec {
        switch self {
        case .display: Spec(size: 48, weight: .heavy, trackingPercent: -2, lineHeight: nil, relativeTo: .largeTitle, rounded: true, numeric: true)
        case .displayS: Spec(size: 28, weight: .heavy, trackingPercent: -1.5, lineHeight: nil, relativeTo: .title, rounded: true, numeric: true)
        case .displayHero: Spec(size: 76, weight: .bold, trackingPercent: -3, lineHeight: nil, relativeTo: .largeTitle, numeric: true)
        case .displayTimer: Spec(size: 60, weight: .bold, trackingPercent: -3, lineHeight: nil, relativeTo: .largeTitle, numeric: true)
        case .timerHero: Spec(size: 64, weight: .heavy, trackingPercent: -2, lineHeight: nil, relativeTo: .largeTitle, rounded: true, numeric: true)
        case .statValue: Spec(size: 22, weight: .heavy, trackingPercent: -1, lineHeight: nil, relativeTo: .title2, rounded: true, numeric: true)
        case .statCardValue: Spec(size: 25, weight: .bold, trackingPercent: -1.5, lineHeight: nil, relativeTo: .title2, rounded: true, numeric: true)
        case .statCardUnit: Spec(size: 23, weight: .regular, trackingPercent: -0.5, lineHeight: nil, relativeTo: .title2, rounded: true)
        case .statCardUnitCompact: Spec(size: 20, weight: .regular, trackingPercent: -0.5, lineHeight: nil, relativeTo: .title2, rounded: true)
        case .timerBar: Spec(size: 28, weight: .bold, trackingPercent: -1, lineHeight: nil, relativeTo: .title, rounded: true, numeric: true)
        case .displayL: Spec(size: 48, weight: .bold, trackingPercent: -2, lineHeight: nil, relativeTo: .largeTitle, numeric: true)
        case .displayM: Spec(size: 32, weight: .semibold, trackingPercent: -1.5, lineHeight: nil, relativeTo: .title, numeric: true)
        case .inputHero: Spec(size: 40, weight: .bold, trackingPercent: -2, lineHeight: nil, relativeTo: .largeTitle, numeric: true)
        case .titleL: Spec(size: 22, weight: .semibold, trackingPercent: -0.5, lineHeight: nil, relativeTo: .title2)
        case .sheetTitle: Spec(size: 28, weight: .bold, trackingPercent: -1, lineHeight: nil, relativeTo: .title)
        case .numberRow: Spec(size: 19, weight: .semibold, trackingPercent: -0.5, lineHeight: nil, relativeTo: .title3, numeric: true)
        case .numberS: Spec(size: 15, weight: .semibold, trackingPercent: -0.2, lineHeight: nil, relativeTo: .subheadline, numeric: true)
        case .bodyM: Spec(size: 16, weight: .regular, trackingPercent: -0.2, lineHeight: 22, relativeTo: .body)
        case .bodyMStrong: Spec(size: 16, weight: .semibold, trackingPercent: -0.2, lineHeight: 22, relativeTo: .body)
        case .bodyS: Spec(size: 14, weight: .regular, trackingPercent: -0.1, lineHeight: 19, relativeTo: .subheadline)
        case .caption: Spec(size: 12, weight: .regular, trackingPercent: 0, lineHeight: 16, relativeTo: .caption, numeric: true)
        case .labelCaps: Spec(size: 12, weight: .semibold, trackingPercent: 9, lineHeight: nil, relativeTo: .caption, uppercase: true)
        case .labelCapsS: Spec(size: 10.5, weight: .semibold, trackingPercent: 10, lineHeight: nil, relativeTo: .caption2, uppercase: true)
        case .labelCapsStrong: Spec(size: 13, weight: .bold, trackingPercent: 3, lineHeight: nil, relativeTo: .footnote, uppercase: true)
        case .chevronS: Spec(size: 12, weight: .semibold, trackingPercent: 0, lineHeight: nil, relativeTo: .caption)
        case .labelCapsLink: Spec(size: 12, weight: .bold, trackingPercent: 10, lineHeight: nil, relativeTo: .caption, uppercase: true)
        case .rowCardTitle: Spec(size: 17, weight: .semibold, trackingPercent: -0.2, lineHeight: nil, relativeTo: .body)
        case .rowCardValue: Spec(size: 17, weight: .semibold, trackingPercent: -0.2, lineHeight: nil, relativeTo: .body, numeric: true)
        case .rowCardSubtitle: Spec(size: 14, weight: .regular, trackingPercent: -0.1, lineHeight: 19, relativeTo: .subheadline)
        case .mealRowTitle: Spec(size: 19, weight: .semibold, trackingPercent: -0.3, lineHeight: nil, relativeTo: .title3)
        case .mealRowValue: Spec(size: 22, weight: .semibold, trackingPercent: -0.5, lineHeight: nil, relativeTo: .title2, numeric: true)
        case .rowCardChevron: Spec(size: 13, weight: .regular, trackingPercent: 0, lineHeight: nil, relativeTo: .footnote)
        case .sectionHeader: Spec(size: 17, weight: .bold, trackingPercent: -0.5, lineHeight: nil, relativeTo: .headline)
        case .editorialL: Spec(size: 30, weight: .regular, trackingPercent: -1, lineHeight: 34, relativeTo: .title, serif: true)
        case .editorialM: Spec(size: 24, weight: .regular, trackingPercent: -0.5, lineHeight: 29, relativeTo: .title2, serif: true)

        case .heroTitle, .dayWord: VESSTextStyle.editorialL.spec
        case .detailTitle: VESSTextStyle.titleL.spec
        case .sectionTitle: VESSTextStyle.labelCaps.spec
        case .rowTitle: VESSTextStyle.bodyMStrong.spec
        case .body: VESSTextStyle.bodyM.spec
        case .secondary: VESSTextStyle.bodyS.spec
        case .label: VESSTextStyle.caption.spec
        case .badge: VESSTextStyle.labelCapsS.spec
        case .metricHero: VESSTextStyle.displayL.spec
        case .metricLarge: VESSTextStyle.displayM.spec
        case .metric: VESSTextStyle.numberRow.spec
        case .metricInline: VESSTextStyle.numberS.spec
        }
    }

    /// Default color. `nil` lets the caller's `foregroundStyle` apply.
    var defaultColor: Color? {
        switch self {
        case .secondary, .label, .sectionTitle: VESSColor.secondaryText
        case .dayWord, .heroTitle, .detailTitle, .rowTitle, .body, .badge,
             .metricHero, .metricLarge, .metric, .metricInline: VESSColor.text
        default: nil
        }
    }
}

extension View {
    /// Applies a VESS text style: font, tracking, line height, case and digits.
    ///
    ///     Text("Fuel").vessTextStyle(.labelCaps).foregroundStyle(VESSColor.text)
    func vessTextStyle(_ style: VESSTextStyle) -> some View {
        modifier(VESSTextStyleModifier(style: style))
    }
}

private struct VESSTextStyleModifier: ViewModifier {
    let style: VESSTextStyle
    @ScaledMetric private var size: CGFloat
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(style: VESSTextStyle) {
        self.style = style
        _size = ScaledMetric(wrappedValue: style.spec.size, relativeTo: style.spec.relativeTo)
    }

    func body(content: Content) -> some View {
        let spec = style.spec
        let font = spec.font(size: size)
        // Extra leading beyond the font's natural line height (about 1.19 × size).
        let scale = size / spec.size
        let leading = spec.lineHeight.map { max(0, $0 * scale - size * 1.19) } ?? 0
        // At accessibility sizes tracked caps read as plain sentence case.
        let isCaps = spec.uppercase && !dynamicTypeSize.isAccessibilitySize
        let tracking = spec.uppercase && !isCaps ? 0 : size * spec.trackingPercent / 100

        // The case is applied first so layout measures the uppercase glyphs.
        return content
            .textCase(isCaps ? .uppercase : nil)
            .font(font)
            .tracking(tracking)
            .lineSpacing(leading)
            .modifier(OptionalForeground(color: style.defaultColor))
    }
}

private struct OptionalForeground: ViewModifier {
    let color: Color?

    func body(content: Content) -> some View {
        if let color {
            content.foregroundStyle(color)
        } else {
            content
        }
    }
}

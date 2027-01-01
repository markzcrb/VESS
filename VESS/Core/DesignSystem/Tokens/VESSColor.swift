import SwiftUI

/// Semantic color palette for VESS.
///
/// Every color is defined in `Assets.xcassets/Colors` with light and dark
/// variants, so views never hard-code hex values. Values follow the
/// dark-first redesign (`Redesign/VessDesignSystem/Theme/VessColor.swift`).
///
/// Colour is data: metric hues appear only on rings, bars, deltas and
/// metric icons. Everything else is greyscale; links and CTAs use `accent`.
enum VESSColor {
    // MARK: Surfaces

    /// App canvas.
    static let background = Color(.vessBackground)
    /// Cards, sheets and grouped content.
    static let card = Color(.vessCard)
    /// Raised controls: inputs, chips, quiet buttons, thumbnails.
    static let fill = Color(.vessFill)
    /// Recessed areas, such as the legend chip.
    static let sunken = Color(.vessSunken)
    /// Hairlines and inset separators.
    static let divider = Color(.vessDivider)
    /// Stronger outlines and the selected segment.
    static let borderStrong = Color(.vessBorderStrong)

    // MARK: Text

    static let text = Color(.vessText)
    /// `text` in Light inside a `vessOnBand()` block (Wave 10).
    static let secondaryText = onBand(.vessSecondaryText)
    /// Tertiary text. At least 4.5:1 on every background in both modes;
    /// `text` in Light inside a `vessOnBand()` block (Wave 10).
    static let tertiaryText = onBand(.vessTertiaryText)
    /// Axis ticks, dividers and other marks. Never use for text.
    static let decorative = Color(.vessDecorative)
    /// A stat card's unit ("steps", "kcal"): paler than `secondaryText`,
    /// still 4.70:1 (Light) and 4.66:1 (Dark) on `card`. Tertiary text with a
    /// fifth of the decorative ink, mixed in sRGB.
    static let statUnitText = tertiaryText.mix(with: decorative, by: 0.2, in: .device)

    // MARK: Accent

    /// Link accent: links, CTAs and selected text. `text` in Light inside
    /// a `vessOnBand()` block (Wave 10).
    static let accent = onBand(.vessAccent)

    // MARK: Brand (UMEVA brand screens only: launch, first launch, welcomes)

    static let brandPearl = Color(.brandPearl)
    static let brandStone = Color(.brandStone)
    static let brandInk = Color(.brandInk)
    static let brandInkSoft = Color(.brandInkSoft)
    static let brandGraphite = Color(.brandGraphite)
    static let brandPearlSoft = Color(.brandPearlSoft)
    /// The launch screen: pearl in Light, graphite in Dark.
    static let launchBackground = Color(.launchBackground)
    /// Primary button and selected chip fill.
    static let accentFill = Color(.vessAccentFill)
    /// Content on `accentFill`.
    static let onAccent = Color(.vessOnAccent)
    /// Soft link tint for selected states.
    static let accentSoft = Color(.vessAccentSoft)
    /// Neutral raised surface for notes and selected option rows.
    static let accentPale = Color(.vessAccentPale)
    /// VESS sage. Brand assets only (wordmark, welcome), never UI chrome.
    static let brandSage = Color(.vessBrandSage)

    // MARK: Chat

    /// The user's chat bubble: `fill` in Dark, a step lighter than Coach's
    /// `card`; in Light the `divider` ink (8 % black, about 1.2:1 on the
    /// background and about the same over the screen's top band), since `fill`
    /// there is about 1.05:1. Text on it is `text`.
    static let bubbleUser = dynamic(dark: .vessFill, light: .vessDivider)
    /// Coach's bubble: the `card` surface in both modes (dark in Dark, white
    /// in Light), so answers read as calm cards rather than a bright block.
    /// Text on it is `text`. Its own name, so a card colour change doesn't
    /// recolour the chat.
    static let bubbleCoach = Color(.vessCard)

    /// `resource`, except in Light on the top band (`vessOnBand()`), where
    /// the grey and accent inks don't keep 4.5:1: there it is `text`.
    /// `onBandResource` (Light; its Dark value is the token's own) for the
    /// coloured inks that keep their meaning on the band.
    private static func onBand(_ resource: ColorResource, onBandResource: ColorResource = .vessText) -> Color {
        // Made once; the closure only picks one per resolve.
        let base = UIColor(resource: resource)
        let band = UIColor(resource: onBandResource)
        return Color(UIColor { traits in
            let isOnBand = traits[VESSOnBandTrait.self] && traits.userInterfaceStyle != .dark
            return (isOnBand ? band : base).resolvedColor(with: traits)
        })
    }

    private static func dynamic(dark: ColorResource, light: ColorResource) -> Color {
        Color(UIColor { traits in
            UIColor(resource: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }

    // MARK: Metrics
    // Rings, bars, deltas and metric icons only. Values are always also shown as text.

    static let calories = Color(.vessCalories)
    static let protein = Color(.vessProtein)
    static let carbs = Color(.vessCarbs)
    static let fat = Color(.vessFat)
    static let water = Color(.vessWater)
    static let activity = Color(.vessActivity)
    /// Cycle tracking: logged and estimated period days, the cycle ring.
    static let cycle = Color(.vessCycle)
    /// Sleep (H01): the ring, stage bars, the hub icon.
    static let sleep = Color(.vessSleep)
    /// Heart (H02): the ring, range bars, the hub icon.
    static let heart = Color(.vessHeart)
    /// Alcohol (A01): the day strip and the weekly bars. Never a ring or a goal.
    /// On the band (`vessOnBand()`, Light) a darker shade that keeps 3:1
    /// on the alcohol band (Wave 10).
    static let alcohol = onBand(.vessAlcohol, onBandResource: .vessAlcoholOnBand)

    // MARK: Status

    static let statusOptimal = Color(.vessStatusOptimal)
    /// The optimal green for text (tags, kickers): darker in Light so it
    /// reaches 4.5:1 on its tint; the same as `statusOptimal` in Dark.
    /// On the band (`vessOnBand()`, Light) a darker green that keeps 4.5:1
    /// there (Wave 10).
    static let statusOptimalText = onBand(.vessStatusOptimalText, onBandResource: .vessStatusOptimalTextOnBand)
    static let statusSufficient = Color(.vessStatusSufficient)
    static let statusPoor = Color(.vessStatusPoor)
    /// Soon: dots and lines.
    static let warning = Color(.vessWarning)
    /// Soon: text on `warningTint`.
    /// On the band (`vessOnBand()`, Light) a darker amber that keeps 4.5:1
    /// there (Wave 10).
    static let warningText = onBand(.vessWarningText, onBandResource: .vessWarningTextOnBand)
    static let warningTint = Color(.vessWarningTint)
    /// Now (expires today, expired): text on `criticalTint`. Use rarely.
    static let criticalText = Color(.vessCriticalText)
    static let criticalTint = Color(.vessCriticalTint)

    // MARK: Swipe actions

    /// The round Delete button behind a swiped row (`VESSSwipeActions`).
    /// Symbols on it use `onActionFill` (at least 4:1 in both modes).
    static let criticalFill = Color(.vessCriticalFill)
    /// Any other swipe action that deletes nothing ("Remove" from Favourites).
    static let actionFill = Color(.vessActionFill)
    /// Symbols on `criticalFill` and `actionFill`: white in both modes.
    static let onActionFill = Color(.vessOnActionFill)

    // MARK: Charts

    static let chartTrack = Color(.vessChartTrack)
    static let chartGuide = Color(.vessChartGuide)
    static let chartMuted = Color(.vessChartMuted)
    /// A marked line chart's data line and earlier markers: tertiary ink at
    /// 75 %, 3.25:1 (Light) and 3.50:1 (Dark) on `card`, so the data reads
    /// above its dashed goal line.
    static let chartLine = tertiaryText.opacity(0.75)
    /// A muscle group W01's muscle map counts only through "Full body":
    /// the activity hue, softer (the figure and the list beside it).
    static let muscleFullBody = activity.opacity(0.45)
    /// A dashed goal or guide line over a mini chart: separator-strength
    /// ink, visible in both modes but quieter than the data. (`chartGuide`
    /// stays for grid lines; on its own it all but vanishes in Light.)
    static let chartGoal = decorative

    // MARK: Section gradients (`VESSSectionGradient`)
    // An approved palette addition (Wave 9, 2026-12-31, Mark): the soft blob
    // at the top of a section's screens. Light is Mark's hue; Dark the same
    // hue at 55 % brightness. Never on rings, bars or charts: those keep the
    // metric hues.

    static let sectionSleep = Color(.vessSectionSleep)
    static let sectionHeart = Color(.vessSectionHeart)
    static let sectionStress = Color(.vessSectionStress)
    static let sectionSteps = Color(.vessSectionSteps)
    static let sectionWorkout = Color(.vessSectionWorkout)
    static let sectionHydration = Color(.vessSectionHydration)
    static let sectionCaffeine = Color(.vessSectionCaffeine)
    static let sectionAlcohol = Color(.vessSectionAlcohol)
    static let sectionSober = Color(.vessSectionSober)
    static let sectionCycle = Color(.vessSectionCycle)
    static let sectionEnergy = Color(.vessSectionEnergy)

    // MARK: Hero ring arcs on a section band (`VESSSectionGradient.ringArc`)
    // Wave 10 (2027-01-01, Mark): in Light the stronger bands leave the
    // metric hue under 3:1, so a hero ring on its band (`vessOnBand()`)
    // takes a darker arc. Dark is the metric hue unchanged.

    static let ringArcSleep = Color(.vessRingArcSleep)
    static let ringArcHeart = Color(.vessRingArcHeart)
    static let ringArcStress = Color(.vessRingArcStress)
    static let ringArcWorkout = Color(.vessRingArcWorkout)
    static let ringArcHydration = Color(.vessRingArcHydration)
    static let ringArcCycle = Color(.vessRingArcCycle)
    static let ringArcEnergy = Color(.vessRingArcEnergy)
    static let ringArcCaffeine = Color(.vessRingArcCaffeine)

    // MARK: Brand mesh (`VESSBrandGradient`)
    // A colour exception Mark asked for (polish round, item 12): behind
    // onboarding welcome and All set, the paywall hero and the sign-in
    // sheet, and (Wave 9) faded out at the top of every screen without a
    // section gradient (`Placement.screenTop`). Light matches `gradient.png`: a saturated salmon-coral and a
    // strong cyan on an icy field; Dark the same hues dimmed but clearly
    // coloured, on a near-black field. The blobs are too strong for text, so
    // `VESSBrandGradient.Placement` keeps them where a screen has none. The
    // field (ice and mist) is bounded so `text`, `secondaryText`,
    // `warningText` and `accent` keep 4.5:1 or more on it: Light no darker
    // than relative luminance 0.81, Dark no brighter than 0.012. On the
    // blobs themselves only `text` holds 4.5:1 (title over the top band).

    static let brandMeshIce = Color(.brandMeshIce)
    static let brandMeshMist = Color(.brandMeshMist)
    static let brandMeshCoral = Color(.brandMeshCoral)
    static let brandMeshCyan = Color(.brandMeshCyan)

    // MARK: Flags (`VESSFlag`)
    // The same in both modes: they belong to the flag, not the canvas.

    /// The faint inner border that keeps a white or pale flag's edge.
    static let flagBorder = Color.black.opacity(0.15)
    /// The faint light along a flag's top inside edge.
    static let flagHighlight = Color.white.opacity(0.2)

    // MARK: Tints, strokes, materials

    static let materialTabbar = Color(.vessMaterialTabbar)
    static let tintOptimal = Color(.vessTintOptimal)
    static let tintPoor = Color(.vessTintPoor)
    static let tintLink = Color(.vessAccentSoft)
    static let tintWater = Color(.vessTintWater)
    static let tintRange = Color(.vessTintRange)
    /// The cycle hue at 16 % (Dark) or 12 % (Light): estimated days.
    static let tintCycle = Color(.vessTintCycle)
    static let strokeLink = Color(.vessStrokeLink)
    static let strokeWater = Color(.vessStrokeWater)
    static let surfaceGlass = Color(.vessSurfaceGlass)
    /// The light along a glass control's top edge (the Add menu tiles),
    /// fading out toward the bottom: white at 22 % (Dark), 90 % (Light, so
    /// it still reads on the pale tiles).
    static let glassHighlight = Color(.vessGlassHighlight)
    static let scrimNav = Color(.vessScrimNav)
    static let scrimComposer = Color(.vessScrimComposer)

    /// The InsightCard's 1 pt border. The only gradient in the app.
    static let insightBorder = LinearGradient(
        stops: [
            .init(color: Color(.vessInsightBorderStart), location: 0),
            .init(color: Color(.vessInsightBorderMid), location: 0.55),
            .init(color: Color(.vessInsightBorderEnd), location: 1),
        ],
        startPoint: .leading,
        endPoint: .trailing
    )
}

/// Which metric a view is about. Drives its hue.
enum VESSMetricKind {
    case fuel, energy, protein, carbs, fat, water, activity, cycle, sleep, heart, alcohol
    /// Sober (S01): the streak ring and calendar, in status/optimal.
    case sober

    var tint: Color {
        switch self {
        case .fuel: VESSColor.text   // The Fuel ring is neutral.
        case .energy: VESSColor.calories
        case .protein: VESSColor.protein
        case .carbs: VESSColor.carbs
        case .fat: VESSColor.fat
        case .water: VESSColor.water
        case .activity: VESSColor.activity
        case .cycle: VESSColor.cycle
        case .sleep: VESSColor.sleep
        case .heart: VESSColor.heart
        case .alcohol: VESSColor.alcohol
        case .sober: VESSColor.statusOptimal
        }
    }
}

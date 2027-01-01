import SwiftUI

// MARK: - Row style

/// How rows in a `VESSRowGroup` or `VESSCardGroup` are drawn. Hairline by
/// default; `.cards` puts each row on its own card (`settings-rows.png`) for
/// settings, navigation, value, toggle and selection rows outside Today, and
/// on Today for the Energy, Protein, Fibre, Hydration, Habits and Cycle rows.
enum VESSRowStyle: Sendable {
    case hairline, cards
}

extension EnvironmentValues {
    @Entry var vessRowStyle: VESSRowStyle = .hairline
    /// Card rows sit on a `card` surface (a sheet): they fill with `fill`
    /// instead of `card`, so they still show.
    @Entry var vessRowsOnCardSurface = false
    /// Section headers take the card-row header (sentence case, bold,
    /// primary ink) over any rows, hairline tables included. Opt-in per page.
    @Entry var vessSentenceCaseHeaders = false
    /// Card rows drawn compact (`VESSRowCard.compact…`). Opt-in per list.
    @Entry var vessCompactRowCards = false
    /// Card-row icons take their filled symbol (`settings-rows.png`, wave 6).
    /// Today opts out, so its rows keep their outlined icons.
    @Entry var vessFilledRowIcons = true
    /// The corner radius of card rows: `VESSRadius.rowCard`, or Today's.
    @Entry var vessRowCardRadius = VESSRadius.rowCard
}

extension ContainerValues {
    /// Set by a row that draws its own card (a swipe row, whose card slides
    /// with it), so its group doesn't draw one behind it.
    @Entry var vessDrawsOwnRowCard = false
}

extension View {
    /// Rows, groups and section headers inside take this style.
    func vessRowStyle(_ style: VESSRowStyle) -> some View {
        environment(\.vessRowStyle, style)
    }

    /// Card rows on a `card` surface, such as a sheet: each row fills with
    /// `fill`, without the elevation.
    func vessRowStyle(_ style: VESSRowStyle, onCardSurface: Bool) -> some View {
        environment(\.vessRowStyle, style)
            .environment(\.vessRowsOnCardSurface, onCardSurface)
    }

    /// Section headers inside use the sentence-case card-row header, while
    /// tables and status rows below them keep their own row style. Apply it
    /// inside a page's scroll content, so sheets don't inherit it.
    func vessSentenceCaseHeaders(_ isOn: Bool = true) -> some View {
        environment(\.vessSentenceCaseHeaders, isOn)
    }

    /// Card rows inside are compact: shorter subtitle rows, less padding, a
    /// tighter gap. For a short list that must fit above a docked button
    /// (onboarding's Apple Health reasons). Accessibility sizes are
    /// unchanged; they scroll.
    func vessCompactRowCards(_ isOn: Bool = true) -> some View {
        environment(\.vessCompactRowCards, isOn)
    }

    /// Card rows inside keep Today's locked look: outlined icons and
    /// `VESSRadius.rowCardToday`, while other pages take the wave 6 card
    /// (filled icons, `VESSRadius.rowCard`).
    ///
    /// Sheets inherit the environment of the view they're attached to: a
    /// sheet attached inside Today's content takes this look too. Attach
    /// sheets that also open from other pages outside it, or reset
    /// `vessFilledRowIcons` and `vessRowCardRadius` on the sheet.
    func vessTodayRowCards() -> some View {
        environment(\.vessFilledRowIcons, false)
            .environment(\.vessRowCardRadius, VESSRadius.rowCardToday)
    }

    /// The card behind one card row: `card` tone, `vessRowCardRadius`, and the soft
    /// elevation in Light (`fill` and no elevation on a card surface). Rows
    /// pad their own content, so all of it is tappable.
    func vessRowCardBackground() -> some View {
        modifier(VESSRowCardBackground())
    }

    /// One card row outside a `VESSRowGroup`, wired as the group wires each
    /// of its rows: the card behind it and the press that shrinks row and
    /// card as one. The row components (`VESSListRow`, `VESSRow`,
    /// `VESSDateRow`, `ProfileToggleRow`, `ProfileCheckRow`) pad themselves
    /// with `vessRowCardInsets`, so this adds none. Use it where rows can't
    /// sit in a group, such as a lazy list or rows between footnotes; on a
    /// sheet, set `vessRowStyle(.cards, onCardSurface: true)` above it.
    func vessCardRow() -> some View {
        vessRowCardBackground().modifier(VESSRowCardPress())
    }
}

private struct VESSRowCardBackground: ViewModifier {
    @Environment(\.vessRowsOnCardSurface) private var onCardSurface
    @Environment(\.vessRowCardRadius) private var radius

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content.background {
            if onCardSurface {
                shape.fill(VESSColor.fill)
            } else {
                shape.fill(VESSColor.card).vessElevation()
            }
        }
    }
}

/// A card row whose `VESSPressStyle` button is held down shrinks as one
/// piece, card included (`VESSMotion.press`). Reduce Motion: no scale; the
/// style still dims the row.
private struct VESSRowCardPress: ViewModifier {
    @State private var isPressed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .environment(\.vessPressScaledByCard, true)
            .onPreferenceChange(VESSPressedKey.self) { pressed in
                isPressed = pressed
            }
            .scaleEffect(isPressed && !reduceMotion ? VESSMotion.pressedScale : 1)
            .animation(reduceMotion ? nil : VESSMotion.press, value: isPressed)
    }
}

/// A card row's insets and minimum height (56, or 72 with a subtitle), both
/// scaled with Dynamic Type. At accessibility sizes the text sets the height
/// (a scaled 56 would leave a one-line card mostly empty). Only in the card
/// style; hairline rows pass through.
private struct VESSRowCardInsets: ViewModifier {
    let hasSubtitle: Bool
    var isActive = true

    @Environment(\.vessRowStyle) private var rowStyle
    @Environment(\.vessCompactRowCards) private var isCompact
    @Environment(\.vessRowCardRadius) private var radius
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var height = VESSRowCard.height
    @ScaledMetric(relativeTo: .body) private var tallHeight = VESSRowCard.heightWithSubtitle
    @ScaledMetric(relativeTo: .body) private var compactTallHeight = VESSRowCard.compactHeightWithSubtitle

    func body(content: Content) -> some View {
        if rowStyle == .cards && isActive {
            let isLarge = dynamicTypeSize.isAccessibilitySize
            content
                .padding(.leading, isLarge ? VESSRowCard.accessibilityInset : VESSRowCard.iconInset)
                .padding(.trailing, isLarge ? VESSRowCard.accessibilityInset : VESSRowCard.chevronInset)
                .frame(minHeight: dynamicTypeSize.isAccessibilitySize ? nil : (hasSubtitle ? (isCompact ? compactTallHeight : tallHeight) : height))
                .contentShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        } else {
            content
        }
    }
}

extension View {
    /// A card row's insets and height; nothing in the hairline style. For
    /// rows built outside `VESSRow` (a toggle row).
    func vessRowCardInsets(hasSubtitle: Bool) -> some View {
        modifier(VESSRowCardInsets(hasSubtitle: hasSubtitle))
    }
}

// MARK: - Hairline list

/// A list of rows separated by hairlines, set directly on the page: data
/// tables, timelines and the rest of Today. Settings, navigation, value,
/// toggle and selection rows outside Today, and Today's metric, Habits and
/// Cycle rows, are one card per row instead
/// (`settings-rows.png`, Redesign/docs/design-overhaul/04-rows.md).
struct VESSRowGroup<Content: View>: View {
    /// Leading inset of the separators, so they align with row text.
    var dividerInset: CGFloat = 0
    /// Rows fade and rise in one after another (MOTION.md: metric and
    /// status lists only).
    var staggered = false
    @ViewBuilder let content: Content

    @Environment(\.vessRowStyle) private var rowStyle
    @Environment(\.vessCompactRowCards) private var isCompact

    var body: some View {
        if rowStyle == .cards {
            cards
        } else {
            hairlines
        }
    }

    /// One card per row, `VESSRowCard.gap` apart, no hairlines.
    private var cards: some View {
        Group(subviews: content) { subviews in
            VStack(spacing: isCompact ? VESSRowCard.compactGap : VESSRowCard.gap) {
                ForEach(Array(subviews.enumerated()), id: \.element.id) { index, subview in
                    if staggered {
                        card(subview).vessRowAppear(index: index)
                    } else {
                        card(subview)
                    }
                }
            }
        }
    }

    @ViewBuilder private func card(_ subview: Subview) -> some View {
        if subview.containerValues.vessDrawsOwnRowCard {
            subview
        } else {
            subview.vessCardRow()
        }
    }

    private var hairlines: some View {
        Group(subviews: content) { subviews in
            VStack(spacing: 0) {
                ForEach(Array(subviews.enumerated()), id: \.element.id) { index, subview in
                    if staggered {
                        subview.vessRowAppear(index: index)
                    } else {
                        subview
                    }
                    if subview.id != subviews.last?.id {
                        VESSHairline()
                            .padding(.leading, dividerInset)
                    }
                }
            }
        }
    }
}

/// Settings rows grouped in one rounded card (You, 2026-12-15). Hairlines
/// start at the row text, past the leading icon. Being replaced by one card
/// per row (`settings-rows.png`).
///
/// `isBordered: false` is an overhaul proposal (opt-in, no screen uses it
/// yet): the card without its hairline, set apart from the canvas by tone,
/// with `vessElevation()` (a soft shadow in Light, none in Dark).
struct VESSCardGroup<Content: View>: View {
    var isBordered = true
    @ViewBuilder let content: Content

    @ScaledMetric(relativeTo: .body) private var iconWidth = VESSSize.rowIcon
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.vessRowStyle) private var rowStyle

    var body: some View {
        if rowStyle == .cards {
            // Each row its own card: no outer card.
            VESSRowGroup { content }
        } else {
            card
        }
    }

    @ViewBuilder private var card: some View {
        let shape = RoundedRectangle(cornerRadius: VESSRadius.card, style: .continuous)
        // Rows drop their icons at accessibility sizes, so the hairlines
        // run from the card's inset there.
        let inset = dynamicTypeSize.isAccessibilitySize ? 0 : iconWidth + VESSRow<EmptyView, EmptyView>.leadingGap
        if isBordered {
            VESSRowGroup(dividerInset: inset) { content }
                .padding(.horizontal, VESSSpacing.md)
                .background(VESSColor.card, in: shape)
                .overlay(shape.strokeBorder(VESSColor.divider, lineWidth: 1))
        } else {
            VESSRowGroup(dividerInset: inset) { content }
                .padding(.horizontal, VESSSpacing.md)
                // The shadow belongs to the card shape only, not to every text layer.
                .background { shape.fill(VESSColor.card).vessElevation() }
        }
    }
}

/// A 1 pt separator line.
struct VESSHairline: View {
    var body: some View {
        Rectangle()
            .fill(VESSColor.divider)
            .frame(height: 1)
            .accessibilityHidden(true)
    }
}

extension View {
    /// Draws a hairline under the view, for rows outside a `VESSRowGroup`.
    /// None in the card row style.
    func vessHairlineBottom() -> some View {
        modifier(VESSHairlineBottom())
    }
}

private struct VESSHairlineBottom: ViewModifier {
    @Environment(\.vessRowStyle) private var rowStyle

    func body(content: Content) -> some View {
        if rowStyle == .cards {
            content
        } else {
            content.overlay(alignment: .bottom) { VESSHairline() }
        }
    }
}

// MARK: - Row

/// A standard row: optional leading view, title and subtitle, optional trailing view.
struct VESSRow<Leading: View, Trailing: View>: View {
    let title: Text
    var subtitle: Text?
    var titleStyle: VESSTextStyle = .bodyM
    var subtitleLineLimit = 1
    /// A tag after the title ("MISSING"): on the title's line, at its
    /// trailing edge, when both fit; else under the title (always at
    /// accessibility sizes), so the title keeps the width and the tag never
    /// wraps.
    var tag: VESSTag? = nil
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing
    /// `false` when a wrapper (`VESSListRow`) applies the card insets itself.
    var appliesCardInsets = true
    /// A selection row's checkmark: on a card it stays trailing on the
    /// title's first line at accessibility sizes instead of moving below.
    var keepsTrailingOnTitleLine = false

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.vessRowStyle) private var rowStyle
    @Environment(\.vessCompactRowCards) private var isCompact

    /// Between the leading view and the text.
    static var leadingGap: CGFloat { VESSSpacing.sm + 2 }

    var body: some View {
        // At accessibility sizes the trailing value moves below the text,
        // so titles keep the full width instead of breaking mid-word.
        let isCard = rowStyle == .cards
        let keepsInline = isCard && keepsTrailingOnTitleLine
        let isStacked = dynamicTypeSize.isAccessibilitySize && !keepsInline

        HStack(alignment: keepsInline ? .firstTextBaseline : .center, spacing: isCard ? VESSRowCard.iconGap : Self.leadingGap) {
            leading

            VStack(alignment: .leading, spacing: 2) {
                titleLine(isCard: isCard, isStacked: isStacked)
                if let subtitle {
                    subtitle
                        .vessTextStyle(isCard ? .rowCardSubtitle : .bodyS)
                        .foregroundStyle(VESSColor.secondaryText)
                        .lineLimit(isStacked ? nil : subtitleLineLimit)
                }
                if isStacked {
                    trailing
                        .padding(.top, VESSSpacing.xxs)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if !isStacked {
                trailing
            }
        }
        .padding(.vertical, isCard ? (isCompact ? VESSRowCard.compactVerticalPadding : VESSSpacing.sm) : VESSSpacing.sm + 2)
        .frame(minHeight: VESSHitTarget.minimum)
        .contentShape(Rectangle())
        .modifier(VESSRowCardInsets(hasSubtitle: subtitle != nil, isActive: appliesCardInsets))
    }

    @ViewBuilder
    private func titleLine(isCard: Bool, isStacked: Bool) -> some View {
        let styledTitle = title
            .vessTextStyle(isCard && titleStyle == .bodyM ? .rowCardTitle : titleStyle)
            .foregroundStyle(VESSColor.text)
            .lineLimit(isStacked ? nil : 2)
        if let tag {
            let below = VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                styledTitle
                tag
            }
            if isStacked {
                below
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: VESSSpacing.sm) {
                        styledTitle
                        Spacer(minLength: 0)
                        tag
                    }
                    below
                }
            }
        } else {
            styledTitle
        }
    }
}

extension VESSRow where Leading == EmptyView {
    init(
        title: Text,
        subtitle: Text? = nil,
        titleStyle: VESSTextStyle = .bodyM,
        subtitleLineLimit: Int = 1,
        tag: VESSTag? = nil,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.init(
            title: title,
            subtitle: subtitle,
            titleStyle: titleStyle,
            subtitleLineLimit: subtitleLineLimit,
            tag: tag,
            leading: { EmptyView() },
            trailing: trailing
        )
    }
}

/// A settings, goals or ingredient row: icon, title, subtitle, value and chevron.
struct VESSListRow<Trailing: View>: View {
    var systemImage: String?
    /// A custom template icon from the asset catalog, in place of `systemImage`.
    var iconAsset: String? = nil
    /// A country's flag (`VESSFlag`) in the icon slot, in place of an icon.
    var flagCode: String? = nil
    let title: Text
    var subtitle: Text?
    var value: Text?
    var showsChevron = true
    /// One line unless a screen lets explanations wrap (Sources and methods).
    var subtitleLineLimit = 1
    /// A long summary value ("Pescatarian · 4 avoided") truncates to one
    /// line so the title keeps its width; VoiceOver still reads it in full.
    var valueTruncates = false
    @ViewBuilder var trailing: Trailing

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.vessRowStyle) private var rowStyle

    var body: some View {
        // Stacked rows move the value below the text; the chevron stays at
        // the row's trailing edge.
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let isCard = rowStyle == .cards

        HStack(spacing: isCard ? VESSRowCard.valueGap : VESSSpacing.xs) {
            VESSRow(title: title, subtitle: subtitle, subtitleLineLimit: subtitleLineLimit, leading: {
                // At accessibility sizes the icon goes, as in VESSStatusRow,
                // so titles keep the width and never break mid-word.
                if let flagCode, !isStacked {
                    VESSFlag(code: flagCode)
                } else if let iconAsset, !isStacked {
                    VESSRowIcon(systemImage: "", assetName: iconAsset)
                } else if let systemImage, !isStacked {
                    VESSRowIcon(systemImage: systemImage)
                }
            }, trailing: {
                HStack(spacing: isCard ? VESSRowCard.valueGap : VESSSpacing.xs) {
                    value?
                        .vessTextStyle(isCard ? .rowCardValue : .bodyM)
                        .foregroundStyle(VESSColor.secondaryText)
                        .lineLimit(valueTruncates ? 1 : nil)
                    trailing
                    if showsChevron && !isStacked { chevron }
                }
                // The value keeps its natural width before the title shrinks,
                // so "20.6 g protein" never breaks between number and unit.
                .layoutPriority(valueTruncates ? 0 : 1)
            }, appliesCardInsets: false)
            if showsChevron && isStacked { chevron }
        }
        // Here, not in VESSRow, so the stacked chevron sits inside the card too.
        .vessRowCardInsets(hasSubtitle: subtitle != nil)
        .accessibilityElement(children: .combine)
    }

    private var chevron: some View { VESSRowChevron() }
}

/// A row's trailing chevron: thin and grey on a card row; small and
/// semibold on a hairline row. For rows built outside `VESSListRow`.
struct VESSRowChevron: View {
    @Environment(\.vessRowStyle) private var rowStyle

    var body: some View {
        if rowStyle == .cards {
            Image(systemName: "chevron.right")
                .vessTextStyle(.rowCardChevron)
                .foregroundStyle(VESSColor.secondaryText)
                .accessibilityHidden(true)
        } else {
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(VESSColor.tertiaryText)
                .accessibilityHidden(true)
        }
    }
}

extension VESSListRow where Trailing == EmptyView {
    init(systemImage: String? = nil, iconAsset: String? = nil, flagCode: String? = nil, title: Text, subtitle: Text? = nil, value: Text? = nil, showsChevron: Bool = true, subtitleLineLimit: Int = 1, valueTruncates: Bool = false) {
        self.init(systemImage: systemImage, iconAsset: iconAsset, flagCode: flagCode, title: title, subtitle: subtitle, value: value, showsChevron: showsChevron, subtitleLineLimit: subtitleLineLimit, valueTruncates: valueTruncates) { EmptyView() }
    }
}

/// A row's leading SF Symbol in a 20 pt frame, secondary text color by
/// default. On a card row it takes the symbol's `.fill` variant when one
/// exists (`settings-rows.png`); hairline rows, and Today, keep the outline.
/// `assetName` uses a custom template icon instead (such as the UMEVA mark).
struct VESSRowIcon: View {
    let systemImage: String
    var assetName: String? = nil
    var tint: Color = VESSColor.secondaryText
    var weight: Font.Weight = .regular

    @ScaledMetric(relativeTo: .body) private var width = VESSSize.rowIcon
    @Environment(\.vessRowStyle) private var rowStyle
    @Environment(\.vessFilledRowIcons) private var fillsIcons

    var body: some View {
        // Wide symbols such as "fish" scale down to the same column as the rest.
        // An asset is drawn as is: no symbol lookup.
        let name = assetName == nil && rowStyle == .cards && fillsIcons ? Self.filled(systemImage) : systemImage
        (assetName.map { Image($0) } ?? Image(systemName: name))
            .resizable()
            .scaledToFit()
            .fontWeight(weight)
            .foregroundStyle(tint)
            .frame(width: width, height: width)
            .accessibilityHidden(true)
    }

    /// Symbols that stay outlined in card rows. An empty circle or square is
    /// an unchecked state, not an icon. The rest read badly filled: the
    /// stack and the small leaf turn into blobs, smoke becomes a weather
    /// cloud, a filled share box is no longer the share glyph, and a filled
    /// exclamation mark reads as a warning on a calm note.
    private static let keepsOutline: Set<String> = [
        "circle", "square",
        "square.stack", "leaf.circle", "smoke", "square.and.arrow.up", "exclamationmark.circle",
    ]
    private static var filledNames: [String: String] = [:]

    /// `name.fill` when SF Symbols has it, else `name`. Cached per name;
    /// main actor only, as the cache isn't locked.
    @MainActor
    static func filled(_ name: String) -> String {
        if let cached = filledNames[name] { return cached }
        let candidate = name + ".fill"
        let result = name.isEmpty || name.hasSuffix(".fill") || keepsOutline.contains(name)
            || UIImage(systemName: candidate) == nil ? name : candidate
        filledNames[name] = result
        return result
    }
}

// MARK: - Meal row

/// A meal in the day: a tile with the meal's symbol, name, "time · items",
/// and kcal. Planned meals are dimmed. Name and kcal follow the diary's
/// hierarchy (name, portion, kcal with a small unit), a step larger on
/// Today; kcal sits beside the name only, so the second line uses the full
/// width before it wraps.
struct VESSMealRow: View {
    let time: Date
    let title: Text
    let detail: Text
    let calories: String
    /// The meal's outlined SF Symbol in the leading tile (`MealType.symbol`).
    var systemImage: String?
    var isPlanned = false

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                // Title, items, then "520 kcal · 07:45" (J04). The tile goes,
                // as row icons do, so the text keeps the width.
                VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                    title
                        .vessTextStyle(.rowCardTitle)
                        .foregroundStyle(VESSColor.text)
                    detail
                        .vessTextStyle(.bodyS)
                        .foregroundStyle(VESSColor.secondaryText)
                    // The number large, "kcal · 07:45" in the unit's size
                    // under it, so nothing shrinks or truncates.
                    let clock = time.formatted(.dateTime.hour().minute())
                    VESSNumberWithUnit(String(localized: "\(calories)\u{00A0}kcal · \(clock)"), numbers: [calories],
                                       style: .rowCardValue)
                        .padding(.top, VESSSpacing.xxs)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, VESSSpacing.sm + 2)
            } else {
                regular
                    .padding(.vertical, VESSSpacing.md)
            }
        }
        .opacity(isPlanned ? 0.5 : 1)
        .contentShape(Rectangle())
        // A card's insets in the card row style (Today's Meals).
        .vessRowCardInsets(hasSubtitle: true)
        // "Breakfast, Greek yogurt, oats, blueberries, 674 kcal, 7:45 AM":
        // kcal in one phrase with its number, the time after the meal.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(title), \(detail), \(calories)\u{00A0}kcal, \(time, format: .dateTime.hour().minute())"))
    }

    /// "674 kcal": the number large, the unit small.
    private var kilocalories: some View {
        VESSNumberWithUnit(String(localized: "\(calories)\u{00A0}kcal"), numbers: [calories],
                           style: .mealRowValue, stacksAtAccessibilitySizes: false)
    }

    private var regular: some View {
        HStack(alignment: .center, spacing: VESSSpacing.sm + 2) {
            if let systemImage {
                VESSMealTile(systemImage: systemImage)
            }
            VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                HStack(alignment: .firstTextBaseline, spacing: VESSSpacing.sm) {
                    title
                        .vessTextStyle(.mealRowTitle)
                        .foregroundStyle(VESSColor.text)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    kilocalories
                        .layoutPriority(1)
                }
                // "7:45 AM · Greek yogurt, oats, blueberries"
                Text("\(Text(time, format: .dateTime.hour().minute())) · \(detail)")
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// A meal's symbol, outlined, in a neutral rounded-square tile (Today's
/// Meals). Greyscale: colour is data.
struct VESSMealTile: View {
    let systemImage: String

    @ScaledMetric(relativeTo: .body) private var side = VESSSize.mealTile
    @ScaledMetric(relativeTo: .body) private var symbol = VESSSize.mealTileSymbol

    var body: some View {
        Image(systemName: systemImage)
            .resizable()
            .scaledToFit()
            .foregroundStyle(VESSColor.secondaryText)
            .frame(width: symbol, height: symbol)
            .frame(width: side, height: side)
            .background(VESSColor.fill, in: RoundedRectangle(cornerRadius: VESSRadius.thumbnail, style: .continuous))
            .accessibilityHidden(true)
    }
}

// MARK: - Metric rows

/// The direction of today versus the prior 30 days.
enum VESSTrend {
    case up, down, flat
}

/// A small triangle (up, green; down, amber) or a dot (no change).
struct VESSDeltaMark: View {
    let trend: VESSTrend

    var body: some View {
        Group {
            switch trend {
            case .up: VESSTriangle().fill(VESSColor.statusOptimal)
            case .down: VESSTriangle().fill(VESSColor.statusPoor).rotationEffect(.degrees(180))
            case .flat: Circle().fill(VESSColor.statusSufficient).padding(2)
            }
        }
        .frame(width: 8, height: 7)
        .accessibilityLabel(Text(label))
    }

    private var label: LocalizedStringResource {
        switch trend {
        case .up: "Higher than usual"
        case .down: "Lower than usual"
        case .flat: "About usual"
        }
    }
}

struct VESSTriangle: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

/// A breakdown row: icon, TRACKED LABEL, value and the 30-day delta. 56 pt tall.
struct VESSMetricRow: View {
    let systemImage: String
    let label: LocalizedStringResource
    let value: String
    var trend: VESSTrend?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                    Text(label)
                        .vessTextStyle(.labelCaps)
                        .foregroundStyle(VESSColor.secondaryText)
                    HStack(spacing: VESSSpacing.xs) {
                        Text(verbatim: value)
                            .vessTextStyle(.numberRow)
                            .foregroundStyle(VESSColor.text)
                        if let trend { VESSDeltaMark(trend: trend) }
                    }
                }
                .padding(.vertical, VESSSpacing.sm)
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: VESSSpacing.sm + 2) {
                    VESSRowIcon(systemImage: systemImage)
                    Text(label)
                        .vessTextStyle(.labelCaps)
                        .foregroundStyle(VESSColor.text)
                    Spacer(minLength: VESSSpacing.xs)
                    Text(verbatim: value)
                        .vessTextStyle(.numberRow)
                        .foregroundStyle(VESSColor.text)
                    if let trend { VESSDeltaMark(trend: trend) }
                }
            }
        }
        .frame(minHeight: VESSSize.rowHeight)
        // A card's insets in the card row style (Today's breakdown).
        .vessRowCardInsets(hasSubtitle: false)
        .accessibilityElement(children: .combine)
    }
}

/// A target row (F01's Today against your targets): icon, title, "X of Y
/// unit" and a chevron, with a thin bar under the text in the metric's hue.
/// Over the target the bar is simply full. One VoiceOver element: title and
/// value. Built for the card row style; at accessibility sizes the icon goes
/// and the value wraps under the title.
struct VESSTargetRow: View {
    let systemImage: String
    let title: Text
    let value: Text
    /// Share of the target; drawn clamped to 0...1.
    let progress: Double
    let tint: Color

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var barHeight = VESSTargetRow.barHeight

    static let barHeight: CGFloat = VESSSpacing.xxs

    var body: some View {
        let isStacked = dynamicTypeSize.isAccessibilitySize

        HStack(spacing: VESSRowCard.iconGap) {
            if !isStacked {
                VESSRowIcon(systemImage: systemImage)
            }
            VStack(alignment: .leading, spacing: VESSSpacing.xs) {
                if isStacked {
                    VStack(alignment: .leading, spacing: VESSSpacing.xxs) { titleText; valueText }
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: VESSRowCard.valueGap) {
                        titleText
                        Spacer(minLength: 0)
                        valueText.layoutPriority(1)
                    }
                }
                bar
            }
            Image(systemName: "chevron.right")
                .vessTextStyle(.rowCardChevron)
                .foregroundStyle(VESSColor.secondaryText)
                .accessibilityHidden(true)
        }
        .padding(.vertical, VESSSpacing.sm)
        .frame(minHeight: VESSHitTarget.minimum)
        .contentShape(Rectangle())
        .vessRowCardInsets(hasSubtitle: true)
        .accessibilityElement(children: .combine)
    }

    private var titleText: some View {
        title
            .vessTextStyle(.rowCardTitle)
            .foregroundStyle(VESSColor.text)
    }

    private var valueText: some View {
        value
            .vessTextStyle(.rowCardValue)
            .foregroundStyle(VESSColor.secondaryText)
    }

    private var bar: some View {
        Capsule()
            .fill(VESSColor.chartTrack)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule()
                        .fill(tint)
                        .frame(width: proxy.size.width * min(max(progress, 0), 1))
                }
            }
            .frame(height: barHeight)
            .accessibilityHidden(true)
    }
}

/// How a measure compares with its range. The tag text carries the meaning.
enum VESSLevel: Int {
    case poor = 0, sufficient, optimal

    var color: Color {
        switch self {
        case .poor: VESSColor.statusPoor
        case .sufficient: VESSColor.secondaryText
        case .optimal: VESSColor.statusOptimal
        }
    }

    var name: LocalizedStringResource {
        switch self {
        case .poor: "Low"
        case .sufficient: "Sufficient"
        case .optimal: "Optimal"
        }
    }
}

/// A status row: icon, TRACKED LABEL, a three-step level and the value.
/// Without a level the three steps stay on the track colour.
struct VESSStatusRow: View {
    let systemImage: String
    let label: LocalizedStringResource
    let value: String
    let level: VESSLevel?
    /// The value's style; nutrient lists use body text with monospaced digits.
    var valueStyle: VESSTextStyle = .numberRow
    /// The value isn't known ("Not listed"): quiet, on one line, meter empty.
    var isValueMissing = false

    @ScaledMetric(relativeTo: .title3) private var valueWidth: CGFloat = 58
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: VESSSpacing.xs))
            : AnyLayout(HStackLayout(spacing: VESSSpacing.sm + 2))

        layout {
            if !dynamicTypeSize.isAccessibilitySize {
                VESSRowIcon(systemImage: systemImage)
            }
            Text(label)
                .vessTextStyle(.labelCaps)
                .foregroundStyle(dynamicTypeSize.isAccessibilitySize ? VESSColor.secondaryText : VESSColor.text)
            if !dynamicTypeSize.isAccessibilitySize {
                Spacer(minLength: VESSSpacing.xs)
            }
            HStack(spacing: 3) {
                ForEach(0..<3, id: \.self) { index in
                    Capsule()
                        .fill(index == level?.rawValue ? (level?.color ?? VESSColor.chartTrack) : VESSColor.chartTrack)
                        .frame(width: 22, height: 3)
                }
            }
            .accessibilityHidden(true)
            Text(verbatim: value)
                .vessTextStyle(isValueMissing ? .bodyS : valueStyle)
                .monospacedDigit()
                .foregroundStyle(isValueMissing ? VESSColor.secondaryText : VESSColor.text)
                .lineLimit(1)
                .fixedSize()
                .frame(minWidth: dynamicTypeSize.isAccessibilitySize ? nil : valueWidth, alignment: .trailing)
        }
        .padding(.vertical, dynamicTypeSize.isAccessibilitySize ? VESSSpacing.sm : 0)
        .frame(maxWidth: .infinity, minHeight: VESSSize.rowHeight, alignment: .leading)
        // As a card row (the product check's levels), the card's insets, so
        // the icon and value never touch its edges; none on a hairline list.
        .vessRowCardInsets(hasSubtitle: false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityValue(level.map { Text("\(value), \(Text($0.name))") } ?? Text(verbatim: value))
    }
}

/// "▲▼ Today vs. prior 30 days": the key for delta marks, on a sunken strip.
struct VESSLegendChip: View {
    var text: Text = Text("Today vs. prior 30 days")
    var showsTriangles = true

    var body: some View {
        HStack(spacing: VESSSpacing.xs - 2) {
            if showsTriangles {
                VESSDeltaMark(trend: .up)
                VESSDeltaMark(trend: .down)
            }
            text
                .vessTextStyle(.caption)
                .foregroundStyle(VESSColor.secondaryText)
            Spacer(minLength: 0)
        }
        .padding(.vertical, VESSSpacing.xs)
        .padding(.horizontal, VESSSpacing.sm)
        .background(VESSColor.sunken, in: RoundedRectangle(cornerRadius: VESSRadius.small, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }
}

// MARK: - Thumbnail

/// A square row thumbnail: the user's photo in later phases, otherwise a
/// quiet tile with a symbol. Never stock imagery.
struct VESSThumbnail: View {
    let systemImage: String
    var isAction = false

    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 48

    var body: some View {
        RoundedRectangle(cornerRadius: VESSRadius.thumbnail, style: .continuous)
            .fill(VESSColor.fill)
            .frame(width: size, height: size)
            .overlay {
                Image(systemName: systemImage)
                    .font(.body.weight(isAction ? .medium : .regular))
                    .foregroundStyle(isAction ? VESSColor.accent : VESSColor.secondaryText)
            }
            .accessibilityHidden(true)
    }
}

extension View {
    /// Rows coming and going ease in and out (at once with Reduce Motion).
    func vessListChanges<Value: Equatable>(_ value: Value) -> some View {
        modifier(VESSListChanges(value: value))
    }
}

private struct VESSListChanges<Value: Equatable>: ViewModifier {
    let value: Value
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.animation(reduceMotion ? nil : .smooth(duration: 0.3), value: value)
    }
}

#if DEBUG
/// You's grouped settings rows: icon, title, value and chevron; with a
/// subtitle; without a chevron; with a custom trailing view. Today's
/// bordered card, then the borderless proposal.
private struct VESSCardGroupStates: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: VESSSpacing.xl) {
                ForEach([true, false], id: \.self) { bordered in
                    VStack(alignment: .leading, spacing: VESSSpacing.xs) {
                        Text(verbatim: bordered ? "Current · hairline card" : "Proposed · borderless card")
                            .vessTextStyle(.labelCaps)
                            .foregroundStyle(VESSColor.secondaryText)
                        VESSCardGroup(isBordered: bordered) {
                            VESSListRow(systemImage: "flame", title: Text(verbatim: "Energy"), value: Text(verbatim: "2\u{202F}350\u{00A0}kcal"))
                            VESSListRow(systemImage: "fish", title: Text(verbatim: "Protein"), value: Text(verbatim: "140\u{00A0}g"))
                            VESSListRow(systemImage: "fork.knife", title: Text(verbatim: "Diet"),
                                        subtitle: Text(verbatim: "Pescatarian · nut-free"), value: Text(verbatim: "Pescatarian"))
                            VESSListRow(systemImage: "info.circle", title: Text(verbatim: "Version"), value: Text(verbatim: "1.0 (12)"), showsChevron: false)
                        }
                    }
                }
            }
            .padding(VESSSpacing.screenInset)
        }
        .background(VESSColor.background)
    }
}

#Preview("Card group · Dark") {
    VESSCardGroupStates().preferredColorScheme(.dark)
}

#Preview("Card group · Light") {
    VESSCardGroupStates().preferredColorScheme(.light)
}

#Preview("Card group · AX5") {
    VESSCardGroupStates()
        .dynamicTypeSize(.accessibility5)
        .preferredColorScheme(.dark)
}

/// F01's target rows on cards: in progress, empty, and over the target.
private struct VESSTargetRowStates: View {
    var body: some View {
        ScrollView {
            VESSRowGroup {
                VESSTargetRow(systemImage: "flame", title: Text(verbatim: "Energy"), value: Text(verbatim: "1\u{202F}240 of 2\u{202F}300\u{00A0}kcal"), progress: 1240.0 / 2300, tint: VESSColor.calories)
                VESSTargetRow(systemImage: "fish", title: Text(verbatim: "Protein"), value: Text(verbatim: "104 of 90\u{00A0}g"), progress: 104.0 / 90, tint: VESSColor.protein)
                VESSTargetRow(systemImage: "leaf", title: Text(verbatim: "Fibre"), value: Text(verbatim: "0 of 25\u{00A0}g"), progress: 0, tint: VESSColor.text)
                VESSTargetRow(systemImage: "drop", title: Text(verbatim: "Hydration"), value: Text(verbatim: "1.1 of 1.6\u{00A0}L"), progress: 1.1 / 1.6, tint: VESSColor.water)
            }
            .vessRowStyle(.cards)
            .padding(VESSSpacing.screenInset)
        }
        .background(VESSColor.background)
    }
}

#Preview("Target rows · Dark") {
    VESSTargetRowStates().preferredColorScheme(.dark)
}

#Preview("Target rows · Light") {
    VESSTargetRowStates().preferredColorScheme(.light)
}

#Preview("Target rows · AX5") {
    VESSTargetRowStates()
        .dynamicTypeSize(.accessibility5)
        .preferredColorScheme(.dark)
}
#endif

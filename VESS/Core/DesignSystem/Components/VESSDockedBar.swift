import SwiftUI

/// A bar docked above the bottom edge, such as W01's workout clock and rest
/// timer: a glass edge on a solid backing on iOS 26, solid with a hairline
/// before it and with Reduce Transparency (W01's dock,
/// Redesign/docs/design-overhaul/01-language.md). Use it for one live
/// control per screen.
///
///     .safeAreaInset(edge: .bottom, spacing: 0) {
///         VESSDockedBar { … }
///     }
///
/// `fillsWidth: false` hugs the content, centred; animate a change of it
/// and the bar's width follows. Below the accessibility sizes the height is
/// pinned to `VESSDock.minHeight`, so swapping the content never moves it.
struct VESSDockedBar<Content: View>: View {
    var fillsWidth = true
    @ViewBuilder let content: Content

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let pinsHeight = !dynamicTypeSize.isAccessibilitySize
        content
            .padding(.horizontal, VESSSpacing.md)
            .padding(.vertical, VESSSpacing.xs)
            .frame(maxWidth: fillsWidth ? .infinity : nil,
                   minHeight: VESSDock.minHeight,
                   maxHeight: pinsHeight ? VESSDock.minHeight : nil)
            .modifier(DockedGlass())
            .frame(maxWidth: .infinity)
            .padding(.horizontal, VESSSpacing.screenInset)
            .padding(.bottom, VESSSpacing.xs)
    }
}

/// The glass sits on a solid card backing, so text scrolling under the bar
/// never reads through it; the edge and highlight stay glass. On iOS 18 and
/// with Reduce Transparency: the card, which stands off the screen
/// background, with a strong hairline so it also separates from the cards
/// scrolling under it.
private struct DockedGlass: ViewModifier {
    private let shape = RoundedRectangle(cornerRadius: VESSRadius.sheet, style: .continuous)

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        if #available(iOS 26, *), !reduceTransparency {
            content
                .glassEffect(.regular, in: shape)
                .background(VESSColor.card, in: shape)
        } else {
            content
                .background(VESSColor.card, in: shape)
                .overlay(shape.strokeBorder(VESSColor.borderStrong, lineWidth: 1))
        }
    }
}

/// A small card with a caps label over a value, such as W01's
/// VOLUME 480 kg. Tiles sit in a row of three, or stack at accessibility sizes.
///
/// `init(title:phrase:numbers:spokenValue:caption:)` is an overhaul
/// proposal (opt-in, no screen uses it yet): the value as
/// `VESSNumberWithUnit`, so the unit ("kg", "of 12") is smaller, lighter
/// and grey instead of as loud as the number.
struct VESSStatTile: View {
    let title: LocalizedStringResource
    let value: Text
    /// What VoiceOver reads instead of the value, such as "4 of 12 sets".
    var spokenValue: Text?
    /// A short line under the value, such as "Bodyweight" under a "—" volume.
    var caption: Text?
    /// The proposal's value: the localised phrase and the numbers in it.
    private var phrase: (text: String, numbers: [String])?
    /// The title and value on one line where they fit (else stacked), for
    /// tiles in a column at accessibility sizes, so the column stays short.
    var isInline = false
    /// What the value shows, when its digits should roll to a new one
    /// (`vessNumericText`), such as W01's duration and volume.
    private var rollValue: AnyHashable?

    init(title: LocalizedStringResource, value: Text, spokenValue: Text? = nil, caption: Text? = nil) {
        self.title = title
        self.value = value
        self.spokenValue = spokenValue
        self.caption = caption
    }

    /// `phrase` is the whole localised value with its numbers, such as
    /// "480 kg"; `numbers` are those numbers as formatted in it.
    init(title: LocalizedStringResource, phrase: String, numbers: [String], spokenValue: Text? = nil, caption: Text? = nil) {
        self.init(title: title, value: Text(verbatim: phrase), spokenValue: spokenValue, caption: caption)
        self.phrase = (phrase, numbers)
    }

    /// This tile with its value's digits rolling as `value` changes.
    func rolling(_ value: some Hashable) -> Self {
        var tile = self
        tile.rollValue = AnyHashable(value)
        return tile
    }

    /// This tile with `isInline` set.
    func inline(_ isInline: Bool) -> Self {
        var tile = self
        tile.isInline = isInline
        return tile
    }

    var body: some View {
        Group {
            if isInline {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: VESSSpacing.sm) {
                        titleText.layoutPriority(1)
                        Spacer(minLength: 0)
                        valueText(fits: true)
                    }
                    stacked
                }
            } else {
                stacked
            }
        }
        // Fills its row's height, so tiles in a row (`fixedSize` vertically)
        // match when only one has a caption.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(VESSSpacing.sm)
        .background(VESSColor.card, in: RoundedRectangle(cornerRadius: VESSRadius.card, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
        .accessibilityValue(spokenValue ?? caption ?? value)
    }

    private var stacked: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
            titleText
            valueText(fits: false)
        }
    }

    // Tightens, then shrinks a little, so "EXERCISES" fits a third of an SE.
    private var titleText: some View {
        Text(title)
            .vessTextStyle(.labelCapsS)
            .foregroundStyle(VESSColor.secondaryText)
            .lineLimit(1)
            .allowsTightening(true)
            .minimumScaleFactor(0.75)
    }

    /// `fits`: on the inline line the value keeps its size (no shrinking),
    /// so ViewThatFits stacks the tile instead of squeezing the number.
    @ViewBuilder
    private func valueText(fits: Bool) -> some View {
        VStack(alignment: fits ? .trailing : .leading, spacing: VESSSpacing.xxs) {
            if let phrase {
                VESSNumberWithUnit(phrase.text, numbers: phrase.numbers, style: .statValue)
            } else {
                let text = value
                    .vessTextStyle(.statValue)
                    .foregroundStyle(VESSColor.text)
                    .lineLimit(1)
                    .minimumScaleFactor(fits ? 1 : 0.7)
                if let rollValue {
                    text.vessNumericText(value: rollValue)
                } else {
                    text
                }
            }
            if let caption {
                caption
                    .vessTextStyle(.caption)
                    .foregroundStyle(VESSColor.secondaryText)
                    // Stacked, a long caption ("Bodyweight · 3 of 12 sets") wraps.
                    .lineLimit(fits ? 1 : 2)
                    .fixedSize(horizontal: false, vertical: !fits)
            }
        }
        .fixedSize(horizontal: fits, vertical: false)
    }
}

#if DEBUG
/// W01's three tiles: today's flat value, then the number-with-unit proposal.
private struct VESSStatTileStates: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xs) {
            Text(verbatim: "Current · flat value")
                .vessTextStyle(.labelCaps)
                .foregroundStyle(VESSColor.secondaryText)
            row {
                VESSStatTile(title: "Volume", value: Text(verbatim: "2\u{202F}016\u{00A0}kg"))
                VESSStatTile(title: "Sets", value: Text(verbatim: "3 of 5"))
                VESSStatTile(title: "Exercises", value: Text(verbatim: "—"), caption: Text(verbatim: "Bodyweight"))
            }
            Text(verbatim: "Proposed · number with unit")
                .vessTextStyle(.labelCaps)
                .foregroundStyle(VESSColor.secondaryText)
                .padding(.top, VESSSpacing.md)
            row {
                VESSStatTile(title: "Volume", phrase: "2\u{202F}016\u{00A0}kg", numbers: ["2\u{202F}016"])
                VESSStatTile(title: "Sets", phrase: "3 of 5", numbers: ["3", "5"], spokenValue: Text(verbatim: "3 of 5 sets"))
                VESSStatTile(title: "Exercises", phrase: "2", numbers: ["2"])
            }
        }
    }

    /// In a row, stacked at accessibility sizes (as W01).
    private func row<Tiles: View>(@ViewBuilder _ tiles: () -> Tiles) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: VESSSpacing.xs))
            : AnyLayout(HStackLayout(alignment: .top, spacing: VESSSpacing.xs))
        return layout { tiles() }.fixedSize(horizontal: false, vertical: true)
    }
}

#Preview("Docked bar and stat tiles") {
    VStack(spacing: VESSSpacing.lg) {
        VESSStatTileStates()
            .padding(.horizontal, VESSSpacing.screenInset)
        Spacer()
    }
    .background(VESSColor.background)
    .safeAreaInset(edge: .bottom, spacing: 0) {
        VESSDockedBar {
            HStack {
                Text(verbatim: "32:15")
                    .vessTextStyle(.timerBar)
                    .foregroundStyle(VESSColor.text)
                Spacer()
                Button("Add exercise") {}
                    .buttonStyle(.vessSecondary)
                    .fixedSize()
            }
        }
    }
    .preferredColorScheme(.dark)
}
#Preview("Stat tiles · Light") {
    VESSStatTileStates()
        .padding(VESSSpacing.screenInset)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(VESSColor.background)
        .preferredColorScheme(.light)
}

#Preview("Stat tiles · AX5") {
    ScrollView {
        VESSStatTileStates()
            .padding(VESSSpacing.screenInset)
    }
    .background(VESSColor.background)
    .dynamicTypeSize(.accessibility5)
    .preferredColorScheme(.dark)
}
#endif

import SwiftUI

/// A number with its unit, such as "1 963 kcal", "72 bpm" or "€ 12": the
/// number in a display style, the unit at 60 % of the number's size
/// (never under 12 pt), medium weight, in secondary text.
///
/// The caller passes the whole localised phrase, from the string catalog
/// with the number interpolated (so "%lld steps" can have plural
/// variants), and the formatted number as it appears in that phrase. The
/// view styles the phrase by range, never by position, so word order stays
/// the translator's and a unit before the number works too. A phrase with
/// several numbers ("7 h 12 min") sets each of them large.
///
/// One `Text`, so number and unit share a baseline and wrap between words.
/// At accessibility sizes a single number stacks over its unit instead of
/// shrinking. VoiceOver reads the phrase as one element.
///
///     VESSNumberWithUnit(String(localized: "\(steps) steps"), number: steps)
struct VESSNumberWithUnit: View {
    /// The whole localised phrase.
    let text: String
    /// The numbers inside `text`, in order, to set large.
    let numbers: [String]
    var style: VESSTextStyle = .displayS
    var numberColor: Color = VESSColor.text
    /// `false` keeps number and unit on one line at accessibility sizes,
    /// shrinking to fit instead (a headline the caller already caps).
    var stacksAtAccessibilitySizes = true

    @ScaledMetric private var numberSize: CGFloat
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// The unit's size as a share of the number's.
    static let unitRatio: CGFloat = 0.6
    /// The smallest a unit gets: the caption size.
    static let unitMinimumSize: CGFloat = VESSTextStyle.caption.spec.size

    init(_ text: String, numbers: [String], style: VESSTextStyle = .displayS, numberColor: Color = VESSColor.text,
         stacksAtAccessibilitySizes: Bool = true) {
        self.text = text
        self.numbers = numbers
        self.style = style
        self.numberColor = numberColor
        self.stacksAtAccessibilitySizes = stacksAtAccessibilitySizes
        _numberSize = ScaledMetric(wrappedValue: style.spec.size, relativeTo: style.spec.relativeTo)
    }

    init(_ text: String, number: String, style: VESSTextStyle = .displayS, numberColor: Color = VESSColor.text) {
        self.init(text, numbers: [number], style: style, numberColor: numberColor)
    }

    /// `resource` is a catalog key with the number interpolated, such as
    /// "\(steps) steps"; `number` is that number as formatted inside it.
    init(_ resource: LocalizedStringResource, number: String, style: VESSTextStyle = .displayS, numberColor: Color = VESSColor.text) {
        self.init(String(localized: resource), numbers: [number], style: style, numberColor: numberColor)
    }

    var body: some View {
        let runs = Self.runs(of: text, numbers: numbers)
        Group {
            if stacksAtAccessibilitySizes && dynamicTypeSize.isAccessibilitySize && runs.filter(\.isNumber).count == 1 {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(stackedLines(runs).enumerated()), id: \.offset) { _, line in
                        Text(attributed([line]))
                    }
                }
            } else if stacksAtAccessibilitySizes {
                Text(attributed(runs))
            } else {
                Text(attributed(runs))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .vessNumericText(value: text)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: text))
    }

    // MARK: Runs

    struct Run: Equatable {
        let text: String
        let isNumber: Bool
    }

    /// `text` cut into number and unit runs, in order. A number that isn't
    /// found leaves the phrase as one unit run rather than guessing.
    static func runs(of text: String, numbers: [String]) -> [Run] {
        var runs: [Run] = []
        var cursor = text.startIndex
        for number in numbers where !number.isEmpty {
            guard let range = text.range(of: number, range: cursor..<text.endIndex) else { continue }
            if cursor < range.lowerBound {
                runs.append(Run(text: String(text[cursor..<range.lowerBound]), isNumber: false))
            }
            runs.append(Run(text: String(text[range]), isNumber: true))
            cursor = range.upperBound
        }
        if cursor < text.endIndex {
            runs.append(Run(text: String(text[cursor...]), isNumber: false))
        }
        return runs
    }

    /// One line per run, without the spaces between number and unit.
    private func stackedLines(_ runs: [Run]) -> [Run] {
        runs.compactMap { run in
            let trimmed = run.text.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : Run(text: trimmed, isNumber: run.isNumber)
        }
    }

    // MARK: Styling

    private var unitSize: CGFloat {
        max(numberSize * Self.unitRatio, Self.unitMinimumSize)
    }

    private func attributed(_ runs: [Run]) -> AttributedString {
        let spec = style.spec
        let design: Font.Design = spec.serif ? .serif : (spec.rounded ? .rounded : .default)
        let numberFont = spec.font(size: numberSize)
        let unitFont = Font.system(size: unitSize, weight: .medium, design: design)
        var result = AttributedString()
        for run in runs {
            var piece = AttributedString(run.text)
            if run.isNumber {
                piece.font = numberFont
                piece.foregroundColor = numberColor
                piece.tracking = numberSize * spec.trackingPercent / 100
            } else {
                piece.font = unitFont
                piece.foregroundColor = VESSColor.secondaryText
            }
            result += piece
        }
        return result
    }
}

#if DEBUG
private struct VESSNumberWithUnitSamples: View {
    var body: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.md) {
            VESSNumberWithUnit("1\u{202F}963\u{00A0}kcal", number: "1\u{202F}963", style: .display)
            VESSNumberWithUnit("11\u{202F}570 steps", number: "11\u{202F}570")
            VESSNumberWithUnit("72\u{00A0}bpm", number: "72")
            VESSNumberWithUnit("7\u{00A0}h 12\u{00A0}min", numbers: ["7", "12"])
            VESSNumberWithUnit("€\u{00A0}12", number: "12")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(VESSSpacing.screenInset)
        .background(VESSColor.background)
    }
}

#Preview("Number with unit · Dark") {
    VESSNumberWithUnitSamples().preferredColorScheme(.dark)
}

#Preview("Number with unit · Light") {
    VESSNumberWithUnitSamples().preferredColorScheme(.light)
}

#Preview("Number with unit · AX5") {
    ScrollView { VESSNumberWithUnitSamples() }
        .background(VESSColor.background)
        .dynamicTypeSize(.accessibility5)
        .preferredColorScheme(.dark)
}
#endif

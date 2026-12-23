import Foundation

/// Number formats used across screens, so the same value always reads the same way.
///
/// Numbers never wrap: thousands are grouped with a narrow no-break space
/// (U+202F, "1 040") whatever the locale's grouping; the decimal mark
/// stays the locale's. Between a number and its unit, copy uses a no-break
/// space (U+00A0, "250 ml"); `unitSpace` names it.
nonisolated enum VESSFormat {
    /// Between a number and its unit: "250 ml", "1 h 08".
    static let unitSpace = "\u{00A0}"
    /// Groups thousands: "1 040".
    static let groupSpace = "\u{202F}"

    /// The one number format: locale decimals, U+202F between thousands.
    static func number(_ value: Double, fractionLength: ClosedRange<Int>) -> String {
        groupThousands(value.formatted(.number.precision(.fractionLength(fractionLength)).grouping(.never)))
    }

    /// A nutrient amount with its unit: "372 mg", "12,4 mg", "0,07 mg",
    /// "< 0,01 µg". Fewer decimals as the number grows.
    static func nutrient(_ value: Double, unit: NutrientUnit) -> String {
        let text: String
        if value > 0, value < 0.01 {
            text = "<\(unitSpace)" + number(0.01, fractionLength: 2...2)
        } else {
            let digits: ClosedRange<Int> = value >= 100 ? 0...0 : (value >= 1 ? 0...1 : 0...2)
            text = number(value, fractionLength: digits)
        }
        return text + unitSpace + unit.rawValue
    }

    /// "% of the NRV" as "18 %", "<1 %" for a trace.
    static func percentOfNRV(_ percent: Double) -> String {
        if percent > 0, percent < 0.5 { return "<1\(unitSpace)%" }
        return number(percent, fractionLength: 0...0) + unitSpace + "%"
    }

    /// "1040" → "1 040", "-12345,6" → "-12 345,6": U+202F every three
    /// digits of the whole part. The locale's own grouping isn't used: the
    /// region can make it a breaking or a different space.
    static func groupThousands(_ text: String) -> String {
        guard let start = text.firstIndex(where: \.isNumber) else { return text }
        let end = text[start...].firstIndex(where: { !$0.isNumber }) ?? text.endIndex
        let digits = Array(text[start..<end])
        guard digits.count > 3 else { return text }
        var grouped = ""
        for (offset, digit) in digits.enumerated() {
            if offset > 0, (digits.count - offset) % 3 == 0 { grouped += groupSpace }
            grouped.append(digit)
        }
        return String(text[..<start]) + grouped + String(text[end...])
    }

    /// A price in `currency` (ISO 4217): "6,80 €", "1 240 Kč". Whole units
    /// from 100 up; cents below.
    static func price(_ amount: Double, currency: String, locale: Locale = .current) -> String {
        let digits: ClosedRange<Int> = amount >= 100 ? 0...0 : 2...2
        return groupThousands(amount.formatted(.currency(code: currency).precision(.fractionLength(digits)).grouping(.never).locale(locale)))
    }

    /// An estimated price: "≈ 6,80 €". Prices are never shown without "≈".
    static func approximatePrice(_ amount: Double, currency: String, locale: Locale = .current) -> String {
        "≈" + unitSpace + price(amount, currency: currency, locale: locale)
    }

    /// For VoiceOver: "about 6,80 €".
    static func spokenPrice(_ amount: Double, currency: String) -> String {
        String(localized: "about \(price(amount, currency: currency))")
    }

    /// Whole kilocalories: "1 840".
    static func calories(_ value: Double) -> String {
        number(value, fractionLength: 0...0)
    }

    /// Whole grams: "108".
    static func grams(_ value: Double) -> String {
        number(value, fractionLength: 0...0)
    }

    /// Liters with one decimal: "1.4". Nothing reads as "0", not "0.0".
    static func liters(fromMilliliters value: Double) -> String {
        guard value > 0 else { return 0.formatted() }
        return number(value / 1000, fractionLength: 1...1)
    }

    /// Whole milliliters: "240".
    static func milliliters(_ value: Double) -> String {
        number(value, fractionLength: 0...0)
    }

    /// Short quantities: "150", "1.5".
    static func quantity(_ value: Double) -> String {
        number(value, fractionLength: 0...1)
    }

    /// "7 h 12", "1 h 08", "22 min", never split across lines.
    static func duration(minutes: Double) -> String {
        let total = Int(minutes.rounded())
        guard total >= 60 else { return "\(total)\(unitSpace)" + String(localized: "min") }
        let minutesPart = (total % 60).formatted(.number.precision(.integerLength(2)))
        return "\(total / 60)\(unitSpace)h\(unitSpace)\(minutesPart)"
    }

    /// Parses user-typed numbers, accepting either decimal separator.
    static func number(from text: String) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        return Double(trimmed.replacingOccurrences(of: ",", with: "."))
    }
}

nonisolated extension VESSFormat {
    /// The one clock-time format, in the device's hour cycle: "18:40" or
    /// "6:40 PM". Rows, captions and charts all use it.
    static func time(_ date: Date, locale: Locale = .current) -> String {
        date.formatted(Date.FormatStyle(locale: locale).hour().minute())
    }

    /// When a chat message was sent: the time today ("18:40"), with the
    /// date on an earlier day ("5 Oct, 18:40"), as one localised format.
    static func messageTime(_ date: Date, now: Date, calendar: Calendar = .current, locale: Locale = .current) -> String {
        if calendar.isDate(date, inSameDayAs: now) { return time(date, locale: locale) }
        return date.formatted(Date.FormatStyle(locale: locale, calendar: calendar).day().month(.abbreviated).hour().minute())
    }

    /// Whether the locale (with the user's 24-hour setting) writes AM/PM.
    static func uses12HourClock(locale: Locale = .current) -> Bool {
        (DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: locale) ?? "").contains("a")
    }

    /// An hour mark on a day chart (0…24), in the same hour cycle as
    /// `time(_:)`: "00 06 12 18 24", or "12 AM 6 AM 12 PM 6 PM 12 AM".
    static func axisHour(_ hour: Int, locale: Locale = .current) -> String {
        guard uses12HourClock(locale: locale) else { return String(format: "%02d", hour) }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        let date = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: hour % 24)) ?? .now
        var style = Date.FormatStyle(locale: locale).hour(.defaultDigits(amPM: .abbreviated))
        style.timeZone = calendar.timeZone
        return date.formatted(style)
    }

    /// Whole steps: "6 420".
    static func steps(_ value: Double) -> String {
        number(value, fractionLength: 0...0)
    }

    /// Kilometers with one decimal: "5.2".
    static func kilometers(fromMeters value: Double) -> String {
        number(value / 1000, fractionLength: 1...1)
    }
}

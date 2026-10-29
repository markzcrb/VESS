import Foundation
import Testing
@testable import VESS

@Suite("Numbers and units never wrap")
struct FormattingTests {
    @Test("Thousands are grouped with U+202F; decimals keep the locale's mark")
    func grouping() {
        #expect(VESSFormat.groupThousands("1040") == "1\u{202F}040")
        #expect(VESSFormat.groupThousands("-12345,6") == "-12\u{202F}345,6")
        #expect(VESSFormat.groupThousands("1234567.25") == "1\u{202F}234\u{202F}567.25")
        #expect(VESSFormat.groupThousands("840") == "840")
        #expect(VESSFormat.calories(1040) == "1\u{202F}040")
        #expect(VESSFormat.steps(6420) == "6\u{202F}420")
    }

    @Test("Durations: \"1 h 08\" and \"22 min\" with no-break spaces")
    func duration() {
        #expect(VESSFormat.duration(minutes: 68) == "1\u{00A0}h\u{00A0}08")
        #expect(VESSFormat.duration(minutes: 22) == "22\u{00A0}min")
        #expect(HealthFormat.duration(minutes: 432) == "7\u{00A0}h\u{00A0}12")
    }

    @Test("Chart hours follow the locale's hour cycle, like row times")
    func hourCycle() {
        let british = Locale(identifier: "en_GB"), american = Locale(identifier: "en_US")
        #expect(!VESSFormat.uses12HourClock(locale: british))
        #expect(VESSFormat.uses12HourClock(locale: american))
        #expect([0, 6, 12, 18, 24].map { VESSFormat.axisHour($0, locale: british) } == ["00", "06", "12", "18", "24"])
        let us = [0, 6, 12, 18, 24].map { VESSFormat.axisHour($0, locale: american) }
        #expect(us.map { $0.filter(\.isNumber) } == ["12", "6", "12", "6", "12"])
        #expect(us[1].contains("AM") && us[3].contains("PM"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let evening = calendar.date(from: DateComponents(year: 2026, month: 10, day: 6, hour: 18, minute: 40)) ?? .now
        #expect(VESSFormat.time(evening, locale: british) == "18:40")
        #expect(VESSFormat.time(evening, locale: american).contains("6:40"))
    }
}

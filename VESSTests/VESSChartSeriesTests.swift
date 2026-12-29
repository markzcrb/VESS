import Foundation
import Testing
@testable import VESS

@Suite("Chart card series")
struct VESSChartSeriesTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        return calendar
    }()

    private func week(_ values: [Double?]) -> [VESSChartPoint] {
        let start = calendar.date(from: DateComponents(year: 2026, month: 12, day: 21)) ?? .now
        return values.enumerated().compactMap { index, value in
            calendar.date(byAdding: .day, value: index, to: start).map { VESSChartPoint(date: $0, value: value) }
        }
    }

    @Test("A day without data breaks the line instead of drawing zero")
    func segmentsBreakAtGaps() {
        let series = VESSChartSeries(points: week([1, 2, nil, 4, nil, nil, 7]), style: .line)
        #expect(series.segments.map { $0.map(\.value) } == [[1, 2], [4], [7]])
        #expect(series.valued.count == 4)
    }

    @Test("Scrubbing over an empty day picks the nearest day with data")
    func nearestSkipsEmptyDays() {
        let points = week([10, nil, nil, 40])
        let series = VESSChartSeries(points: points, style: .line)
        let nearDayTwo = points[1].date.addingTimeInterval(3600)
        #expect(series.nearest(to: nearDayTwo, calendar: calendar)?.value == 10)
    }

    @Test("Scrubbing a bar picks the bar's own day, wherever in the day the finger is")
    func nearestBarIsSameDay() {
        let points = week([10, 20, 30])
        let series = VESSChartSeries(points: points, style: .bars)
        let lateOnDayTwo = points[1].date.addingTimeInterval(23 * 3600)
        #expect(series.nearest(to: lateOnDayTwo, calendar: calendar)?.value == 20)
    }

    @Test("A series with no data has nothing to select")
    func emptySeries() {
        let series = VESSChartSeries(points: week([nil, nil]), style: .bars)
        #expect(series.valued.isEmpty)
        #expect(series.nearest(to: .now, calendar: calendar) == nil)
    }
}

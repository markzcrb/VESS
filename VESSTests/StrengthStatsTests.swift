import Foundation
import Testing
@testable import VESS

@Suite("Strength progress and statistics")
struct StrengthStatsTests {
    private let calendar = TestClock.utc
    private let bench = StrengthExercise(id: "bench-press", name: "Bench press", muscleGroup: .chest, equipment: .barbell, isBodyweight: false, isCustom: false)
    private let squat = StrengthExercise(id: "squat", name: "Squat", muscleGroup: .legs, equipment: .barbell, isBodyweight: false, isCustom: false)

    /// A Wednesday.
    private var now: Date { get throws { try TestClock.date(2026, 12, 9) } }

    private func set(_ kg: Double?, _ reps: Int, done: Bool = true, warmup: Bool = false) -> SetEntry {
        SetEntry(index: 0, weightKg: kg, reps: reps, isDone: done, isWarmup: warmup)
    }

    private func session(_ date: Date, minutes: Double = 60, finished: Bool = true,
                         _ blocks: [(StrengthExercise, [SetEntry])]) -> WorkoutSession {
        WorkoutSession(title: "Session", start: date, end: finished ? date.addingTimeInterval(minutes * 60) : nil,
                       exercises: blocks.map { WorkoutExercise(exercise: $0.0, sets: $0.1) })
    }

    private func benchSession(_ date: Date, _ sets: [SetEntry]) -> WorkoutSession { session(date, [(bench, sets)]) }

    private func benchRecords(_ sessions: [WorkoutSession]) -> [ExerciseSessionRecord] {
        StrengthProgress.records(of: "bench-press", in: sessions)
    }

    // MARK: e1RM and volume

    @Test("A session's e1RM is its best Epley set; warm-ups, undone sets and reps beyond 12 are ignored")
    func sessionE1RM() throws {
        let day = try TestClock.date(2026, 12, 7)
        let record = try #require(benchRecords([benchSession(day, [
            set(100, 3, warmup: true), set(60, 13), set(90, 5, done: false), set(70, 10), set(72.5, 8),
        ])]).first)
        // 72,5 × (1 + 8/30) = 91,83; 70 × (1 + 10/30) = 93,33.
        #expect(try #require(record.estimatedOneRepMax).isApproximately(93.333, tolerance: 0.01))
        #expect(record.heaviestKg == 72.5)
    }

    @Test("Volume adds done working sets only")
    func sessionVolume() throws {
        let record = try #require(benchRecords([benchSession(try TestClock.date(2026, 12, 7), [
            set(40, 10, warmup: true), set(70, 8), set(70, 8, done: false), set(72.5, 8),
        ])]).first)
        #expect(record.volumeKg == 70 * 8 + 72.5 * 8)
    }

    @Test("Zero or missing weight gives no e1RM, no heaviest set, no volume and no points")
    func zeroWeight() throws {
        let day = try TestClock.date(2026, 12, 7)
        let records = benchRecords([benchSession(day, [set(0, 10), set(nil, 12)])])
        let record = try #require(records.first)
        #expect(record.estimatedOneRepMax == nil)
        #expect(record.heaviestKg == nil)
        #expect(record.volumeKg == 0)
        for metric in ExerciseMetric.allCases {
            #expect(StrengthProgress.points(metric, from: records, range: .all, now: try now, calendar: calendar).isEmpty)
        }
        #expect(StrengthProgress.records(from: records).isEmpty)
    }

    @Test("A single set gives one point, no trend and no change")
    func oneSet() throws {
        let records = benchRecords([benchSession(try TestClock.date(2026, 12, 7), [set(80, 5)])])
        let points = StrengthProgress.points(.estimatedOneRepMax, from: records, range: .threeMonths, now: try now, calendar: calendar)
        #expect(points.count == 1)
        #expect(points[0].valueKg.isApproximately(80 * (1 + 5.0 / 30)))
        #expect(StrengthProgress.trend(points) == nil)
        #expect(StrengthProgress.change(points) == nil)
    }

    @Test("Empty history: nothing to show, and the statistics say there isn't enough data")
    func emptyHistory() throws {
        #expect(benchRecords([]).isEmpty)
        #expect(StrengthProgress.points(.volume, from: [], range: .all, now: try now, calendar: calendar).isEmpty)
        #expect(StrengthProgress.records(from: []).isEmpty)
        let stats = StrengthStats.compute(sessions: [], muscleGroups: [:], range: .threeMonths, now: try now, calendar: calendar)
        #expect(!stats.hasEnoughData)
        #expect(stats.sessionCount == 0)
        #expect(stats.muscleShares.isEmpty)
        #expect(StrengthStats.personalRecords(sessions: [], range: .all, now: try now, calendar: calendar).isEmpty)
    }

    @Test("Unfinished sessions and other exercises are not part of an exercise's history")
    func filtersSessions() throws {
        let day = try TestClock.date(2026, 12, 7)
        let open = session(day, finished: false, [(bench, [set(100, 5)])])
        let other = session(day, [(squat, [set(100, 5)])])
        #expect(benchRecords([open, other]).isEmpty)
    }

    // MARK: Records

    @Test("Records name the best e1RM, the heaviest set and the best set volume, with their dates")
    func records() throws {
        let first = try TestClock.date(2026, 10, 24)
        let second = try TestClock.date(2026, 10, 31)
        let result = StrengthProgress.records(from: benchRecords([
            benchSession(first, [set(70, 8), set(80, 3)]),
            benchSession(second, [set(72.5, 9), set(60, 12, warmup: true)]),
        ]))
        let best = try #require(result.bestEstimatedOneRepMax)
        #expect(best.date == second && best.weightKg == 72.5 && best.reps == 9)
        #expect(best.valueKg.isApproximately(72.5 * 1.3))
        let heaviest = try #require(result.heaviestSet)
        #expect(heaviest.date == first && heaviest.weightKg == 80 && heaviest.reps == 3)
        let volume = try #require(result.bestSetVolume)
        #expect(volume.valueKg == 652.5 && volume.date == second)
    }

    @Test("Ties keep the earlier session; the same weight with more reps takes the heaviest set")
    func ties() throws {
        let first = try TestClock.date(2026, 11, 2)
        let second = try TestClock.date(2026, 11, 9)
        let tied = StrengthProgress.records(from: benchRecords([
            benchSession(first, [set(80, 5)]), benchSession(second, [set(80, 5)]),
        ]))
        #expect(tied.bestEstimatedOneRepMax?.date == first)
        #expect(tied.heaviestSet?.date == first)
        #expect(tied.bestSetVolume?.date == first)
        // 50 × 6 and 45 × 10 are the same Epley estimate (60), however the floating point rounds.
        let sameEstimate = StrengthProgress.records(from: benchRecords([
            benchSession(first, [set(50, 6)]), benchSession(second, [set(45, 10)]),
        ]))
        #expect(sameEstimate.bestEstimatedOneRepMax?.date == first)
        let moreReps = StrengthProgress.records(from: benchRecords([
            benchSession(first, [set(80, 5)]), benchSession(second, [set(80, 6)]),
        ]))
        #expect(moreReps.heaviestSet?.date == second && moreReps.heaviestSet?.reps == 6)
    }

    // MARK: Points, grouping, trend

    @Test("1M and 3M give a point per session; the range cuts older sessions off")
    func sessionGrouping() throws {
        let sessions = [
            benchSession(try TestClock.date(2026, 8, 1), [set(60, 5)]),
            benchSession(try TestClock.date(2026, 11, 25), [set(70, 5)]),
            benchSession(try TestClock.date(2026, 12, 7), [set(72.5, 5)]),
            benchSession(try TestClock.date(2026, 12, 8), [set(75, 5)]),
        ]
        let records = benchRecords(sessions)
        let threeMonths = StrengthProgress.points(.heaviest, from: records, range: .threeMonths, now: try now, calendar: calendar)
        #expect(threeMonths.map(\.valueKg) == [70, 72.5, 75])
        let month = StrengthProgress.points(.heaviest, from: records, range: .month, now: try now, calendar: calendar)
        #expect(month.map(\.valueKg) == [70, 72.5, 75])
        // All groups by month: August, November, and December's best.
        let all = StrengthProgress.points(.heaviest, from: records, range: .all, now: try now, calendar: calendar)
        #expect(all.map(\.valueKg) == [60, 70, 75])
    }

    @Test("6M groups by week: the best e1RM of the week, the volume added up, on the week's latest session")
    func weekGrouping() throws {
        let monday = try TestClock.date(2026, 12, 7)
        let wednesday = try TestClock.date(2026, 12, 9, 8)
        let previousWeek = try TestClock.date(2026, 11, 25)
        let records = benchRecords([
            benchSession(previousWeek, [set(60, 5)]),
            benchSession(monday, [set(70, 8)]),
            benchSession(wednesday, [set(80, 3)]),
        ])
        let e1rm = StrengthProgress.points(.estimatedOneRepMax, from: records, range: .sixMonths, now: try now, calendar: calendar)
        #expect(e1rm.count == 2)
        #expect(e1rm[1].date == wednesday)
        // Monday's 88,67 beats Wednesday's 88.
        #expect(e1rm[1].valueKg.isApproximately(70 * (1 + 8.0 / 30)))
        let volume = StrengthProgress.points(.volume, from: records, range: .sixMonths, now: try now, calendar: calendar)
        #expect(volume.map(\.valueKg) == [300, 560 + 240])
    }

    @Test("1Y and All group by month")
    func monthGrouping() throws {
        let records = benchRecords([
            benchSession(try TestClock.date(2026, 10, 3), [set(60, 5)]),
            benchSession(try TestClock.date(2026, 10, 28), [set(65, 5)]),
            benchSession(try TestClock.date(2026, 12, 7), [set(70, 5)]),
        ])
        for range in [StrengthRange.year, .all] {
            let points = StrengthProgress.points(.heaviest, from: records, range: range, now: try now, calendar: calendar)
            #expect(points.map(\.valueKg) == [65, 70])
        }
    }

    @Test("The range chips map to the grouping the spec asks for")
    func rangeMapping() throws {
        #expect(StrengthRange.allCases.map(\.exerciseGrouping) == [.session, .session, .week, .month, .month])
        #expect(StrengthRange.allCases.map(\.statsGrouping) == [.week, .week, .week, .month, .month])
        let start = try #require(StrengthRange.threeMonths.startDate(now: try now, calendar: calendar))
        #expect(start == (try TestClock.date(2026, 9, 9)))
        #expect(StrengthRange.all.startDate(now: try now, calendar: calendar) == nil)
    }

    @Test("The trend is the least-squares line through the points; the change is last minus first")
    func trend() throws {
        let start = try TestClock.date(2026, 11, 1)
        func weekly(_ values: [Double]) -> [ProgressPoint] {
            values.enumerated().map { ProgressPoint(date: start.addingTimeInterval(Double($0.offset) * 7 * 86_400), valueKg: $0.element) }
        }
        let line = weekly([80, 82, 84])
        let fitted = try #require(StrengthProgress.trend(line))
        #expect(fitted.start.valueKg.isApproximately(80) && fitted.end.valueKg.isApproximately(84))
        #expect(StrengthProgress.change(line) == 4)
        // 80, 86, 84: slope 2 per week through the mean 83,33, so 81,33 → 85,33.
        let noise = try #require(StrengthProgress.trend(weekly([80, 86, 84])))
        #expect(noise.start.valueKg.isApproximately(81.333, tolerance: 0.01) && noise.end.valueKg.isApproximately(85.333, tolerance: 0.01))
        // Two points at one moment have no slope.
        #expect(StrengthProgress.trend([ProgressPoint(date: start, valueKg: 80), ProgressPoint(date: start, valueKg: 90)]) == nil)
    }

    // MARK: Units

    @Test("Pounds are converted from kilograms for display and back; the stored value stays in kilograms")
    func units() {
        let kg = StrengthDisplay(unit: .kilograms)
        let lb = StrengthDisplay(unit: .pounds)
        #expect(kg.estimate(94).contains("94"))
        #expect(lb.estimate(94).contains("207"))
        #expect(lb.weightWithUnit(100).contains("220"))
        #expect(WeightUnit.pounds.display(fromKilograms: 0) == 0)
        #expect(WeightUnit.pounds.kilograms(fromDisplay: WeightUnit.pounds.display(fromKilograms: 72.5)).isApproximately(72.5, tolerance: 1e-9))
        #expect(StrengthDisplay(unit: nil).unit == .kilograms)
    }

    // MARK: Statistics

    private func sampleSessions() throws -> [WorkoutSession] {
        // 1M period: 9 Nov … 9 Dec. The previous one: 9 Oct … 9 Nov.
        [
            session(try TestClock.date(2026, 10, 20), minutes: 50, [(bench, [set(60, 10), set(60, 10)])]),
            session(try TestClock.date(2026, 11, 20), minutes: 60, [(bench, [set(70, 8), set(70, 8)]), (squat, [set(100, 5)])]),
            session(try TestClock.date(2026, 11, 27), minutes: 70, [(squat, [set(100, 5), set(100, 5), set(40, 10, warmup: true)])]),
            session(try TestClock.date(2026, 12, 4), minutes: 80, [(bench, [set(72.5, 8), set(72.5, 8, done: false)])]),
        ]
    }

    @Test("A session left open overnight counts 4 hours in the average duration")
    func averageDurationCapped() throws {
        let sessions = [
            session(try TestClock.date(2026, 12, 7, 19), minutes: 14 * 60, [(bench, [set(70, 8)])]),
            session(try TestClock.date(2026, 12, 8), minutes: 60, [(bench, [set(70, 8)])]),
        ]
        let stats = StrengthStats.compute(sessions: sessions, muscleGroups: ["bench-press": .chest], range: .month, now: try now, calendar: calendar)
        #expect(stats.averageDurationMinutes.value.isApproximately((240 + 60) / 2))
    }

    @Test("Statistics count working sets, reps and volume, and compare with the previous period of the same length")
    func statistics() throws {
        let stats = StrengthStats.compute(sessions: try sampleSessions(), muscleGroups: ["bench-press": .chest, "squat": .legs],
                                          range: .month, now: try now, calendar: calendar)
        #expect(stats.sessionCount == 3)
        #expect(stats.hasEnoughData)
        #expect(stats.sets.value == 6)
        #expect(stats.sets.previous == 2)
        #expect(stats.reps.value == 8 + 8 + 5 + 5 + 5 + 8)
        #expect(stats.repsPerSet.value.isApproximately(39.0 / 6))
        #expect(stats.repsPerSet.previous == 10)
        #expect(stats.volumeKg.value == 70 * 16 + 500 + 1000 + 580)
        #expect(stats.volumeKg.previous == 1200)
        #expect(stats.averageDurationMinutes.value.isApproximately(70))
        #expect(stats.averageDurationMinutes.previous == 50)
        #expect(try #require(stats.sets.percentChange).isApproximately(2))
        // Three sessions over 30 days.
        #expect(stats.workoutsPerWeek.value.isApproximately(3 / (30.0 / 7), tolerance: 0.001))
        // Whole weeks only: the half weeks at both ends of the range don't make the line dip.
        #expect(stats.workoutsPerWeek.series.map { $0.isApproximately(1) } == [true, true, true])
        #expect(stats.sets.series.count == 3)
        #expect(stats.headline == .moreVolumeAndRegular)
    }

    @Test("Muscle shares count working sets by group, biggest first (ties in group order), and skip unknown exercises")
    func muscleShares() throws {
        let stats = StrengthStats.compute(sessions: try sampleSessions(), muscleGroups: ["squat": .legs, "bench-press": .chest],
                                          range: .month, now: try now, calendar: calendar)
        // 3 chest sets and 3 leg sets: the tie goes to the group listed first.
        #expect(stats.muscleShares.map(\.group) == [.chest, .legs])
        #expect(stats.muscleShares.map(\.sets) == [3, 3])
        #expect(stats.muscleShares.reduce(0) { $0 + $1.share }.isApproximately(1))
        let partial = StrengthStats.compute(sessions: try sampleSessions(), muscleGroups: ["squat": .legs], range: .month, now: try now, calendar: calendar)
        #expect(partial.muscleShares.map(\.group) == [.legs])
        #expect(partial.muscleShares[0].share == 1)
    }

    @Test("Fewer than three sessions in the range is not enough data; All has no previous period")
    func notEnoughData() throws {
        let two = Array(try sampleSessions().prefix(2))
        #expect(!StrengthStats.compute(sessions: two, muscleGroups: [:], range: .all, now: try now, calendar: calendar).hasEnoughData)
        let all = StrengthStats.compute(sessions: try sampleSessions(), muscleGroups: [:], range: .all, now: try now, calendar: calendar)
        #expect(all.sets.previous == nil)
        #expect(all.headline == .noComparison)
    }

    @Test("An unchanged period reads as about the same, a lighter one as less volume")
    func headlines() throws {
        func sessions(current: Double, previous: Double) throws -> [WorkoutSession] {
            let before = try [10, 17, 24].map { session(try TestClock.date(2026, 10, $0), [(bench, [set(previous, 1)])]) }
            let after = try [12, 19, 26].map { session(try TestClock.date(2026, 11, $0), [(bench, [set(current, 1)])]) }
            return before + after
        }
        let same = StrengthStats.compute(sessions: try sessions(current: 100, previous: 100), muscleGroups: [:], range: .month, now: try now, calendar: calendar)
        #expect(same.headline == .aboutTheSame)
        let less = StrengthStats.compute(sessions: try sessions(current: 50, previous: 100), muscleGroups: [:], range: .month, now: try now, calendar: calendar)
        #expect(less.headline == .lessVolume)
    }

    @Test("Personal records: the exercises whose all-time best was set in the range; a tie keeps the first")
    func personalRecords() throws {
        let sessions = [
            benchSession(try TestClock.date(2026, 6, 1), [set(100, 5)]),
            benchSession(try TestClock.date(2026, 12, 1), [set(90, 5)]),
            session(try TestClock.date(2026, 11, 20), [(squat, [set(120, 5)])]),
            session(try TestClock.date(2026, 12, 2), [(squat, [set(120, 5)])]),
        ]
        let records = StrengthStats.personalRecords(sessions: sessions, range: .threeMonths, now: try now, calendar: calendar)
        #expect(records.map(\.exerciseId) == ["squat"])
        #expect(records[0].date == (try TestClock.date(2026, 11, 20)))
        let all = StrengthStats.personalRecords(sessions: sessions, range: .all, now: try now, calendar: calendar)
        #expect(Set(all.map(\.exerciseId)) == ["squat", "bench-press"])
    }
}

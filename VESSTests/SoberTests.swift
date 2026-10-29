import Foundation
import Testing
@testable import VESS

@Suite("S01 Sober rules")
struct SoberRulesTests {
    private let calendar = TestClock.utc

    private func tracker(_ kind: SoberKind = .alcohol, start: Date, goal: Int? = 30, cost: Double? = nil, baseline: Double? = nil) -> SoberTracker {
        SoberTracker(id: UUID(), kind: kind, customName: nil, startDate: start, goalDays: goal, costPerUnit: cost, unitName: nil,
                     baselinePerWeek: baseline, reason: "Private", checkInTime: nil, createdAt: start)
    }

    private func event(_ tracker: SoberTracker, _ kind: SoberEvent.Kind, at date: Date) -> SoberEvent {
        SoberEvent(id: UUID(), trackerID: tracker.id, date: date, kind: kind)
    }

    @Test("The start day is day 1; a slip makes it 0 that day and restarts the next day")
    func streak() throws {
        let start = try TestClock.date(2026, 10, 7, 9)
        let now = try TestClock.date(2026, 10, 29, 20)
        let sober = tracker(start: start)
        #expect(SoberRules.streakDays(sober, events: [], now: start, calendar: calendar) == 1)
        #expect(SoberRules.streakDays(sober, events: [], now: now, calendar: calendar) == 23)

        let slip = event(sober, .slip(note: nil), at: try TestClock.date(2026, 10, 29, 12))
        #expect(SoberRules.streakDays(sober, events: [slip], now: now, calendar: calendar) == 0)
        let next = try TestClock.date(2026, 10, 30, 9)
        #expect(SoberRules.streakDays(sober, events: [slip], now: next, calendar: calendar) == 1)
        // Another tracker's slip doesn't count.
        let other = tracker(.smoking, start: start)
        #expect(SoberRules.streakDays(other, events: [slip], now: now, calendar: calendar) == 23)
    }

    @Test("Milestones at 1, 7, 14, 30, 60, 90, 180 and 365, with the next one and when it's due")
    func milestones() throws {
        let start = try TestClock.date(2026, 10, 7, 9)
        let now = try TestClock.date(2026, 10, 29, 20)
        let sober = tracker(start: start)
        let all = SoberRules.milestones(sober, events: [], now: now, calendar: calendar)
        #expect(all.map(\.days) == [1, 7, 14, 30, 60, 90, 180, 365])
        #expect(all.filter(\.isReached).map(\.days) == [1, 7, 14])
        #expect(calendar.isDate(all[1].date, inSameDayAs: try TestClock.date(2026, 10, 13)))
        let next = try #require(SoberRules.nextMilestone(sober, events: [], now: now, calendar: calendar))
        #expect(next.days == 30 && next.inDays == 7)
    }

    @Test("Calendar: before the start, slip, sober, today and future")
    func calendarStates() throws {
        let start = try TestClock.date(2026, 10, 7, 9)
        let now = try TestClock.date(2026, 10, 29, 20)
        let sober = tracker(start: start)
        let slip = event(sober, .slip(note: "Party"), at: try TestClock.date(2026, 10, 20, 23))
        func state(_ day: Int) throws -> SoberRules.DayState {
            SoberRules.state(of: try TestClock.date(2026, 10, day), tracker: sober, events: [slip], now: now, calendar: calendar)
        }
        #expect(try state(5) == .beforeStart)
        #expect(try state(20) == .slip)
        #expect(try state(21) == .sober)
        #expect(try state(29) == .today)
        #expect(try state(30) == .future)
    }

    @Test("Money kept and units not used: baseline per week × weeks in the streak (× cost); hidden without a baseline")
    func kept() throws {
        let start = try TestClock.date(2026, 10, 1, 9)
        let now = try TestClock.date(2026, 10, 14, 20) // 14 days: 2 weeks
        let smoking = tracker(.smoking, start: start, cost: 8, baseline: 3)
        #expect(SoberRules.unitsNotUsed(smoking, baselinePerWeek: smoking.baselinePerWeek, events: [], now: now, calendar: calendar)?.isApproximately(6) == true)
        #expect(SoberRules.moneyKept(smoking, baselinePerWeek: smoking.baselinePerWeek, events: [], now: now, calendar: calendar)?.isApproximately(48) == true)
        let none = tracker(.sugar, start: start, cost: 2, baseline: nil)
        #expect(SoberRules.baselinePerWeek(none, drinks: [], calendar: calendar) == nil)
        #expect(SoberRules.moneyKept(none, baselinePerWeek: nil, events: [], now: now, calendar: calendar) == nil)
    }

    @Test("For alcohol the baseline comes from the 4 weeks of drinks before the start")
    func alcoholBaseline() throws {
        let start = try TestClock.date(2026, 10, 29, 9)
        let alcohol = tracker(.alcohol, start: start)
        // 8 bottles of 500 ml at 5 % (about 2 drinks each) in the 4 weeks before.
        let drinks = (1...8).map { index in
            HydrationLog(id: UUID(), userID: UUID(), drinkID: nil, drinkName: "Beer", drinkType: .alcohol, volumeMilliliters: 500,
                         hydrationContributionPercent: 0, calories: 215, sugarGrams: 0, caffeineMilligrams: 0,
                         loggedAt: calendar.date(byAdding: .day, value: -index * 3, to: start) ?? start,
                         alcoholGrams: AlcoholRules.grams(milliliters: 500, percentByVolume: 5))
        }
        let baseline = try #require(SoberRules.baselinePerWeek(alcohol, drinks: drinks, calendar: calendar))
        #expect(baseline.isApproximately(8 * 1.9725 / 4))
        // An asked baseline wins.
        #expect(SoberRules.baselinePerWeek(tracker(.alcohol, start: start, baseline: 5), drinks: drinks, calendar: calendar) == 5)
    }

    @Test("Sleep and recovery: only for some kinds, and only with 14 days of data before and after")
    func recoveryRule() throws {
        let start = try TestClock.date(2026, 10, 1, 9)
        let now = try TestClock.date(2026, 10, 20, 9)
        func days(_ from: Int, _ count: Int, _ value: Double) -> [(day: Date, value: Double)] {
            (0..<count).map { (day: calendar.date(byAdding: .day, value: from + $0, to: calendar.startOfDay(for: start)) ?? start, value: value) }
        }
        let enough = days(-20, 20, 420) + days(0, 15, 450)
        let comparison = try #require(SoberRules.recovery(tracker(.alcohol, start: start), daily: enough, now: now, calendar: calendar))
        #expect(comparison.before == 420 && comparison.after == 450)
        // 13 days after: not enough.
        #expect(SoberRules.recovery(tracker(.alcohol, start: start), daily: days(-20, 20, 420) + days(0, 13, 450), now: now, calendar: calendar) == nil)
        // Sugar, gambling and other never compare.
        #expect(SoberRules.recovery(tracker(.sugar, start: start), daily: enough, now: now, calendar: calendar) == nil)
        #expect(SoberRules.recovery(tracker(.gambling, start: start), daily: enough, now: now, calendar: calendar) == nil)
    }

    @Test("The check-in pattern needs 14 check-ins and a weekday hard at least 3 of 4 times")
    func pattern() throws {
        let start = try TestClock.date(2026, 9, 1, 9)
        let sober = tracker(start: start)
        let checkIns = (0..<28).map { offset -> SoberEvent in
            let day = calendar.date(byAdding: .day, value: offset, to: start) ?? start
            let isFriday = calendar.component(.weekday, from: day) == 6
            return event(sober, .checkIn(isFriday ? .hard : .easy), at: day)
        }
        let found = try #require(SoberRules.hardWeekday(sober, events: checkIns, calendar: calendar))
        #expect(found.weekday == 6 && found.hard == found.of && found.of >= 4)
        #expect(SoberRules.hardWeekday(sober, events: Array(checkIns.prefix(10)), calendar: calendar) == nil)
    }
}

@MainActor
@Suite("S01 Sober data", .serialized)
struct SoberDataTests {
    private func tracker() -> SoberTracker {
        SoberTracker(id: UUID(), kind: .smoking, customName: nil, startDate: .now, goalDays: 30, costPerUnit: nil, unitName: nil,
                     baselinePerWeek: nil, reason: "For my lungs", checkInTime: nil, createdAt: .now)
    }

    @Test("Trackers and events are stored; Delete all data wipes them")
    func deleteAllWipesSober() throws {
        let store = try LocalStore.inMemory()
        let sober = tracker()
        try store.save(sober)
        try store.save(SoberEvent(id: UUID(), trackerID: sober.id, date: .now, kind: .craving(note: "After lunch")))
        #expect(store.soberTrackers.count == 1)
        #expect(store.soberEvents.count == 1)
        try store.deleteAllData()
        #expect(store.soberTrackers.isEmpty)
        #expect(store.soberEvents.isEmpty)
    }

    @Test("Coach gets Sober only with its consent, and never the reason or notes")
    func coachConsent() throws {
        let store = LocalStore.preview()
        let sober = tracker()
        try store.save(sober)
        try store.save(SoberEvent(id: UUID(), trackerID: sober.id, date: AppClock.now, kind: .craving(note: "Secret note")))
        try store.save(SoberEvent(id: UUID(), trackerID: sober.id, date: AppClock.now, kind: .checkIn(.hard)))
        defer { SoberSettings.setSharesWithCoach(false) }

        SoberSettings.setSharesWithCoach(false)
        let off = try #require(CoachContextAssembler.context(store: store, health: nil, shareCycle: false, now: AppClock.now, calendar: .current))
        #expect(off.sober == nil)

        // Sharing switched on without the current consent version: still off.
        UserDefaults.standard.set(true, forKey: SoberSettings.shareWithCoachKey)
        UserDefaults.standard.set(SoberSettings.consentVersion - 1, forKey: SoberSettings.consentVersionKey)
        #expect(try #require(CoachContextAssembler.context(store: store, health: nil, shareCycle: false, now: AppClock.now, calendar: .current)).sober == nil)

        SoberSettings.setSharesWithCoach(true)
        let on = try #require(CoachContextAssembler.context(store: store, health: nil, shareCycle: false, now: AppClock.now, calendar: .current))
        let shared = try #require(on.sober?.first)
        #expect(shared.kind == "smoking")
        #expect(shared.goalDays == 30)
        #expect(shared.checkInsThisWeek["hard"] == 1)
        let json = String(decoding: try CoachContextBuilder.json(on), as: UTF8.self)
        #expect(!json.contains("For my lungs"))
        #expect(!json.contains("Secret note"))
    }
}

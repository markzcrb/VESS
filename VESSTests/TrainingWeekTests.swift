import Foundation
import Testing
@testable import VESS

@MainActor
@Suite("Training week (R07)")
struct TrainingWeekTests {
    private let squat = StrengthExercise(id: "back-squat", name: "Back squat", muscleGroup: .legs, equipment: .barbell, isBodyweight: false, isCustom: false)
    private let bench = StrengthExercise(id: "bench-press", name: "Bench press", muscleGroup: .chest, equipment: .barbell, isBodyweight: false, isCustom: false)

    private func calendar(firstWeekday: Int) -> Calendar {
        var calendar = TestClock.utc
        calendar.firstWeekday = firstWeekday
        return calendar
    }

    private func template(_ name: String, exercises: [String]) -> WorkoutTemplate {
        WorkoutTemplate(name: name, exercises: exercises.map {
            TemplateExercise(exerciseId: $0.lowercased(), exerciseName: $0, isBodyweight: false, targetSets: 3, restSeconds: 120)
        }, createdAt: .distantPast)
    }

    private func session(_ title: String, start: Date, minutes: Double, templateId: UUID? = nil, finished: Bool = true,
                         exercises: [StrengthExercise]? = nil) -> WorkoutSession {
        WorkoutSession(title: title, start: start, end: finished ? start.addingTimeInterval(minutes * 60) : nil, templateId: templateId,
                       exercises: (exercises ?? [bench, squat]).map { WorkoutExercise(exercise: $0, sets: [SetEntry(index: 0, weightKg: 60, reps: 8, isDone: true)]) })
    }

    // 2026-12-14 is a Monday; "now" is Wednesday 16 December.
    private var now: Date { get throws { try TestClock.date(2026, 12, 16, 10) } }

    @Test("Weekdays follow the calendar's first day; days of the week map to the plan's weekday numbers")
    func weekdayMapping() throws {
        #expect(TrainingWeek.orderedWeekdays(calendar(firstWeekday: 1)) == [1, 2, 3, 4, 5, 6, 7])
        #expect(TrainingWeek.orderedWeekdays(calendar(firstWeekday: 2)) == [2, 3, 4, 5, 6, 7, 1])

        var plan = TrainingPlan()
        plan.set(.activity(name: "Easy walk", minutes: 40), on: 1) // Sunday
        for (first, expectedDay) in [(2, 20), (1, 13)] {
            let cal = calendar(firstWeekday: first)
            let weekStart = cal.startOfWeek(for: try now)
            let cards = TrainingWeek.cards(plan: plan, templates: [], sessions: [], weekStart: weekStart, now: try now, calendar: cal)
            let card = try #require(cards.first)
            #expect(cal.component(.day, from: card.date) == expectedDay)
            #expect(cal.component(.weekday, from: card.date) == 1)
        }
    }

    @Test("DONE from a session, TODAY, PLANNED, and an earlier planned day without a tag")
    func statuses() throws {
        let cal = calendar(firstWeekday: 2)
        let upper = template("Upper body", exercises: ["Bench press", "Barbell row", "Pull-up", "Overhead press"])
        let lower = template("Lower body", exercises: ["Back squat", "Romanian deadlift", "Walking lunge", "Leg press"])
        var plan = TrainingPlan()
        plan.set(.template(upper.id), on: 2) // Monday 14: done
        plan.set(.template(upper.id), on: 3) // Tuesday 15: no session
        plan.set(.template(lower.id), on: 4) // Wednesday 16: today
        plan.set(.template(lower.id), on: 6) // Friday 18
        let done = session("Upper body", start: try TestClock.date(2026, 12, 14, 7), minutes: 52.2, templateId: upper.id,
                           exercises: [bench, squat, bench, squat])
        let cards = TrainingWeek.cards(plan: plan, templates: [upper, lower], sessions: [done],
                                       weekStart: cal.startOfWeek(for: try now), now: try now, calendar: cal)
        #expect(cards.map(\.status) == [.done, nil, .today, .planned])
        #expect(cards[0].kind == .session(id: done.id, exerciseNames: ["Bench press", "Back squat", "Bench press"], exerciseCount: 4, minutes: 52))
        #expect(cards[0].title == "Upper body")
        #expect(cards[2].kind == .template(id: lower.id, exerciseNames: ["Back squat", "Romanian deadlift", "Walking lunge"], exerciseCount: 4, typicalMinutes: nil))
    }

    @Test("A session on an unplanned day is DONE too; an open session doesn't count")
    func sessionWithoutPlan() throws {
        let cal = calendar(firstWeekday: 2)
        let finished = session("Arms", start: try TestClock.date(2026, 12, 15, 18), minutes: 30)
        let open = session("Legs", start: try TestClock.date(2026, 12, 16, 8), minutes: 0, finished: false)
        let cards = TrainingWeek.cards(plan: TrainingPlan(), templates: [], sessions: [finished, open],
                                       weekStart: cal.startOfWeek(for: try now), now: try now, calendar: cal)
        #expect(cards.count == 1)
        #expect(cards.first?.status == .done)
        #expect(cards.first?.title == "Arms")
    }

    @Test("A 0-minute session or one with no ticked sets isn't DONE")
    func emptySessionNotDone() throws {
        let start = try TestClock.date(2026, 12, 16, 8)
        let empty = WorkoutSession(title: "Lower body", start: start, end: start.addingTimeInterval(20), templateId: nil,
                                   exercises: [WorkoutExercise(exercise: squat, sets: [SetEntry(index: 0, weightKg: 60, reps: 8, isDone: false)])])
        let noExercises = WorkoutSession(title: "Lower body", start: start, end: start, templateId: nil, exercises: [])
        let quickWithSet = session("Lower body", start: start, minutes: 0.4)
        let minuteNoSets = WorkoutSession(title: "Lower body", start: start, end: start.addingTimeInterval(20 * 60), templateId: nil,
                                          exercises: [WorkoutExercise(exercise: squat, sets: [SetEntry(index: 0, reps: 8, isDone: false)])])
        let minuteWithSet = session("Lower body", start: start, minutes: 0.5)
        #expect(!TrainingWeek.countsAsDone(empty))
        #expect(!TrainingWeek.countsAsDone(noExercises))
        #expect(!TrainingWeek.countsAsDone(quickWithSet), "0 min with a ticked set")
        #expect(!TrainingWeek.countsAsDone(minuteNoSets), "20 min, nothing ticked")
        #expect(TrainingWeek.countsAsDone(minuteWithSet), "30 s rounds to 1 min, one ticked set")

        // Today's plan stays TODAY under an empty session, so it can still be started.
        let cal = calendar(firstWeekday: 2)
        let lower = template("Lower body", exercises: ["Back squat"])
        var plan = TrainingPlan()
        plan.set(.template(lower.id), on: 4) // Wednesday 16: today
        let cards = TrainingWeek.cards(plan: plan, templates: [lower], sessions: [empty, quickWithSet],
                                       weekStart: cal.startOfWeek(for: try now), now: try now, calendar: cal)
        #expect(cards.map(\.status) == [.today])
        #expect(TrainingWeek.cards(plan: TrainingPlan(), templates: [], sessions: [noExercises],
                                   weekStart: cal.startOfWeek(for: try now), now: try now, calendar: cal).isEmpty)
    }

    @Test("A simple planned activity shows its name and minutes")
    func simpleItem() throws {
        let cal = calendar(firstWeekday: 2)
        var plan = TrainingPlan()
        plan.set(.activity(name: "Easy walk", minutes: 40), on: 1)
        plan.set(.activity(name: "Stretching", minutes: nil), on: 4)
        let cards = TrainingWeek.cards(plan: plan, templates: [], sessions: [], weekStart: cal.startOfWeek(for: try now), now: try now, calendar: cal)
        #expect(cards.map(\.title) == ["Stretching", "Easy walk"])
        #expect(cards.map(\.kind) == [.activity(minutes: nil), .activity(minutes: 40)])
        #expect(cards.map(\.status) == [.today, .planned])
        #expect(TrainingWeek.upcoming(cards).count == 2)
    }

    @Test("A deleted template drops out of the plan")
    func deletedTemplateDropped() throws {
        let cal = calendar(firstWeekday: 2)
        var plan = TrainingPlan()
        plan.set(.template(UUID()), on: 6)
        let cards = TrainingWeek.cards(plan: plan, templates: [], sessions: [], weekStart: cal.startOfWeek(for: try now), now: try now, calendar: cal)
        #expect(cards.isEmpty)
        #expect(TrainingWeek.plannedInputs(plan: plan, templates: [], sessions: [], weekStart: cal.startOfWeek(for: try now), calendar: cal).isEmpty)
    }

    @Test("~minutes is the rounded average of that template's finished sessions")
    func typicalMinutes() throws {
        let full = template("Full body", exercises: ["Deadlift"])
        let sessions = [
            session("Full body", start: try TestClock.date(2026, 12, 1), minutes: 58, templateId: full.id),
            session("Full body", start: try TestClock.date(2026, 12, 4), minutes: 61, templateId: full.id),
            session("Other", start: try TestClock.date(2026, 12, 5), minutes: 20),
            session("Full body", start: try TestClock.date(2026, 12, 6), minutes: 5, templateId: full.id, finished: false),
        ]
        #expect(TrainingWeek.typicalMinutes(templateId: full.id, sessions: sessions) == 60)
        #expect(TrainingWeek.typicalMinutes(templateId: UUID(), sessions: sessions) == nil)
    }

    @Test("A session left open overnight counts 4 hours on its DONE card and in ~minutes")
    func overnightSessionCapped() throws {
        let cal = calendar(firstWeekday: 2)
        let full = template("Full body", exercises: ["Deadlift"])
        let overnight = session("Full body", start: try TestClock.date(2026, 12, 14, 19), minutes: 14 * 60, templateId: full.id)
        let normal = session("Full body", start: try TestClock.date(2026, 12, 7, 7), minutes: 60, templateId: full.id)
        let cards = TrainingWeek.cards(plan: TrainingPlan(), templates: [full], sessions: [overnight],
                                       weekStart: cal.startOfWeek(for: try now), now: try now, calendar: cal)
        guard case .session(_, _, _, let minutes) = try #require(cards.first).kind else {
            Issue.record("Expected a DONE card")
            return
        }
        #expect(minutes == StrengthActivity.maxMinutes)
        #expect(TrainingWeek.typicalMinutes(templateId: full.id, sessions: [overnight, normal]) == (StrengthActivity.maxMinutes + 60) / 2)
    }

    @Test("Plan edits: one item per weekday, rest removes it")
    func planSetting() {
        var plan = TrainingPlan()
        let id = UUID()
        plan.set(.template(id), on: 3)
        plan.set(.activity(name: "Yoga", minutes: 30), on: 3)
        #expect(plan.days == [.init(weekday: 3, item: .activity(name: "Yoga", minutes: 30))])
        plan.set(nil, on: 3)
        #expect(plan.days.isEmpty)
    }

    @Test("The plan is stored on the iPhone, exported, and cleared by Delete all data")
    func storeExportAndWipe() throws {
        let store = try LocalStore.inMemory()
        #expect(store.trainingPlan == TrainingPlan())
        var plan = TrainingPlan()
        plan.set(.activity(name: "Easy walk", minutes: 40), on: 1)
        try store.save(plan)
        plan.set(.template(UUID()), on: 4)
        try store.save(plan)
        #expect(store.trainingPlan == plan)

        let export = try #require(String(data: store.exportData(now: try now), encoding: .utf8))
        #expect(export.contains("trainingPlan") && export.contains("Easy walk"))

        try store.deleteAllData()
        #expect(store.trainingPlan == TrainingPlan())
    }

    @Test("PlannedInput for Coach: each planned day with its name and minutes, in day order")
    func plannedInputs() throws {
        let cal = calendar(firstWeekday: 2)
        let lower = template("Lower body", exercises: ["Back squat"])
        var plan = TrainingPlan()
        plan.set(.template(lower.id), on: 4)
        plan.set(.activity(name: "Easy walk", minutes: 40), on: 1)
        let history = [session("Lower body", start: try TestClock.date(2026, 12, 2), minutes: 55, templateId: lower.id)]
        let inputs = TrainingWeek.plannedInputs(plan: plan, templates: [lower], sessions: history,
                                                weekStart: cal.startOfWeek(for: try now), calendar: cal)
        #expect(inputs == [
            .init(date: try TestClock.date(2026, 12, 16, 0), name: "Lower body", minutes: 55),
            .init(date: try TestClock.date(2026, 12, 20, 0), name: "Easy walk", minutes: 40),
        ])
    }
}

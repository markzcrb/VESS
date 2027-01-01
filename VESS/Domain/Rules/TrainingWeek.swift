import Foundation

/// Plan › Week's "Training this week" (Figma R07) from the recurring plan,
/// the saved templates and the finished sessions. Deterministic; no UI.
///
/// - A day with a finished session that lasted at least a minute and has a
///   ticked set is DONE, from that session. A "0 min" or set-less session
///   isn't a workout: the day shows its plan instead.
/// - Today with a plan and no session is TODAY.
/// - Later planned days are PLANNED.
/// - Earlier planned days without a session keep their card with no tag:
///   calm, nothing that reads as "missed".
/// - A plan entry whose template was deleted drops out.
nonisolated enum TrainingWeek {
    enum Status: Equatable, Sendable {
        case done, today, planned
    }

    struct Card: Identifiable, Equatable, Sendable {
        enum Kind: Equatable, Sendable {
            /// A finished session: its first three exercise names, how many, its minutes.
            case session(id: UUID, exerciseNames: [String], exerciseCount: Int, minutes: Int)
            /// A planned template: first three names, how many, the "~N min" of its past sessions.
            case template(id: UUID, exerciseNames: [String], exerciseCount: Int, typicalMinutes: Int?)
            /// A simple planned activity, not tracked.
            case activity(minutes: Int?)
        }

        /// The start of the day.
        let date: Date
        let title: String
        let kind: Kind
        /// `nil` for an earlier planned day without a session.
        let status: Status?

        var id: Date { date }
    }

    /// How many exercise names a card lists.
    static let namesShown = 3

    /// Weekday numbers (1 = Sunday) in the order the user's calendar shows them.
    static func orderedWeekdays(_ calendar: Calendar) -> [Int] {
        (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 }
    }

    /// The seven days of the week that starts on `weekStart`.
    static func days(weekStart: Date, calendar: Calendar) -> [Date] {
        let start = calendar.startOfDay(for: weekStart)
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    /// The rounded average duration of finished sessions from this template; `nil` with none.
    static func typicalMinutes(templateId: UUID, sessions: [WorkoutSession]) -> Int? {
        let minutes = sessions.compactMap { session -> Double? in
            guard session.templateId == templateId, let end = session.end else { return nil }
            return StrengthActivity.cappedMinutes(start: session.start, end: end)
        }
        guard !minutes.isEmpty else { return nil }
        return Int((minutes.reduce(0, +) / Double(minutes.count)).rounded())
    }

    /// A finished session that marks its day DONE: at least a minute
    /// (rounded, as the card shows it) and at least one ticked working set.
    static func countsAsDone(_ session: WorkoutSession) -> Bool {
        guard let end = session.end,
              Int(StrengthActivity.cappedMinutes(start: session.start, end: end).rounded()) >= 1 else { return false }
        return session.exercises.contains { $0.sets.contains { $0.isDone && !$0.isWarmup } }
    }

    /// The cards for the week starting `weekStart`, in day order; days with
    /// neither a plan nor a session have none.
    static func cards(plan: TrainingPlan, templates: [WorkoutTemplate], sessions: [WorkoutSession],
                      weekStart: Date, now: Date, calendar: Calendar) -> [Card] {
        let today = calendar.startOfDay(for: now)
        let finished = sessions.filter(\.isFinished)
        let done = finished.filter(countsAsDone)
        return days(weekStart: weekStart, calendar: calendar).compactMap { day in
            // The day's last finished session, if any.
            if let session = done.filter({ calendar.isDate($0.start, inSameDayAs: day) }).max(by: { $0.start < $1.start }),
               let end = session.end {
                return Card(date: day, title: session.title,
                            kind: .session(id: session.id, exerciseNames: names(session.exercises.map(\.exerciseName)),
                                           exerciseCount: session.exercises.count,
                                           minutes: Int(StrengthActivity.cappedMinutes(start: session.start, end: end).rounded())),
                            status: .done)
            }
            guard let item = plan.item(on: calendar.component(.weekday, from: day)) else { return nil }
            let status: Status? = day == today ? .today : (day > today ? .planned : nil)
            switch item {
            case .template(let id):
                guard let template = templates.first(where: { $0.id == id }) else { return nil }
                return Card(date: day, title: template.name,
                            kind: .template(id: id, exerciseNames: names(template.exercises.map(\.exerciseName)),
                                            exerciseCount: template.exercises.count,
                                            typicalMinutes: typicalMinutes(templateId: id, sessions: finished)),
                            status: status)
            case .activity(let name, let minutes):
                return Card(date: day, title: name, kind: .activity(minutes: minutes), status: status)
            }
        }
    }

    /// Today's and later planned days not yet done: Activity's "This week".
    static func upcoming(_ cards: [Card]) -> [Card] {
        cards.filter { $0.status == .today || $0.status == .planned }
    }

    /// The week's planned days for `CoachWorkoutBlock.build(planned:)`: each
    /// planned template (with its "~N min") or activity, deleted templates
    /// left out.
    static func plannedInputs(plan: TrainingPlan, templates: [WorkoutTemplate], sessions: [WorkoutSession],
                              weekStart: Date, calendar: Calendar) -> [CoachWorkoutBlock.PlannedInput] {
        days(weekStart: weekStart, calendar: calendar).compactMap { day in
            switch plan.item(on: calendar.component(.weekday, from: day)) {
            case .template(let id)?:
                guard let template = templates.first(where: { $0.id == id }) else { return nil }
                return .init(date: day, name: template.name, minutes: typicalMinutes(templateId: id, sessions: sessions))
            case .activity(let name, let minutes)?:
                return .init(date: day, name: name, minutes: minutes)
            case nil:
                return nil
            }
        }
    }

    private static func names(_ all: [String]) -> [String] {
        Array(all.prefix(namesShown))
    }
}

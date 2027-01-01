import Foundation

/// The strength summary Coach gets under "strength": this week's finished
/// sessions (date, minutes, muscle groups, working sets, volume, new bests)
/// and the planned days. Never notes or session titles. Covered by Coach
/// consent 103 (`CoachDisclosure`).
nonisolated enum CoachWorkoutBlock {
    /// On: the block is added to every Coach request that has one.
    static let isEnabled = true
    /// The whole block, as JSON; a longer one is dropped, not cut.
    static let maxCharacters = 1500
    /// Template and planned-item names, which the user types.
    static let maxNameLength = 40

    struct Block: Codable, Equatable, Sendable {
        var sessions: [Session]
        var planned: [PlannedDay]
    }

    struct Session: Codable, Equatable, Sendable {
        var date: String
        var minutes: Int
        var muscleGroups: [String]
        var sets: Int
        var volumeKg: Int
        var newBests: [Best]
    }

    struct Best: Codable, Equatable, Sendable {
        var exercise: String
        var e1rmKg: Int
    }

    struct PlannedDay: Codable, Equatable, Sendable {
        var date: String
        var name: String
        var minutes: Int?
    }

    /// A planned day as the plan gives it: a template's name, or a simple
    /// item such as "Easy walk" with its minutes.
    struct PlannedInput: Equatable, Sendable {
        var date: Date
        var name: String
        var minutes: Int?
    }

    /// The block for the week containing `now`, or `nil` when there is
    /// nothing to say or the JSON would pass `maxCharacters`.
    /// - Parameters:
    ///   - sessions: finished sessions, any order; earlier ones count as history for new bests.
    ///   - muscleGroup: the muscle group of an exercise id (library or custom).
    static func build(sessions: [WorkoutSession], planned: [PlannedInput],
                      muscleGroup: (String) -> MuscleGroup?, now: Date, calendar: Calendar) -> Block? {
        let weekStart = calendar.startOfWeek(for: now)
        let weekEnd = calendar.date(byAdding: .day, value: 7, to: weekStart) ?? now
        let finished = sessions.filter(\.isFinished).sorted { $0.start < $1.start }

        let thisWeek = finished.enumerated().compactMap { offset, session -> Session? in
            // The start decides the week, as it decides `date`.
            guard let end = session.end, session.start >= weekStart, end <= now else { return nil }
            let summary = StrengthRules.summary(of: session, history: Array(finished[..<offset]), end: end, bodyWeightKg: nil)
            var groups: [String] = []
            // Only exercises with a done working set: warm-ups alone train nothing here.
            for exercise in session.exercises where exercise.sets.contains(where: { $0.isDone && !$0.isWarmup }) {
                guard let group = muscleGroup(exercise.exerciseId)?.rawValue, !groups.contains(group) else { continue }
                groups.append(group)
            }
            return Session(
                date: day(session.start, calendar),
                minutes: Int((summary.duration / 60).rounded()),
                muscleGroups: groups,
                sets: summary.setCount,
                volumeKg: Int(summary.totalVolumeKg.rounded()),
                // Only bests with an e1RM; a bodyweight best has none to send.
                newBests: summary.newBests.compactMap { line in
                    line.bestEstimatedOneRepMax.map { Best(exercise: capped(line.name), e1rmKg: Int($0.rounded())) }
                }
            )
        }

        let plannedDays = planned
            .filter { $0.date >= weekStart && $0.date < weekEnd }
            .sorted { $0.date < $1.date }
            .map { PlannedDay(date: day($0.date, calendar), name: capped($0.name), minutes: $0.minutes) }

        guard !thisWeek.isEmpty || !plannedDays.isEmpty else { return nil }
        let block = Block(sessions: thisWeek, planned: plannedDays)
        return json(block).count <= maxCharacters ? block : nil
    }

    static func json(_ block: Block) -> String {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return (try? encoder.encode(block)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
    }

    /// A user-typed name as Coach gets it: control characters become
    /// spaces and "<" / ">" go, so a name can't close the server's
    /// `<context>` tag; runs of spaces become one; then capped.
    static func capped(_ name: String) -> String {
        let characters = name.unicodeScalars.compactMap { scalar -> Character? in
            if CharacterSet.controlCharacters.contains(scalar) { return " " }
            return scalar == "<" || scalar == ">" ? nil : Character(scalar)
        }
        let trimmed = String(characters).split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return trimmed.count <= maxNameLength ? trimmed : String(trimmed.prefix(maxNameLength))
    }

    private static func day(_ date: Date, _ calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}

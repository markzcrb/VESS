import Foundation

// Strength progress (W03) and statistics (W04): deterministic calculations
// over finished sessions. Weights stay in kilograms; the views convert for
// display. e1RM comes from `StrengthRules.estimatedOneRepMax` (Epley).

/// The range switcher on W03 and W04.
nonisolated enum StrengthRange: String, CaseIterable, Sendable {
    case month, threeMonths, sixMonths, year, all

    /// The start of the range; `nil` for All, which has no start of its own.
    func startDate(now: Date, calendar: Calendar) -> Date? {
        switch self {
        case .month: calendar.date(byAdding: .month, value: -1, to: now)
        case .threeMonths: calendar.date(byAdding: .month, value: -3, to: now)
        case .sixMonths: calendar.date(byAdding: .month, value: -6, to: now)
        case .year: calendar.date(byAdding: .year, value: -1, to: now)
        case .all: nil
        }
    }

    /// W03: by session for 1M and 3M, by week for 6M, by month for 1Y and All.
    var exerciseGrouping: StrengthGrouping {
        switch self {
        case .month, .threeMonths: .session
        case .sixMonths: .week
        case .year, .all: .month
        }
    }

    /// W04 sparklines: by week up to 6M, by month for 1Y and All.
    var statsGrouping: StrengthGrouping {
        switch self {
        case .month, .threeMonths, .sixMonths: .week
        case .year, .all: .month
        }
    }
}

nonisolated enum StrengthGrouping: Sendable {
    case session, week, month

    /// The first moment of the bucket `date` falls in. Sessions are their own bucket.
    func bucketStart(of date: Date, calendar: Calendar) -> Date {
        switch self {
        case .session: date
        case .week: calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
        case .month: calendar.dateInterval(of: .month, for: date)?.start ?? calendar.startOfDay(for: date)
        }
    }
}

// MARK: Exercise detail (W03)

/// What one finished session did with one exercise. Sets from every block of
/// the exercise in that session are merged; only done sets are kept.
nonisolated struct ExerciseSessionRecord: Identifiable, Hashable, Sendable {
    let sessionId: UUID
    let date: Date
    /// Done sets in the order they were done, warm-ups included (history shows them).
    let sets: [SetEntry]
    /// The profile's body weight: the load of bodyweight sets in e1RM and volume.
    var bodyWeightKg: Double? = nil

    var id: UUID { sessionId }

    var workingSets: [SetEntry] { sets.filter { !$0.isWarmup } }

    /// The best Epley estimate among the working sets; `nil` with none eligible.
    var estimatedOneRepMax: Double? { workingSets.compactMap { StrengthRules.estimatedOneRepMax($0, bodyWeightKg: bodyWeightKg) }.max() }

    /// The heaviest working set's weight; `nil` for bodyweight-only sessions.
    var heaviestKg: Double? { workingSets.compactMap(\.weightKg).filter { $0 > 0 }.max() }

    var volumeKg: Double { sets.reduce(0) { $0 + $1.volumeKg(bodyWeightKg: bodyWeightKg) } }
}

nonisolated enum ExerciseMetric: String, CaseIterable, Sendable {
    case estimatedOneRepMax, heaviest, volume
}

nonisolated struct ProgressPoint: Hashable, Sendable {
    let date: Date
    let valueKg: Double
}

/// One of the three records, with the set that made it.
nonisolated struct ExerciseRecord: Hashable, Sendable {
    let valueKg: Double
    let weightKg: Double
    let reps: Int
    let date: Date
}

nonisolated struct ExerciseRecords: Hashable, Sendable {
    let bestEstimatedOneRepMax: ExerciseRecord?
    let heaviestSet: ExerciseRecord?
    let bestSetVolume: ExerciseRecord?

    var isEmpty: Bool { bestEstimatedOneRepMax == nil && heaviestSet == nil && bestSetVolume == nil }
}

/// A least-squares line through the points, as its two ends.
nonisolated struct TrendLine: Hashable, Sendable {
    let start: ProgressPoint
    let end: ProgressPoint
}

nonisolated enum StrengthProgress {
    /// The sessions of one exercise, oldest first. `sessions` may hold any
    /// sessions; unfinished ones and sessions without a done working set are skipped.
    static func records(of exerciseId: String, in sessions: [WorkoutSession], bodyWeightKg: Double? = nil) -> [ExerciseSessionRecord] {
        sessions.filter(\.isFinished).compactMap { session in
            let sets = session.exercises.filter { $0.exerciseId == exerciseId }.flatMap(\.sets).filter(\.isDone)
            return !sets.contains { !$0.isWarmup } ? nil : ExerciseSessionRecord(sessionId: session.id, date: session.start, sets: sets, bodyWeightKg: bodyWeightKg)
        }
        .sorted { $0.date < $1.date }
    }

    /// The chart's points inside the range, oldest first. Sessions are grouped
    /// per `range.exerciseGrouping`: e1RM and heaviest take the best of the
    /// group, volume adds the group up. A point sits on the latest session of
    /// its group. Sessions with no value for the metric add no point.
    static func points(_ metric: ExerciseMetric, from records: [ExerciseSessionRecord], range: StrengthRange,
                       now: Date, calendar: Calendar) -> [ProgressPoint] {
        let start = range.startDate(now: now, calendar: calendar)
        let inRange = records.filter { record in
            record.date <= now && start.map { record.date >= $0 } ?? true
        }
        let grouping = range.exerciseGrouping
        let groups = Dictionary(grouping: inRange) { grouping.bucketStart(of: $0.date, calendar: calendar) }
        return groups.values.compactMap { group -> ProgressPoint? in
            guard let latest = group.map(\.date).max() else { return nil }
            let values: [Double]
            switch metric {
            case .estimatedOneRepMax: values = group.compactMap(\.estimatedOneRepMax)
            case .heaviest: values = group.compactMap(\.heaviestKg)
            case .volume: values = group.map(\.volumeKg).filter { $0 > 0 }
            }
            guard !values.isEmpty else { return nil }
            return ProgressPoint(date: latest, valueKg: metric == .volume ? values.reduce(0, +) : values.max() ?? 0)
        }
        .sorted { $0.date < $1.date }
    }

    /// Least-squares trend over time. `nil` with fewer than two points or when
    /// they all share one moment.
    static func trend(_ points: [ProgressPoint]) -> TrendLine? {
        guard points.count >= 2, let first = points.first, let last = points.last else { return nil }
        let xs = points.map { $0.date.timeIntervalSince(first.date) }
        let ys = points.map(\.valueKg)
        let n = Double(points.count)
        let meanX = xs.reduce(0, +) / n
        let meanY = ys.reduce(0, +) / n
        let variance = xs.reduce(0) { $0 + ($1 - meanX) * ($1 - meanX) }
        guard variance > 0 else { return nil }
        let covariance = zip(xs, ys).reduce(0) { $0 + ($1.0 - meanX) * ($1.1 - meanY) }
        let slope = covariance / variance
        let intercept = meanY - slope * meanX
        let endX = last.date.timeIntervalSince(first.date)
        return TrendLine(start: ProgressPoint(date: first.date, valueKg: intercept),
                         end: ProgressPoint(date: last.date, valueKg: intercept + slope * endX))
    }

    /// The last point minus the first: what the headline's "+9,5 kg in 3 months" says.
    static func change(_ points: [ProgressPoint]) -> Double? {
        guard points.count >= 2, let first = points.first, let last = points.last else { return nil }
        return last.valueKg - first.valueKg
    }

    /// Weights that differ by less than this are the same weight: 72,5 × 8 and
    /// 77 × 6 have one Epley estimate, whatever the last bit of the sum says.
    static let tolerance = 1e-9

    /// Whether `value` is higher than `best` (or there is no best yet).
    static func beats(_ value: Double, _ best: Double?) -> Bool {
        value > (best ?? 0) + tolerance
    }

    /// Records over every session given (not just a range). A tie keeps the
    /// earlier set; for the heaviest set, more reps at the same weight wins.
    static func records(from records: [ExerciseSessionRecord]) -> ExerciseRecords {
        var bestE1RM: ExerciseRecord?
        var heaviest: ExerciseRecord?
        var bestVolume: ExerciseRecord?
        for record in records.sorted(by: { $0.date < $1.date }) {
            for set in record.workingSets {
                guard let weight = set.weightKg, weight > 0, set.reps > 0 else { continue }
                if let estimate = StrengthRules.estimatedOneRepMax(set, bodyWeightKg: nil), beats(estimate, bestE1RM?.valueKg) {
                    bestE1RM = ExerciseRecord(valueKg: estimate, weightKg: weight, reps: set.reps, date: record.date)
                }
                let sameWeight = heaviest.map { abs(weight - $0.weightKg) <= tolerance } ?? false
                if beats(weight, heaviest?.weightKg) || (sameWeight && set.reps > (heaviest?.reps ?? 0)) {
                    heaviest = ExerciseRecord(valueKg: weight, weightKg: weight, reps: set.reps, date: record.date)
                }
                let volume = weight * Double(set.reps)
                if beats(volume, bestVolume?.valueKg) {
                    bestVolume = ExerciseRecord(valueKg: volume, weightKg: weight, reps: set.reps, date: record.date)
                }
            }
        }
        return ExerciseRecords(bestEstimatedOneRepMax: bestE1RM, heaviestSet: heaviest, bestSetVolume: bestVolume)
    }
}

// MARK: Statistics (W04)

/// One of the six cards: this period's value, the value for the previous
/// period of the same length, and the sparkline.
nonisolated struct StrengthStatCard: Hashable, Sendable {
    let value: Double
    /// `nil` for All (no earlier period) or when the previous period had no sessions.
    let previous: Double?
    /// One value per week or month, oldest first. Averages skip empty buckets.
    let series: [Double]

    var difference: Double? { previous.map { value - $0 } }

    /// The change as a share of the previous value; `nil` without a non-zero previous.
    var percentChange: Double? {
        guard let previous, previous != 0 else { return nil }
        return (value - previous) / previous
    }
}

nonisolated struct StrengthMuscleShare: Hashable, Sendable {
    let group: MuscleGroup
    let sets: Int
    /// 0...1, of the sets whose exercise is still known.
    let share: Double
}

/// The fixed, neutral sentences above the cards. Picked from the numbers,
/// never generated. Only volume and workouts per week are compared: nothing
/// here claims to know what made someone stronger.
nonisolated enum StrengthHeadline: Hashable, Sendable {
    case moreVolumeAndRegular, moreVolume, moreRegular, lessVolume, aboutTheSame
    /// No earlier period to compare with (All, or a first period).
    case noComparison
}

nonisolated struct StrengthStats: Hashable, Sendable {
    /// Fewer finished sessions than this in the range: the "not enough data" state.
    static let minimumSessions = 3
    /// A change inside ±5 % reads as "about the same".
    static let samePeriodTolerance = 0.05

    let sessionCount: Int
    let workoutsPerWeek: StrengthStatCard
    let averageDurationMinutes: StrengthStatCard
    let volumeKg: StrengthStatCard
    let sets: StrengthStatCard
    let reps: StrengthStatCard
    let repsPerSet: StrengthStatCard
    let muscleShares: [StrengthMuscleShare]
    let headline: StrengthHeadline

    var hasEnoughData: Bool { sessionCount >= Self.minimumSessions }

    /// `muscleGroups` maps exercise ids to groups; ids it doesn't know (a
    /// deleted custom exercise) are left out of the shares.
    static func compute(sessions: [WorkoutSession], muscleGroups: [String: MuscleGroup], range: StrengthRange,
                        now: Date, calendar: Calendar, bodyWeightKg: Double? = nil) -> StrengthStats {
        let finished = sessions.filter { $0.isFinished && $0.start <= now }
        let start = range.startDate(now: now, calendar: calendar) ?? finished.map(\.start).min() ?? now
        let current = finished.filter { $0.start >= start }
        // The previous period has the same length and ends where this one starts.
        let length = now.timeIntervalSince(start)
        let previousStart = start.addingTimeInterval(-length)
        let previous: [WorkoutSession]? = range == .all ? nil : finished.filter { $0.start >= previousStart && $0.start < start }
        let comparable = (previous?.isEmpty == false) ? previous : nil

        let weeks = max(length / (7 * 86_400), 1)
        let grouping = range.statsGrouping
        let buckets = Dictionary(grouping: current) { grouping.bucketStart(of: $0.start, calendar: calendar) }
        let orderedBuckets = completeBuckets(from: start, to: now, grouping: grouping, includesFirst: range == .all, calendar: calendar)

        func card(_ measure: ([WorkoutSession]) -> Double?, perBucket: (([WorkoutSession], Date) -> Double?)? = nil) -> StrengthStatCard {
            StrengthStatCard(value: measure(current) ?? 0,
                             previous: comparable.flatMap(measure),
                             series: orderedBuckets.compactMap { bucket in
                                 let sessions = buckets[bucket] ?? []
                                 return perBucket?(sessions, bucket) ?? (perBucket == nil ? measure(sessions) : nil)
                             })
        }

        let bucketDays: (Date) -> Double = { bucket in
            let interval = grouping == .month ? calendar.dateInterval(of: .month, for: bucket) : calendar.dateInterval(of: .weekOfYear, for: bucket)
            return max((interval?.duration ?? 7 * 86_400) / 86_400, 1)
        }
        let workouts = card({ Double($0.count) / weeks }, perBucket: { sessions, bucket in Double(sessions.count) / (bucketDays(bucket) / 7) })
        let duration = card(averageDuration)
        let volume = card { $0.reduce(0) { $0 + $1.exercises.flatMap(\.sets).reduce(0) { $0 + $1.volumeKg(bodyWeightKg: bodyWeightKg) } } }
        let setCount = card { Double(workingSets(in: $0).count) }
        let repCount = card { Double(workingSets(in: $0).reduce(0) { $0 + $1.reps }) }
        let repsPer = card(repsPerSet)

        return StrengthStats(sessionCount: current.count, workoutsPerWeek: workouts, averageDurationMinutes: duration,
                             volumeKg: volume, sets: setCount, reps: repCount, repsPerSet: repsPer,
                             muscleShares: muscleShares(of: current, muscleGroups: muscleGroups),
                             headline: headline(volume: volume, workouts: workouts))
    }

    private static func workingSets(in sessions: [WorkoutSession]) -> [SetEntry] {
        sessions.flatMap(\.exercises).flatMap(\.sets).filter { $0.isDone && !$0.isWarmup }
    }

    private static func averageDuration(_ sessions: [WorkoutSession]) -> Double? {
        // Each session counts at most 4 hours, as everywhere in Activity.
        let durations = sessions.compactMap { session in session.end.map { StrengthActivity.cappedMinutes(start: session.start, end: $0) } }
        return durations.isEmpty ? nil : durations.reduce(0, +) / Double(durations.count)
    }

    private static func repsPerSet(_ sessions: [WorkoutSession]) -> Double? {
        let sets = workingSets(in: sessions)
        return sets.isEmpty ? nil : Double(sets.reduce(0) { $0 + $1.reps }) / Double(sets.count)
    }

    /// Working sets per muscle group, biggest first (ties in group order).
    static func muscleShares(of sessions: [WorkoutSession], muscleGroups: [String: MuscleGroup]) -> [StrengthMuscleShare] {
        var counts: [MuscleGroup: Int] = [:]
        for exercise in sessions.flatMap(\.exercises) {
            guard let group = muscleGroups[exercise.exerciseId] else { continue }
            counts[group, default: 0] += exercise.sets.filter { $0.isDone && !$0.isWarmup }.count
        }
        let total = counts.values.reduce(0, +)
        guard total > 0 else { return [] }
        let order = MuscleGroup.allCases
        return counts.filter { $0.value > 0 }
            .map { StrengthMuscleShare(group: $0.key, sets: $0.value, share: Double($0.value) / Double(total)) }
            .sorted { $0.sets != $1.sets ? $0.sets > $1.sets : (order.firstIndex(of: $0.group) ?? 0) < (order.firstIndex(of: $1.group) ?? 0) }
    }

    private static func headline(volume: StrengthStatCard, workouts: StrengthStatCard) -> StrengthHeadline {
        guard let volumeChange = volume.percentChange, let workoutChange = workouts.percentChange else { return .noComparison }
        let tolerance = samePeriodTolerance
        let volumeUp = volumeChange > tolerance, volumeDown = volumeChange < -tolerance
        let regularUp = workoutChange > tolerance
        switch (volumeUp, volumeDown, regularUp) {
        case (true, _, true): return .moreVolumeAndRegular
        case (true, _, false): return .moreVolume
        case (false, true, _): return .lessVolume
        case (false, false, true): return .moreRegular
        default: return .aboutTheSame
        }
    }

    /// The sparkline's buckets: whole weeks or months only, so the line doesn't
    /// dip at both ends where the range cuts one in half. The first bucket of
    /// All is whole by definition (history starts there). With fewer than two
    /// whole buckets, every bucket is kept.
    private static func completeBuckets(from start: Date, to end: Date, grouping: StrengthGrouping,
                                         includesFirst: Bool, calendar: Calendar) -> [Date] {
        let all = bucketStarts(from: start, to: end, grouping: grouping, calendar: calendar)
        let component: Calendar.Component = grouping == .month ? .month : .weekOfYear
        let whole = all.filter { bucket in
            guard let next = calendar.date(byAdding: component, value: 1, to: bucket) else { return false }
            return next <= end && (includesFirst || bucket >= start)
        }
        return whole.count >= 2 ? whole : all
    }

    /// The starts of every week or month from the range's start to now.
    private static func bucketStarts(from start: Date, to end: Date, grouping: StrengthGrouping, calendar: Calendar) -> [Date] {
        var result: [Date] = []
        var cursor = grouping.bucketStart(of: start, calendar: calendar)
        let component: Calendar.Component = grouping == .month ? .month : .weekOfYear
        while cursor <= end, result.count < 600 {
            result.append(cursor)
            guard let next = calendar.date(byAdding: component, value: 1, to: cursor) else { break }
            cursor = next
        }
        return result
    }
}

// MARK: Personal records (W04)

nonisolated struct PersonalRecord: Hashable, Sendable {
    let exerciseId: String
    let exerciseName: String
    let estimatedOneRepMaxKg: Double
    let date: Date
}

extension StrengthStats {
    /// Exercises whose best e1RM to date was set inside the range, newest
    /// first. The all-time best counts, so an old record never reappears.
    /// A tie keeps the earlier session. Warm-ups never count.
    static func personalRecords(sessions: [WorkoutSession], range: StrengthRange, now: Date, calendar: Calendar,
                                bodyWeightKg: Double? = nil) -> [PersonalRecord] {
        let finished = sessions.filter { $0.isFinished && $0.start <= now }.sorted { $0.start < $1.start }
        var best: [String: PersonalRecord] = [:]
        for session in finished {
            for exercise in session.exercises {
                guard let value = exercise.sets.compactMap({ StrengthRules.estimatedOneRepMax($0, bodyWeightKg: bodyWeightKg) }).max() else { continue }
                if StrengthProgress.beats(value, best[exercise.exerciseId]?.estimatedOneRepMaxKg) {
                    best[exercise.exerciseId] = PersonalRecord(exerciseId: exercise.exerciseId, exerciseName: exercise.exerciseName,
                                                               estimatedOneRepMaxKg: value, date: session.start)
                }
            }
        }
        let start = range.startDate(now: now, calendar: calendar)
        return best.values.filter { record in start.map { record.date >= $0 } ?? true }
            .sorted { $0.date != $1.date ? $0.date > $1.date : $0.exerciseName < $1.exerciseName }
    }
}

// MARK: This week (You)

/// The You tab's Strength card: finished sessions in the current calendar
/// week, their volume, and the volume per day. Volume counts sets as W04 does.
nonisolated struct StrengthWeek: Equatable, Sendable {
    struct Day: Equatable, Sendable {
        let day: Date
        let sessionCount: Int
        let volumeKg: Double
    }

    /// Every day of the calendar week, first weekday first, future days included.
    let days: [Day]

    var sessionCount: Int { days.reduce(0) { $0 + $1.sessionCount } }
    var volumeKg: Double { days.reduce(0) { $0 + $1.volumeKg } }

    static func current(sessions: [WorkoutSession], now: Date, calendar: Calendar, bodyWeightKg: Double? = nil) -> StrengthWeek {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: now) else { return StrengthWeek(days: []) }
        let finished = sessions.filter { $0.isFinished && $0.start >= week.start && $0.start <= now }
        let days = (0..<7).compactMap { offset -> Day? in
            guard let day = calendar.date(byAdding: .day, value: offset, to: week.start) else { return nil }
            let onDay = finished.filter { calendar.isDate($0.start, inSameDayAs: day) }
            let volume = onDay.reduce(0) { total, session in
                total + session.exercises.flatMap(\.sets).reduce(0) { $0 + $1.volumeKg(bodyWeightKg: bodyWeightKg) }
            }
            return Day(day: day, sessionCount: onDay.count, volumeKg: volume)
        }
        return StrengthWeek(days: days)
    }
}

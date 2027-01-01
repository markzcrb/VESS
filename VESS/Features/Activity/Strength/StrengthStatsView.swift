import SwiftUI

/// W04: strength statistics over a range. A neutral headline from fixed
/// phrases, six cards with their change against the previous period of the
/// same length, sets by muscle group and the personal records set in the
/// range. Calm: no colour for "worse", no judgment.
struct StrengthStatsView: View {
    @Environment(LocalStore.self) private var store
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var range = StrengthRange.threeMonths

    private let calendar = Calendar.current

    var body: some View {
        let display = StrengthDisplay(unit: store.profile?.strengthWeightUnit)
        let now = AppClock.now
        let sessions = store.finishedWorkoutSessions
        let groups = store.strengthExercises.reduce(into: [String: MuscleGroup]()) { $0[$1.id] = $1.muscleGroup }
        let stats = StrengthStats.compute(sessions: sessions, muscleGroups: groups, range: range, now: now, calendar: calendar,
                                          bodyWeightKg: store.profile?.weightKilograms)

        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: VESSSpacing.section) {
                VStack(alignment: .leading, spacing: VESSSpacing.md) {
                    rangeChips
                    if stats.hasEnoughData {
                        Text(stats.headline.text)
                            .vessTextStyle(.editorialM)
                            .foregroundStyle(VESSColor.text)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("strength.stats.headline")
                    }
                }
                // The chips and headline sit on the band's strong part.
                .vessOnBand()
                if stats.hasEnoughData {
                    cards(stats, display: display)
                    if !stats.muscleShares.isEmpty { muscleSection(stats.muscleShares).id("muscle") }
                    recordsSection(StrengthStats.personalRecords(sessions: sessions, range: range, now: now, calendar: calendar,
                                                                bodyWeightKg: store.profile?.weightKilograms), display: display)
                        .id("records")
                } else {
                    Text("Not enough sessions yet. Statistics need three strength sessions in this range.")
                        .vessTextStyle(.bodyM)
                        .foregroundStyle(VESSColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("strength.stats.notEnough")
                        // Right under the chips, still on the band.
                        .vessOnBand()
                }
                Text("Strength sessions are logged in UMEVA. Runs, rides and other workouts still come from Apple Health.")
                    .vessTextStyle(.caption)
                    .foregroundStyle(VESSColor.tertiaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("strength.stats.footnote")
                    // Without enough data it sits high, on the band.
                    .vessOnBand(!stats.hasEnoughData)
            }
            .padding(.horizontal, VESSSpacing.screenInset)
            .padding(.top, VESSSpacing.xs)
            .padding(.bottom, VESSSpacing.huge)
        }
        #if DEBUG
        // Captures: `-strengthStatsScroll workouts|duration|volume|sets|reps|repsPerSet|muscle|records`.
        .task {
            guard let target = StrengthDemo.statsScroll else { return }
            try? await Task.sleep(for: .milliseconds(800))
            proxy.scrollTo(target, anchor: .top)
        }
        #endif
        }
        .vessScreenBackground(.workout, clipsUnderBar: false)
        .vessScrollEdgeEffect(.soft, for: .top)
        .vessDetailTitle("Strength")
        .vessHidesTabBar()
        .navigationDestination(for: StrengthExerciseRoute.self) {
            StrengthExerciseDetailView(exerciseId: $0.id, exerciseName: $0.name)
        }
    }

    // MARK: Range

    private var rangeChips: some View {
        VESSChipFlow {
            chip("1M", .month)
            chip("3M", .threeMonths)
            chip("6M", .sixMonths)
            chip("1Y", .year)
            chip("All", .all)
        }
    }

    private func chip(_ title: LocalizedStringResource, _ value: StrengthRange) -> some View {
        VESSChip(title: title, isSelected: range == value) { range = value }
            .accessibilityLabel(Text(value.spokenName))
            .accessibilityIdentifier("strength.stats.range.\(value.rawValue)")
    }

    // MARK: Cards

    private func cards(_ stats: StrengthStats, display: StrengthDisplay) -> some View {
        let unit = display.unit
        // One column at accessibility sizes, so no number is ever cut.
        let columns = Array(repeating: GridItem(.flexible(), spacing: VESSSpacing.sm, alignment: .top),
                            count: dynamicTypeSize.isAccessibilitySize ? 1 : 2)
        return LazyVGrid(columns: columns, spacing: VESSSpacing.sm) {
            card("Workouts", id: "workouts", stat: stats.workoutsPerWeek, unit: "a week",
                 value: Self.decimal(stats.workoutsPerWeek.value), change: Self.absolute(stats.workoutsPerWeek, digits: 0...1))
            card("Duration", id: "duration", stat: stats.averageDurationMinutes, unit: "min avg",
                 value: Self.whole(stats.averageDurationMinutes.value), change: Self.absolute(stats.averageDurationMinutes, digits: 0...0, minutes: true))
            card("Volume", id: "volume", stat: stats.volumeKg, unit: unit == .kilograms ? "kg" : "lb",
                 value: Self.whole(unit.display(fromKilograms: stats.volumeKg.value)), change: Self.percent(stats.volumeKg))
            card("Sets", id: "sets", stat: stats.sets, unit: "total",
                 value: Self.whole(stats.sets.value), change: Self.percent(stats.sets))
            card("Reps", id: "reps", stat: stats.reps, unit: "total",
                 value: Self.whole(stats.reps.value), change: Self.percent(stats.reps))
            card("Reps per set", id: "repsPerSet", stat: stats.repsPerSet, unit: "avg",
                 value: Self.decimal(stats.repsPerSet.value), change: Self.absolute(stats.repsPerSet, digits: 0...1))
        }
    }

    private func card(_ title: LocalizedStringResource, id: String, stat: StrengthStatCard, unit: LocalizedStringResource,
                      value: String, change: Change?) -> some View {
        VESSSparklineCard(title: title, value: value, unit: unit, change: change?.mark, series: stat.series,
                          spokenValue: spoken(value: value, unit: unit, change: change))
            .accessibilityIdentifier("strength.stats.card.\(id)")
            .id(id)
    }

    /// "48 210 kg, up 18 percent on the previous period".
    private func spoken(value: String, unit: LocalizedStringResource, change: Change?) -> String {
        let base = String(localized: "\(value) \(String(localized: unit))", comment: "VoiceOver: a stat card's value and unit, such as 48 210 kg.")
        guard let change else { return base }
        let phrase: String
        switch change.direction {
        case .up: phrase = String(localized: "up \(change.spokenAmount) on the previous period")
        case .down: phrase = String(localized: "down \(change.spokenAmount) on the previous period")
        case .flat: phrase = String(localized: "no change on the previous period")
        }
        return String(localized: "\(base), \(phrase)", comment: "VoiceOver: a stat card's value, then its change, such as 48 210 kg, up 18 percent on the previous period.")
    }

    // MARK: Muscle groups

    private func muscleSection(_ shares: [StrengthMuscleShare]) -> some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
            VESSSectionHeader(title: "Sets by muscle group")
            VStack(spacing: 0) {
                ForEach(shares, id: \.group) { share in
                    VESSShareRow(name: share.group.title, share: share.share,
                                 percent: VESSFormat.number(share.share * 100, fractionLength: 0...0) + VESSFormat.unitSpace + "%")
                        .accessibilityIdentifier("strength.stats.muscle.\(share.group.rawValue)")
                }
            }
        }
    }

    // MARK: Records

    @ViewBuilder
    private func recordsSection(_ records: [PersonalRecord], display: StrengthDisplay) -> some View {
        if !records.isEmpty {
            VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
                VESSSectionHeader(title: "New estimated bests")
                VESSRowGroup {
                    ForEach(Array(records.enumerated()), id: \.element.exerciseId) { offset, record in
                        NavigationLink(value: StrengthExerciseRoute(id: record.exerciseId, name: record.exerciseName)) {
                            VESSListRow(title: Text(verbatim: record.exerciseName),
                                        subtitle: Text(verbatim: subtitle(for: record)),
                                        value: Text(verbatim: display.estimate(record.estimatedOneRepMaxKg)))
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("strength.stats.record.\(offset)")
                    }
                }
            }
            // One card per record.
            .vessRowStyle(.cards)
            .accessibilityIdentifier("strength.stats.records")
        }
    }

    /// "31 Oct · Estimated 1RM": the value is an estimate and says so.
    private func subtitle(for record: PersonalRecord) -> String {
        let date = record.date.formatted(.dateTime.day().month(.abbreviated))
        return String(localized: "\(date) · \(String(localized: ExerciseMetric.estimatedOneRepMax.title))",
                      comment: "A caption of two parts separated by a middle dot, such as Estimated 1RM · 31 Oct, or 31 Oct · 72,5 kg × 9.")
    }

    // MARK: Formatting

    /// What a card shows next to its title, and how it is spoken.
    struct Change {
        let mark: VESSSparklineCard.Change
        let direction: VESSTrend
        let spokenAmount: String
    }

    static func whole(_ value: Double) -> String { VESSFormat.number(value, fractionLength: 0...0) }
    static func decimal(_ value: Double) -> String { VESSFormat.number(value, fractionLength: 1...1) }

    /// "+18 %": the change as a share of the previous period; `nil` without one.
    static func percent(_ card: StrengthStatCard) -> Change? {
        guard let share = card.percentChange else { return nil }
        let text = VESSFormat.number(abs(share * 100), fractionLength: 0...0)
        let amount = String(localized: "\(text) percent", comment: "VoiceOver: a change in percent, such as 18 percent.")
        return change(of: share * 100, text: text, suffix: VESSFormat.unitSpace + "%", spokenAmount: amount, digits: 0...0)
    }

    /// "+0,6": the difference to the previous period; `nil` without one.
    static func absolute(_ card: StrengthStatCard, digits: ClosedRange<Int>, minutes: Bool = false) -> Change? {
        guard let difference = card.difference else { return nil }
        let text = VESSFormat.number(abs(difference), fractionLength: digits)
        let amount = minutes ? String(localized: "\(Int(abs(difference).rounded())) minutes", comment: "VoiceOver: a difference in minutes, such as 4 minutes.") : text
        return change(of: difference, text: text, suffix: "", spokenAmount: amount, digits: digits)
    }

    private static func change(of value: Double, text: String, suffix: String, spokenAmount: String, digits: ClosedRange<Int>) -> Change {
        // A change that rounds to nothing reads "±0", never "+0".
        let isZero = text == VESSFormat.number(0, fractionLength: digits)
        let direction: VESSTrend = isZero ? .flat : (value > 0 ? .up : .down)
        let sign = isZero ? "±" : (value > 0 ? "+" : "−")
        return Change(mark: .init(text: sign + text + suffix), direction: direction, spokenAmount: spokenAmount)
    }
}

extension StrengthHeadline {
    /// The fixed sentences; nothing here claims to know what caused a change.
    var text: LocalizedStringResource {
        switch self {
        case .moreVolumeAndRegular: "More volume and more sessions per week than the previous period."
        case .moreVolume: "More volume than the previous period."
        case .moreRegular: "More sessions per week than the previous period."
        case .lessVolume: "Less volume than the previous period."
        case .aboutTheSame: "About the same as the previous period."
        case .noComparison: "Here's your strength training so far."
        }
    }
}

#if DEBUG
#Preview("Strength statistics") {
    NavigationStack {
        StrengthStatsView()
    }
    .previewEnvironment(LocalStore.preview())
    .preferredColorScheme(.dark)
}
#endif

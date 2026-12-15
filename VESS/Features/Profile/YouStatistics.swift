import SwiftUI

/// You › My statistics: sleep and heart side by side, then steps, nutrition,
/// water, strength and weight. Real data only, worked out with the existing
/// rules; a card without data says so and offers one action. Each card
/// opens its detail screen on the You stack.
struct YouStatistics: View {
    let profile: UserProfile
    @Binding var path: NavigationPath

    @Environment(LocalStore.self) private var store
    @Environment(HealthDataStore.self) private var health
    @Environment(StrengthSessionEngine.self) private var strength
    @Environment(\.vessOpenAdd) private var openAdd
    @Environment(\.vessOpenStrength) private var openStrength
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let calendar = Calendar.current

    var body: some View {
        let now = AppClock.now
        VStack(alignment: .leading, spacing: VESSSpacing.xs) {
            VESSSectionHeader(title: "My statistics")
            VStack(spacing: VESSSpacing.sm) {
                // Side by side; stacked at accessibility sizes.
                let tiles = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(spacing: VESSSpacing.sm))
                    : AnyLayout(HStackLayout(alignment: .top, spacing: VESSSpacing.sm))
                tiles {
                    sleepCard(now: now)
                    heartCard(now: now)
                }
                .fixedSize(horizontal: false, vertical: true)
                stepsCard(now: now)
                nutritionCard(now: now)
                waterCard(now: now)
                strengthCard(now: now)
                weightCard(now: now)
            }
        }
    }

    // MARK: Apple Health

    /// What a Health card can show: the values, a first read in progress,
    /// or nothing yet (connect).
    private enum HealthAccess {
        case data(HealthSnapshot)
        case syncing
        case connect
    }

    private var access: HealthAccess {
        if let snapshot = health.state.snapshot { return .data(snapshot) }
        if case .syncing = health.state { return .syncing }
        return .connect
    }

    /// Asks for access the first time; after that, Apple Health settings.
    private func connectHealth() {
        if health.hasConnected {
            path.append(ProfileRoute.appleHealth)
        } else {
            Task { await health.connect(stepsTarget: profile.dailyStepsTarget) }
        }
    }

    private func healthEmpty(_ title: LocalizedStringResource) -> (content: VESSStatCard<EmptyView>.Content, label: Text) {
        switch access {
        case .syncing: (.empty(message: Text("Syncing…"), action: nil), Text("\(Text(title)), syncing with Apple Health"))
        default: (.empty(message: nil, action: Text("Connect Apple Health")), Text("\(Text(title)), connect Apple Health"))
        }
    }

    // MARK: Sleep

    @ViewBuilder
    private func sleepCard(now: Date) -> some View {
        if case .data(let snapshot) = access {
            let nights = SleepRules.nights(snapshot.sleep, calendar: calendar)
            if let night = SleepRules.lastNight(nights, now: now, calendar: calendar) {
                let minutes = Int(night.asleepMinutes.rounded())
                let hours = (minutes / 60).formatted()
                let rest = (minutes % 60).formatted()
                let value = minutes >= 60
                    ? String(localized: "\(hours)\u{00A0}h \(rest)\u{00A0}min", comment: "You › Sleep: time asleep, such as 7 h 12 min.")
                    : String(localized: "\(rest)\u{00A0}min", comment: "You › Sleep: time asleep under an hour, such as 48 min.")
                let span = String(localized: "\(VESSFormat.time(night.start)) – \(VESSFormat.time(night.end))", comment: "You › Sleep: fell asleep and woke, such as 11:04 PM – 6:58 AM.")
                let spoken = Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .wide))
                VESSStatCard(
                    systemImage: "bed.double.fill", title: "Sleep", tint: VESSColor.sleep, layout: .tile,
                    content: .value(VESSStatValue(text: value, numbers: minutes >= 60 ? [hours, rest] : [rest]), detail: Text(verbatim: span)),
                    accessibilityLabel: Text("Sleep, \(spoken) last night, \(VESSFormat.time(night.start)) to \(VESSFormat.time(night.end))"),
                    action: { path.append(HealthRoute.sleep) }
                ) {
                    YouSleepChart(stages: SleepRules.stageSamples(of: night, in: snapshot.sleep), start: night.start, end: night.end)
                }
                .accessibilityIdentifier("you.stats.sleep")
            } else {
                VESSStatCard(
                    systemImage: "bed.double.fill", title: "Sleep", tint: VESSColor.sleep, layout: .tile,
                    content: .empty(message: Text("No sleep recorded last night"), action: nil),
                    accessibilityLabel: Text("Sleep, no sleep recorded last night"),
                    action: { path.append(HealthRoute.sleep) }
                ) { EmptyView() }
                .accessibilityIdentifier("you.stats.sleep")
            }
        } else {
            let empty = healthEmpty("Sleep")
            VESSStatCard(systemImage: "bed.double.fill", title: "Sleep", tint: VESSColor.sleep, layout: .tile,
                         content: empty.content, accessibilityLabel: empty.label, action: connectHealth) { EmptyView() }
                .accessibilityIdentifier("you.stats.sleep")
        }
    }

    // MARK: Heart

    @ViewBuilder
    private func heartCard(now: Date) -> some View {
        if case .data(let snapshot) = access {
            let resting = snapshot.restingHeartRate.last?.value
            let range = HeartRules.rangeToday(snapshot.heartRateToday)
            if let resting {
                let whole = HealthFormat.whole(resting)
                VESSStatCard(
                    systemImage: "heart.fill", title: "Heart", tint: VESSColor.heart, layout: .tile,
                    content: .value(
                        VESSStatValue(text: String(localized: "\(whole)\u{00A0}bpm"), numbers: [whole]),
                        detail: range.map { Text("\(HealthFormat.range($0)) today's range") } ?? Text("Resting heart rate")
                    ),
                    accessibilityLabel: range.map {
                        Text("Heart, resting heart rate \(whole) beats per minute, today's range \(HealthFormat.whole($0.lowerBound)) to \(HealthFormat.whole($0.upperBound))")
                    } ?? Text("Heart, resting heart rate \(whole) beats per minute"),
                    action: { path.append(HealthRoute.heart) }
                ) {
                    YouHeartRangeChart(hours: snapshot.heartRateToday)
                }
                .accessibilityIdentifier("you.stats.heart")
            } else if let range {
                let low = HealthFormat.whole(range.lowerBound)
                let high = HealthFormat.whole(range.upperBound)
                VESSStatCard(
                    systemImage: "heart.fill", title: "Heart", tint: VESSColor.heart, layout: .tile,
                    content: .value(VESSStatValue(text: String(localized: "\(HealthFormat.range(range))\u{00A0}bpm"), numbers: [low, high]),
                                    detail: Text("Today's range")),
                    accessibilityLabel: Text("Heart, today's range \(low) to \(high) beats per minute"),
                    action: { path.append(HealthRoute.heart) }
                ) {
                    YouHeartRangeChart(hours: snapshot.heartRateToday)
                }
                .accessibilityIdentifier("you.stats.heart")
            } else {
                VESSStatCard(
                    systemImage: "heart.fill", title: "Heart", tint: VESSColor.heart, layout: .tile,
                    content: .empty(message: Text("No heart rate recorded today"), action: nil),
                    accessibilityLabel: Text("Heart, no heart rate recorded today"),
                    action: { path.append(HealthRoute.heart) }
                ) { EmptyView() }
                .accessibilityIdentifier("you.stats.heart")
            }
        } else {
            let empty = healthEmpty("Heart")
            VESSStatCard(systemImage: "heart.fill", title: "Heart", tint: VESSColor.heart, layout: .tile,
                         content: empty.content, accessibilityLabel: empty.label, action: connectHealth) { EmptyView() }
                .accessibilityIdentifier("you.stats.heart")
        }
    }

    // MARK: Steps

    @ViewBuilder
    private func stepsCard(now: Date) -> some View {
        let goal = VESSFormat.steps(Double(profile.dailyStepsTarget))
        if case .data(let snapshot) = access {
            let totals = ActivityTrends.dailyTotals(snapshot.hourlySteps, days: 7, endingOn: now, calendar: calendar).map(\.value)
            // Today's bar is the count Today shows.
            let week: [Double?] = Array(totals.dropLast()) + [Double(snapshot.steps)]
            if totals.last.flatMap({ $0 }) != nil || snapshot.steps > 0 {
                let steps = VESSFormat.steps(Double(snapshot.steps))
                VESSStatCard(
                    systemImage: "figure.walk", title: "Steps", tint: VESSColor.activity,
                    content: .value(VESSStatValue(text: String(localized: "\(steps) steps"), numbers: [steps]),
                                    detail: Text("Goal \(goal) steps")),
                    accessibilityLabel: Text("Steps, \(steps) today, goal \(goal)"),
                    action: { path.append(ActivityRoute.steps(day: now)) }
                ) {
                    VESSMiniBars(values: week, tint: VESSColor.activity)
                }
                .accessibilityIdentifier("you.stats.steps")
            } else {
                VESSStatCard(
                    systemImage: "figure.walk", title: "Steps", tint: VESSColor.activity,
                    content: .empty(message: Text("No steps recorded today"), action: nil),
                    accessibilityLabel: Text("Steps, no steps recorded today"),
                    action: { path.append(ActivityRoute.steps(day: now)) }
                ) { EmptyView() }
                .accessibilityIdentifier("you.stats.steps")
            }
        } else {
            let empty = healthEmpty("Steps")
            VESSStatCard(systemImage: "figure.walk", title: "Steps", tint: VESSColor.activity,
                         content: empty.content, accessibilityLabel: empty.label, action: connectHealth) { EmptyView() }
                .accessibilityIdentifier("you.stats.steps")
        }
    }

    // MARK: Nutrition

    @ViewBuilder
    private func nutritionCard(now: Date) -> some View {
        if store.hasFoodEntries {
            let today = calendar.startOfDay(for: now)
            let weekStart = calendar.date(byAdding: .day, value: -6, to: today) ?? today
            let weekEnd = calendar.date(byAdding: .day, value: 1, to: today) ?? now
            let drinks = store.hydrationLogs(from: weekStart, to: weekEnd)
            let week = IntakeAnalysis.dailyTotals(store.foodEntries(from: weekStart, to: weekEnd), extra: drinks.drinkEnergy,
                                                  endingOn: now, days: 7, calendar: calendar)
            if week.last?.hasEntries == true {
                let summary = DaySummary(
                    entries: store.foodEntries(on: now, calendar: calendar), hydrationLogs: store.hydrationLogs(on: now, calendar: calendar),
                    targets: profile.nutritionTargets, waterTargetMilliliters: profile.waterTargetMilliliters,
                    day: now, now: now, calendar: calendar
                )
                let kcal = VESSFormat.calories(summary.consumed.calories)
                let target = VESSFormat.calories(summary.targets.calories)
                let protein = VESSFormat.grams(summary.consumed.proteinGrams)
                VESSStatCard(
                    systemImage: "fork.knife", title: "Nutrition", tint: VESSColor.calories,
                    content: .value(VESSStatValue(text: String(localized: "\(kcal)\u{00A0}kcal"), numbers: [kcal]),
                                    detail: Text("of \(target)\u{00A0}kcal · \(protein)\u{00A0}g protein")),
                    accessibilityLabel: Text("Nutrition, \(kcal) of \(target) kilocalories today, \(protein) grams of protein"),
                    action: { path.append(FuelRoute.fuel) }
                ) {
                    VESSMiniLine(values: week.map { $0.hasEntries ? $0.nutrition.calories : nil }, tint: VESSColor.calories)
                }
                .accessibilityIdentifier("you.stats.nutrition")
            } else {
                VESSStatCard(
                    systemImage: "fork.knife", title: "Nutrition", tint: VESSColor.calories,
                    content: .empty(message: Text("Nothing logged yet today"), action: nil),
                    accessibilityLabel: Text("Nutrition, nothing logged yet today"),
                    action: { path.append(FuelRoute.fuel) }
                ) { EmptyView() }
                .accessibilityIdentifier("you.stats.nutrition")
            }
        } else {
            VESSStatCard(
                systemImage: "fork.knife", title: "Nutrition", tint: VESSColor.calories,
                content: .empty(message: nil, action: Text("Log your first meal")),
                accessibilityLabel: Text("Nutrition, log your first meal"),
                action: { openAdd(.food) }
            ) { EmptyView() }
            .accessibilityIdentifier("you.stats.nutrition")
        }
    }

    // MARK: Water

    @ViewBuilder
    private func waterCard(now: Date) -> some View {
        let logs = store.hydrationLogs(on: now, calendar: calendar)
        let progress = HydrationProgress(logs: logs, targetMilliliters: profile.waterTargetMilliliters, day: now, calendar: calendar)
        let target = VESSFormat.liters(fromMilliliters: progress.targetMilliliters)
        if logs.isEmpty {
            VESSStatCard(
                systemImage: "drop.fill", title: "Water", tint: VESSColor.water,
                content: .empty(message: Text("No drinks logged yet today"), action: Text("Log water")),
                accessibilityLabel: Text("Water, no drinks logged yet today, log water"),
                action: { path.append(HydrationRoute.hydration) }
            ) { EmptyView() }
            .accessibilityIdentifier("you.stats.water")
        } else {
            let today = calendar.startOfDay(for: now)
            let week = HydrationBreakdown.dailyTotals(
                store.hydrationLogs(from: calendar.date(byAdding: .day, value: -6, to: today) ?? today, to: now),
                days: 7, endingOn: now, calendar: calendar
            )
            let liters = VESSFormat.liters(fromMilliliters: progress.consumedMilliliters)
            VESSStatCard(
                systemImage: "drop.fill", title: "Water", tint: VESSColor.water,
                content: .value(VESSStatValue(text: String(localized: "\(liters)\u{00A0}L"), numbers: [liters]),
                                detail: Text("of \(target)\u{00A0}L")),
                accessibilityLabel: Text("Water, \(liters) of \(target) liters today"),
                action: { path.append(HydrationRoute.hydration) }
            ) {
                VESSMiniBars(values: week.map { $0.hasDrinks ? $0.countedMilliliters : nil }, tint: VESSColor.water)
            }
            .accessibilityIdentifier("you.stats.water")
        }
    }

    // MARK: Strength

    @ViewBuilder
    private func strengthCard(now: Date) -> some View {
        let sessions = store.finishedWorkoutSessions
        if sessions.isEmpty {
            VESSStatCard(
                systemImage: "dumbbell.fill", title: "Strength", tint: VESSColor.activity,
                content: .empty(message: nil, action: Text(strength.isActive ? "Resume workout" : "Start a workout")),
                accessibilityLabel: strength.isActive ? Text("Strength, resume workout") : Text("Strength, start a workout"),
                action: startWorkout
            ) { EmptyView() }
            .accessibilityIdentifier("you.stats.strength")
        } else {
            let week = StrengthWeek.current(sessions: sessions, now: now, calendar: calendar, bodyWeightKg: profile.weightKilograms)
            if week.sessionCount == 0 {
                VESSStatCard(
                    systemImage: "dumbbell.fill", title: "Strength", tint: VESSColor.activity,
                    content: .empty(message: Text("No workouts yet this week"), action: nil),
                    accessibilityLabel: Text("Strength, no workouts yet this week"),
                    action: { path.append(ActivityRoute.strengthStats) }
                ) { EmptyView() }
                .accessibilityIdentifier("you.stats.strength")
            } else {
                let display = StrengthDisplay(unit: profile.strengthWeightUnit)
                let count = week.sessionCount
                let volume = display.volume(week.volumeKg)
                let today = calendar.startOfDay(for: now)
                VESSStatCard(
                    systemImage: "dumbbell.fill", title: "Strength", tint: VESSColor.activity,
                    content: .value(VESSStatValue(text: String(localized: "\(count) sessions", comment: "You › Strength: finished sessions this week."),
                                                  numbers: [count.formatted()]),
                                    detail: week.volumeKg > 0 ? Text("This week · \(volume)") : Text("This week")),
                    accessibilityLabel: week.volumeKg > 0
                        ? Text("Strength, \(count) sessions this week, \(volume) volume")
                        : Text("Strength, \(count) sessions this week"),
                    action: { path.append(ActivityRoute.strengthStats) }
                ) {
                    VESSMiniBars(values: week.days.map { $0.day > today || $0.volumeKg == 0 ? nil : $0.volumeKg },
                                 tint: VESSColor.activity, highlightsAll: true)
                }
                .accessibilityIdentifier("you.stats.strength")
            }
        }
    }

    /// The same start as Activity's "Start strength workout": W01 over the tabs.
    private func startWorkout() {
        strength.start(title: String(localized: "Strength", comment: "The title of a new strength workout."))
        openStrength()
    }

    // MARK: Weight

    /// "Apple Health · 15 Dec" when Health's weight is the newer one.
    private func weightSource(_ sample: BodyMassSample?) -> Text {
        guard let sample else { return Text("From your profile") }
        return Text("Apple Health · \(sample.measuredAt, format: .dateTime.day().month(.abbreviated))")
    }

    @ViewBuilder
    private func weightCard(now: Date) -> some View {
        let latest = health.state.snapshot?.latestWeight
        let kilograms = BodyRules.weight(profile: profile, health: latest)
        if kilograms > 0 {
            let value = VESSFormat.quantity(kilograms)
            let fromHealth = latest.map { $0.measuredAt > profile.updatedAt } ?? false
            let history = health.state.snapshot?.weightHistory ?? []
            // Nothing about change during pregnancy.
            let showsTrend = WeightTrend.shows(profile: profile)
            let change = showsTrend ? WeightTrend.change(history, in: .month, now: now, calendar: calendar) : nil
            let line = showsTrend ? WeightTrend.line(history, in: .month, now: now, calendar: calendar) : []
            let detail: Text = change.map { change in
                let kg = change.formatted(.number.precision(.fractionLength(1)).sign(strategy: .always(includingZero: false)))
                return abs(change) < 0.05 ? Text("30-day trend: no change") : Text("30-day trend: \(kg)\u{00A0}kg")
            } ?? weightSource(fromHealth ? latest : nil)
            VESSStatCard(
                systemImage: "scalemass.fill", title: "Weight", tint: VESSColor.secondaryText,
                content: .value(VESSStatValue(text: String(localized: "\(value)\u{00A0}kg"), numbers: [value]), detail: detail),
                accessibilityLabel: Text("Weight, \(value) kilograms, \(detail)"),
                action: { path.append(ProfileRoute.weight) }
            ) {
                if line.count >= 2 {
                    VESSMiniLine(values: line.map(\.value), tint: VESSColor.text, connectsGaps: true)
                }
            }
            .accessibilityIdentifier("you.stats.weight")
        } else {
            VESSStatCard(
                systemImage: "scalemass.fill", title: "Weight", tint: VESSColor.secondaryText,
                content: .empty(message: nil, action: Text("Add your weight")),
                accessibilityLabel: Text("Weight, add your weight"),
                action: { path.append(ProfileRoute.body) }
            ) { EmptyView() }
            .accessibilityIdentifier("you.stats.weight")
        }
    }
}

// MARK: - Charts

/// Last night as a hypnogram: each stage at its own height (awake on top,
/// deep at the bottom), in shades of the sleep hue. Without stage data, one
/// bar for the night. Decorative.
struct YouSleepChart: View {
    let stages: [SleepSample]
    let start: Date
    let end: Date

    private static let rows: [SleepSample.Stage] = [.awake, .rem, .core, .deep]

    var body: some View {
        Canvas { context, size in
            let span = max(end.timeIntervalSince(start), 1)
            guard !stages.isEmpty else {
                let height = min(size.height * 0.3, 10)
                let rect = CGRect(x: 0, y: (size.height - height) / 2, width: size.width, height: height)
                context.fill(Path(roundedRect: rect, cornerRadius: height / 2), with: .color(VESSColor.sleep))
                return
            }
            let gap: CGFloat = 2
            let rowHeight = (size.height - gap * CGFloat(Self.rows.count - 1)) / CGFloat(Self.rows.count)
            for sample in stages {
                guard let row = Self.rows.firstIndex(of: sample.stage) else { continue }
                let x = size.width * CGFloat(max(sample.start.timeIntervalSince(start), 0) / span)
                let x2 = size.width * CGFloat(min(sample.end.timeIntervalSince(start), span) / span)
                let rect = CGRect(x: x, y: CGFloat(row) * (rowHeight + gap), width: max(x2 - x, 1.5), height: rowHeight)
                context.fill(Path(roundedRect: rect, cornerRadius: min(2, rowHeight / 2)), with: .color(SleepStagesBar.fill(sample.stage)))
            }
        }
        .accessibilityHidden(true)
    }
}

/// Today's heart rate, lowest to highest per hour, as thin range bars. The
/// latest hour in the heart hue, earlier ones softer, as on Heart. Decorative.
struct YouHeartRangeChart: View {
    let hours: [HourlyRange]

    var body: some View {
        Canvas { context, size in
            guard let low = hours.map(\.min).min(), let high = hours.map(\.max).max() else { return }
            let span = max(high - low, 1)
            let slots = 24
            let slot = size.width / CGFloat(slots)
            let barWidth = min(slot * 0.6, 4)
            let calendar = Calendar.current
            let latest = hours.map(\.start).max()
            for hour in hours {
                let index = calendar.component(.hour, from: hour.start)
                let top = size.height * CGFloat(1 - (hour.max - low) / span)
                let bottom = size.height * CGFloat(1 - (hour.min - low) / span)
                let rect = CGRect(x: slot * CGFloat(index) + (slot - barWidth) / 2, y: top, width: barWidth, height: max(bottom - top, barWidth))
                context.fill(Path(roundedRect: rect, cornerRadius: barWidth / 2),
                             with: .color(hour.start == latest ? VESSColor.heart : VESSColor.heart.opacity(0.5)))
            }
        }
        .accessibilityHidden(true)
    }
}

#if DEBUG
#Preview("My statistics") {
    @Previewable @State var path = NavigationPath()
    let store = LocalStore.preview()
    ScrollView {
        if let profile = store.profile {
            YouStatistics(profile: profile, path: $path)
                .padding(VESSSpacing.screenInset)
        }
    }
    .background(VESSColor.background)
    .previewEnvironment(store)
    .preferredColorScheme(.dark)
}
#endif

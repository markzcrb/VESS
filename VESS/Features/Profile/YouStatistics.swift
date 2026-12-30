import SwiftUI

/// You › My statistics: sleep and heart side by side, then steps, nutrition,
/// water, strength and weight. Real data only, worked out with the existing
/// rules; a card without data says so and offers one action. Each card
/// opens its detail screen on the You stack.
struct YouStatistics: View {
    let profile: UserProfile
    @Binding var path: NavigationPath
    /// The zoom from a card to its detail screen (`youCardDestinations`).
    let zoom: Namespace.ID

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
            VESSSectionHeader(title: "My statistics", isProminent: true)
            VStack(spacing: VESSSpacing.xs) {
                // Side by side; stacked at accessibility sizes.
                let tiles = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(spacing: VESSSpacing.xs))
                    : AnyLayout(HStackLayout(alignment: .top, spacing: VESSSpacing.xs))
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
                // Without stage data there is no hypnogram to show or describe.
                let segments = Self.hypnogram(SleepRules.stageSamples(of: night, in: snapshot.sleep), from: night.start, to: night.end)
                // The strip runs from the first stage to the last (not from
                // getting into bed), so its labels do too.
                let stripStart = segments.map(\.start).min().map { night.start.addingTimeInterval($0) } ?? night.start
                let stripEnd = segments.map(\.end).max().map { night.start.addingTimeInterval($0) } ?? night.end
                let chartSummary: Text? = segments.isEmpty ? nil : Text("Sleep stages last night, \(VESSFormat.time(stripStart)) to \(VESSFormat.time(stripEnd))",
                                        comment: "VoiceOver: You › Sleep mini chart, such as Sleep stages last night, 11:04 PM to 6:58 AM.")
                VESSStatCard(
                    systemImage: "bed.double", title: "Sleep", tint: VESSColor.sleep, layout: .tile,
                    // With the strip, bedtime and wake sit under it and the
                    // footer names the night; without it, the times are the footer.
                    content: .value(VESSStatValue(text: value, numbers: minutes >= 60 ? [hours, rest] : [rest]),
                                    detail: sleepFooter(hasStrip: chartSummary != nil, span: span, from: stripStart, to: stripEnd)),
                    accessibilityLabel: Text("Sleep, \(spoken) last night, \(VESSFormat.time(night.start)) to \(VESSFormat.time(night.end))"),
                    chartSummary: chartSummary,
                    chartAxis: chartSummary == nil ? nil : .ends(Text(verbatim: VESSFormat.time(stripStart)), Text(verbatim: VESSFormat.time(stripEnd))),
                    action: { path.append(YouCardRoute.sleep) }
                ) {
                    if let chartSummary {
                        VESSMiniChart(style: .stageStrip(segments), hue: VESSColor.sleep, summary: chartSummary)
                    }
                }
                .youZoomSource(.sleep, in: zoom)
                .accessibilityIdentifier("you.stats.sleep")
            } else {
                VESSStatCard(
                    systemImage: "bed.double", title: "Sleep", tint: VESSColor.sleep, layout: .tile,
                    content: .empty(message: Text("No sleep recorded last night"), action: nil),
                    accessibilityLabel: Text("Sleep, no sleep recorded last night"),
                    action: { path.append(YouCardRoute.sleep) }
                ) { EmptyView() }
                .youZoomSource(.sleep, in: zoom)
                .accessibilityIdentifier("you.stats.sleep")
            }
        } else {
            let empty = healthEmpty("Sleep")
            VESSStatCard(systemImage: "bed.double", title: "Sleep", tint: VESSColor.sleep, layout: .tile,
                         content: empty.content, accessibilityLabel: empty.label, action: connectHealth) { EmptyView() }
                .accessibilityIdentifier("you.stats.sleep")
        }
    }

    /// Under the value: "Last night" under the strip, whose axis shows the
    /// strip's first and last stage; at accessibility sizes, where the strip
    /// goes, those times join it; without stage data, the night's times alone.
    private func sleepFooter(hasStrip: Bool, span: String, from start: Date, to end: Date) -> Text {
        guard hasStrip else { return Text(verbatim: span) }
        guard dynamicTypeSize.isAccessibilitySize else {
            return Text("Last night", comment: "You › Sleep: the footer under last night's stage strip.")
        }
        return Text("Last night, \(VESSFormat.time(start)) – \(VESSFormat.time(end))",
                    comment: "You › Sleep at large text sizes, where the stage strip is hidden: the first and last sleep stage's times, such as Last night, 11:04 PM – 6:58 AM.")
    }

    // MARK: Heart

    @ViewBuilder
    private func heartCard(now: Date) -> some View {
        if case .data(let snapshot) = access {
            // Today's resting rate only, as on Heart; an older one is not today's.
            let resting = HeartRules.value(on: now, snapshot.restingHeartRate, calendar: calendar)
            // Only today's hours: past midnight the snapshot can still hold yesterday's.
            let hours = snapshot.heartRateToday.filter { calendar.isDate($0.start, inSameDayAs: now) }
            let range = HeartRules.rangeToday(hours)
            if let resting {
                let whole = HealthFormat.whole(resting)
                // The title names the value; the VoiceOver label below starts
                // with "Heart", so it says "resting" once.
                VESSStatCard(
                    systemImage: "heart",
                    title: LocalizedStringResource("Resting heart", comment: "You › Heart: the tile's caps title when it shows today's resting heart rate."),
                    tint: VESSColor.heart, layout: .tile,
                    content: .value(
                        VESSStatValue(text: String(localized: "\(whole)\u{00A0}bpm"), numbers: [whole]),
                        // Without a range, no footer: the title already says "Resting heart".
                        detail: range.map { Self.rangeFooter($0) }
                    ),
                    accessibilityLabel: range.map {
                        Text("Heart, resting heart rate \(whole) beats per minute, today's range \(HealthFormat.whole($0.lowerBound)) to \(HealthFormat.whole($0.upperBound))")
                    } ?? Text("Heart, resting heart rate \(whole) beats per minute"),
                    chartSummary: range.map { Self.heartSummary($0) },
                    chartAxis: range.map { _ in Self.hourAxis },
                    action: { path.append(YouCardRoute.heart) }
                ) {
                    YouHeartRangeChart(hours: hours, resting: resting, calendar: calendar)
                }
                .youZoomSource(.heart, in: zoom)
                .accessibilityIdentifier("you.stats.heart")
            } else if let range {
                let low = HealthFormat.whole(range.lowerBound)
                let high = HealthFormat.whole(range.upperBound)
                VESSStatCard(
                    systemImage: "heart", title: "Heart", tint: VESSColor.heart, layout: .tile,
                    content: .value(VESSStatValue(text: String(localized: "\(HealthFormat.range(range))\u{00A0}bpm"), numbers: [low, high]),
                                    // The value is the range, so the footer only names it.
                                    detail: Text("Today's range", comment: "You › Heart: under today's lowest and highest heart rate, such as 49–142 bpm.")),
                    accessibilityLabel: Text("Heart, today's range \(low) to \(high) beats per minute"),
                    chartSummary: Self.heartSummary(range),
                    chartAxis: Self.hourAxis,
                    action: { path.append(YouCardRoute.heart) }
                ) {
                    YouHeartRangeChart(hours: hours, resting: nil, calendar: calendar)
                }
                .youZoomSource(.heart, in: zoom)
                .accessibilityIdentifier("you.stats.heart")
            } else {
                VESSStatCard(
                    systemImage: "heart", title: "Heart", tint: VESSColor.heart, layout: .tile,
                    content: .empty(message: Text("No heart rate recorded today"), action: nil),
                    accessibilityLabel: Text("Heart, no heart rate recorded today"),
                    action: { path.append(YouCardRoute.heart) }
                ) { EmptyView() }
                .youZoomSource(.heart, in: zoom)
                .accessibilityIdentifier("you.stats.heart")
            }
        } else {
            let empty = healthEmpty("Heart")
            VESSStatCard(systemImage: "heart", title: "Heart", tint: VESSColor.heart, layout: .tile,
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
                let chartSummary: Text? = Self.extremes(week.compactMap { $0 }.filter { $0 > 0 }, format: VESSFormat.steps).map { low, high in
                    low == high
                        ? Text("Last 7 days, \(high) steps", comment: "VoiceOver: You › Steps mini chart when every day has the same count.")
                        : Text("Last 7 days, between \(low) and \(high) steps", comment: "VoiceOver: You › Steps mini chart, lowest and highest day.")
                }
                VESSStatCard(
                    systemImage: "figure.walk", title: "Steps", tint: VESSColor.activity,
                    content: .value(VESSStatValue(text: String(localized: "\(steps) steps"), numbers: [steps]),
                                    detail: Text("\(goal) steps goal", comment: "You › Steps: the daily step goal, such as 8,000 steps goal.")),
                    accessibilityLabel: Text("Steps, \(steps) today, goal \(goal)"),
                    // No summary over a week of zero days: nothing is drawn.
                    chartSummary: chartSummary,
                    action: { path.append(YouCardRoute.steps(day: now)) }
                ) {
                    if let chartSummary {
                        VESSMiniChart(style: .bars(week), hue: VESSColor.activity, reference: Double(profile.dailyStepsTarget), summary: chartSummary)
                    }
                }
                .youZoomSource(.steps(day: now), in: zoom)
                .accessibilityIdentifier("you.stats.steps")
            } else {
                VESSStatCard(
                    systemImage: "figure.walk", title: "Steps", tint: VESSColor.activity,
                    content: .empty(message: Text("No steps recorded today"), action: nil),
                    accessibilityLabel: Text("Steps, no steps recorded today"),
                    action: { path.append(YouCardRoute.steps(day: now)) }
                ) { EmptyView() }
                .youZoomSource(.steps(day: now), in: zoom)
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
                let chartSummary: Text = Self.extremes(week.filter(\.hasEntries).map(\.nutrition.calories), format: VESSFormat.calories).map { low, high in
                    low == high
                        ? Text("Logged energy, last 7 days, \(high) kilocalories", comment: "VoiceOver: You › Nutrition mini chart when every logged day has the same energy.")
                        : Text("Logged energy, last 7 days, between \(low) and \(high) kilocalories", comment: "VoiceOver: You › Nutrition mini chart, lowest and highest logged day.")
                } ?? Text(verbatim: "")
                VESSStatCard(
                    systemImage: "fork.knife", title: "Nutrition", tint: VESSColor.calories,
                    content: .value(VESSStatValue(text: String(localized: "\(kcal)\u{00A0}kcal"), numbers: [kcal]),
                                    detail: Text("\(target)\u{00A0}kcal goal · \(protein)\u{00A0}g protein", comment: "You › Nutrition: the calorie target and today's protein, such as 2,400 kcal goal · 108 g protein.")),
                    accessibilityLabel: Text("Nutrition, \(kcal) of \(target) kilocalories today, \(protein) grams of protein"),
                    chartSummary: chartSummary,
                    action: { path.append(YouCardRoute.nutrition) }
                ) {
                    VESSMiniChart(style: .line(week.map { $0.hasEntries ? $0.nutrition.calories : nil }, markers: true), hue: VESSColor.calories,
                                  reference: summary.targets.calories, summary: chartSummary)
                }
                .youZoomSource(.nutrition, in: zoom)
                .accessibilityIdentifier("you.stats.nutrition")
            } else {
                VESSStatCard(
                    systemImage: "fork.knife", title: "Nutrition", tint: VESSColor.calories,
                    content: .empty(message: Text("Nothing logged yet today"), action: nil),
                    accessibilityLabel: Text("Nutrition, nothing logged yet today"),
                    action: { path.append(YouCardRoute.nutrition) }
                ) { EmptyView() }
                .youZoomSource(.nutrition, in: zoom)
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
                systemImage: "drop", title: "Water", tint: VESSColor.water,
                content: .empty(message: Text("No drinks logged yet today"), action: Text("Log water")),
                accessibilityLabel: Text("Water, no drinks logged yet today, log water"),
                action: { path.append(YouCardRoute.water) }
            ) { EmptyView() }
            .youZoomSource(.water, in: zoom)
            .accessibilityIdentifier("you.stats.water")
        } else {
            let today = calendar.startOfDay(for: now)
            let week = HydrationBreakdown.dailyTotals(
                store.hydrationLogs(from: calendar.date(byAdding: .day, value: -6, to: today) ?? today, to: now),
                days: 7, endingOn: now, calendar: calendar
            )
            let liters = VESSFormat.liters(fromMilliliters: progress.consumedMilliliters)
            let chartSummary: Text = Self.extremes(week.filter(\.hasDrinks).map(\.countedMilliliters), format: { VESSFormat.liters(fromMilliliters: $0) }).map { low, high in
                low == high
                    ? Text("Last 7 days, \(high) liters", comment: "VoiceOver: You › Water mini chart when every day with drinks has the same amount.")
                    : Text("Last 7 days, between \(low) and \(high) liters", comment: "VoiceOver: You › Water mini chart, lowest and highest day with drinks.")
            } ?? Text(verbatim: "")
            VESSStatCard(
                systemImage: "drop", title: "Water", tint: VESSColor.water,
                content: .value(VESSStatValue(text: String(localized: "\(liters)\u{00A0}L"), numbers: [liters]),
                                detail: Text("\(target)\u{00A0}L goal", comment: "You › Water: the daily water target, such as 2.5 L goal.")),
                accessibilityLabel: Text("Water, \(liters) of \(target) liters today"),
                chartSummary: chartSummary,
                action: { path.append(YouCardRoute.water) }
            ) {
                VESSMiniChart(style: .bars(week.map { $0.hasDrinks ? $0.countedMilliliters : nil }), hue: VESSColor.water,
                              reference: progress.targetMilliliters, summary: chartSummary)
            }
            .youZoomSource(.water, in: zoom)
            .accessibilityIdentifier("you.stats.water")
        }
    }

    // MARK: Strength

    @ViewBuilder
    private func strengthCard(now: Date) -> some View {
        let sessions = store.finishedWorkoutSessions
        if sessions.isEmpty {
            VESSStatCard(
                systemImage: "dumbbell", title: "Strength", tint: VESSColor.activity,
                content: .empty(message: nil, action: Text(strength.isActive ? "Resume workout" : "Start a workout")),
                accessibilityLabel: strength.isActive ? Text("Strength, resume workout") : Text("Strength, start a workout"),
                action: startWorkout
            ) { EmptyView() }
            .accessibilityIdentifier("you.stats.strength")
        } else {
            let week = StrengthWeek.current(sessions: sessions, now: now, calendar: calendar, bodyWeightKg: profile.weightKilograms)
            if week.sessionCount == 0 {
                VESSStatCard(
                    systemImage: "dumbbell", title: "Strength", tint: VESSColor.activity,
                    content: .empty(message: Text("No workouts yet this week"), action: nil),
                    accessibilityLabel: Text("Strength, no workouts yet this week"),
                    action: { path.append(YouCardRoute.strength) }
                ) { EmptyView() }
                .youZoomSource(.strength, in: zoom)
                .accessibilityIdentifier("you.stats.strength")
            } else {
                let display = StrengthDisplay(unit: profile.strengthWeightUnit)
                let count = week.sessionCount
                let volume = display.volume(week.volumeKg)
                let today = calendar.startOfDay(for: now)
                let dailyVolumes = week.days.map { $0.day > today || $0.volumeKg == 0 ? nil : $0.volumeKg }
                let chartSummary: Text = dailyVolumes.compactMap { $0 }.max().map {
                    Text("This week, highest daily volume \(display.volume($0))", comment: "VoiceOver: You › Strength mini chart, such as This week, highest daily volume 4,200 kg.")
                } ?? Text(verbatim: "")
                VESSStatCard(
                    systemImage: "dumbbell", title: "Strength", tint: VESSColor.activity,
                    content: .value(VESSStatValue(text: String(localized: "\(count) sessions", comment: "You › Strength: finished sessions this week."),
                                                  numbers: [count.formatted()]),
                                    detail: week.volumeKg > 0 ? Text("This week · \(volume)") : Text("This week")),
                    accessibilityLabel: week.volumeKg > 0
                        ? Text("Strength, \(count) sessions this week, \(volume) volume")
                        : Text("Strength, \(count) sessions this week"),
                    chartSummary: chartSummary,
                    action: { path.append(YouCardRoute.strength) }
                ) {
                    VESSMiniChart(style: .bars(dailyVolumes, highlightsAll: true), hue: VESSColor.activity, summary: chartSummary)
                }
                .youZoomSource(.strength, in: zoom)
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
            let fromHealth = BodyRules.isFromHealth(profile: profile, health: latest)
            let history = health.state.snapshot?.weightHistory ?? []
            // Nothing about change during pregnancy.
            let showsTrend = WeightTrend.shows(profile: profile)
            let change = showsTrend ? WeightTrend.change(history, in: .month, now: now, calendar: calendar) : nil
            let line = showsTrend ? WeightTrend.line(history, in: .month, now: now, calendar: calendar) : []
            let detail: Text = change.map { change in
                let kg = change.formatted(.number.precision(.fractionLength(1)).sign(strategy: .always(includingZero: false)))
                return abs(change) < 0.05 ? Text("30-day trend: no change") : Text("30-day trend: \(kg)\u{00A0}kg")
            } ?? weightSource(fromHealth ? latest : nil)
            let showsChart = line.count >= 2
            let chartSummary: Text? = showsChart ? Self.extremes(line.map(\.value), format: VESSFormat.quantity).map { low, high in
                low == high
                    ? Text("30-day trend, \(high) kilograms", comment: "VoiceOver: You › Weight mini chart when the trend is flat.")
                    : Text("30-day trend, between \(low) and \(high) kilograms", comment: "VoiceOver: You › Weight mini chart, lowest and highest point of the smoothed trend line.")
            } : nil
            VESSStatCard(
                systemImage: "scalemass", title: "Weight", tint: VESSColor.secondaryText,
                content: .value(VESSStatValue(text: String(localized: "\(value)\u{00A0}kg"), numbers: [value]), detail: detail),
                accessibilityLabel: Text("Weight, \(value) kilograms, \(detail)"),
                chartSummary: chartSummary,
                action: { path.append(YouCardRoute.weight) }
            ) {
                if showsChart {
                    VESSMiniChart(style: .line(line.map(\.value), markers: true), hue: VESSColor.text,
                                  reference: BodyRules.effectiveTargetWeight(profile: profile, now: now, calendar: calendar), summary: chartSummary ?? Text(verbatim: ""))
                }
            }
            .youZoomSource(.weight, in: zoom)
            .accessibilityIdentifier("you.stats.weight")
        } else {
            VESSStatCard(
                systemImage: "scalemass", title: "Weight", tint: VESSColor.secondaryText,
                content: .empty(message: nil, action: Text("Add your weight")),
                accessibilityLabel: Text("Weight, add your weight"),
                action: { path.append(ProfileRoute.body) }
            ) { EmptyView() }
            .accessibilityIdentifier("you.stats.weight")
        }
    }
}

// MARK: - Zoom to detail

/// What a My statistics card opens on the You stack: the same screens as
/// the shared routes, pushed with a zoom from the card. Empty states that
/// do something else (connect Apple Health, add a meal or weight, start a
/// workout) keep their own routes and the standard push.
enum YouCardRoute: Hashable {
    case sleep, heart, steps(day: Date), nutrition, water, strength, weight

    /// The card the zoom starts from. Steps leaves out its day, so the card
    /// and the pushed screen match even though the card re-reads the clock.
    fileprivate var sourceID: String {
        switch self {
        case .sleep: "sleep"
        case .heart: "heart"
        case .steps: "steps"
        case .nutrition: "nutrition"
        case .water: "water"
        case .strength: "strength"
        case .weight: "weight"
        }
    }
}

extension View {
    /// The You stack's card destinations, each zooming from its card.
    func youCardDestinations(zoom: Namespace.ID) -> some View {
        navigationDestination(for: YouCardRoute.self) { route in
            Group {
                switch route {
                case .sleep: SleepView()
                case .heart: HeartView()
                case .steps(let day): StepsDetailView(day: day)
                case .nutrition: FuelView()
                case .water: HydrationView()
                case .strength: StrengthStatsView()
                case .weight: WeightDetailView()
                }
            }
            .modifier(YouZoomTransition(sourceID: route.sourceID, zoom: zoom))
        }
    }

    /// Marks a stat card as where its detail screen zooms from, clipped
    /// to the card's corners.
    fileprivate func youZoomSource(_ route: YouCardRoute, in zoom: Namespace.ID) -> some View {
        matchedTransitionSource(id: route.sourceID, in: zoom) { source in
            source.clipShape(RoundedRectangle(cornerRadius: VESSRadius.large, style: .continuous))
        }
    }
}

/// The zoom from a card; with Reduce Motion, a cross-fade where the system
/// offers one (iOS 27) and the standard push before that. Navigation
/// transitions take no `Animation`, so the system sets the timing.
private struct YouZoomTransition: ViewModifier {
    let sourceID: String
    let zoom: Namespace.ID

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if !reduceMotion {
            content.navigationTransition(.zoom(sourceID: sourceID, in: zoom))
        } else if #available(iOS 27, *) {
            content.navigationTransition(.crossFade)
        } else {
            content
        }
    }
}

// MARK: - Chart summaries

extension YouStatistics {
    /// The lowest and highest of `values`, formatted; nil without values.
    /// Equal when they read the same, so a flat week says one number.
    fileprivate static func extremes(_ values: [Double], format: (Double) -> String) -> (low: String, high: String)? {
        guard let low = values.min(), let high = values.max() else { return nil }
        return (format(low), format(high))
    }

    /// "49–142 today's range": one phrase, the numbers in primary ink and bold.
    fileprivate static func rangeFooter(_ range: ClosedRange<Double>) -> Text {
        let numbers = HealthFormat.range(range)
        var phrase = AttributedString(localized: "\(numbers) today's range",
                                      comment: "You › Heart: today's lowest and highest heart rate, such as 49–142 today's range.")
        if let span = phrase.range(of: numbers) {
            phrase[span].foregroundColor = VESSColor.text
            phrase[span].inlinePresentationIntent = .stronglyEmphasized
        }
        return Text(phrase)
    }

    /// Hours 0, 6, 12 and 18 under the heart chart's 24 hourly slots.
    fileprivate static var hourAxis: VESSStatCard<YouHeartRangeChart>.ChartAxis {
        .columns([0, 6, 12, 18].map { Text(verbatim: $0.formatted()) })
    }

    fileprivate static func heartSummary(_ range: ClosedRange<Double>) -> Text {
        Text("Today's heart rate by hour, between \(HealthFormat.whole(range.lowerBound)) and \(HealthFormat.whole(range.upperBound)) beats per minute",
             comment: "VoiceOver: You › Heart mini chart, lowest and highest heart rate today.")
    }

    /// Last night's stages for the mini hypnogram, in seconds since
    /// bedtime. Empty without stage data (in-bed or unspecified sleep only).
    fileprivate static func hypnogram(_ samples: [SleepSample], from start: Date, to end: Date) -> [VESSMiniChart.HypnogramSegment] {
        let span = max(end.timeIntervalSince(start), 1)
        let segments = samples.compactMap { sample -> VESSMiniChart.HypnogramSegment? in
            let stage: VESSMiniChart.SleepStage
            switch sample.stage {
            case .awake: stage = .awake
            case .rem: stage = .rem
            case .core: stage = .core
            case .deep: stage = .deep
            case .inBed, .asleep: return nil
            }
            return VESSMiniChart.HypnogramSegment(
                stage: stage,
                start: min(max(sample.start.timeIntervalSince(start), 0), span),
                end: min(max(sample.end.timeIntervalSince(start), 0), span)
            )
        }
        return segments
    }
}

// MARK: - Charts

/// Today's heart rate, lowest to highest per hour, as thin range bars. The
/// latest hour in the heart hue, earlier ones softer, as on Heart; a quiet
/// hairline at today's resting rate when there is one, behind the bars.
/// Decorative.
struct YouHeartRangeChart: View {
    let hours: [HourlyRange]
    let resting: Double?
    let calendar: Calendar

    var body: some View {
        Canvas { context, size in
            guard let lowest = hours.map(\.min).min(), let highest = hours.map(\.max).max() else { return }
            let low = min(lowest, resting ?? lowest)
            let high = max(highest, resting ?? highest)
            let span = max(high - low, 1)
            if let resting {
                let y = size.height * CGFloat(1 - (resting - low) / span)
                var line = Path()
                line.move(to: CGPoint(x: 0, y: y))
                line.addLine(to: CGPoint(x: size.width, y: y))
                context.stroke(line, with: .color(VESSColor.chartMuted), lineWidth: VESSSize.hairlineThin)
            }
            let slots = 24
            let slot = size.width / CGFloat(slots)
            let barWidth = min(slot * 0.6, 4)
            let latest = hours.map(\.start).max()
            for hour in hours {
                let index = calendar.component(.hour, from: hour.start)
                let top = size.height * CGFloat(1 - (hour.max - low) / span)
                let bottom = size.height * CGFloat(1 - (hour.min - low) / span)
                let rect = CGRect(x: slot * CGFloat(index) + (slot - barWidth) / 2, y: top, width: barWidth, height: max(bottom - top, barWidth))
                let bar = Path(roundedRect: rect, cornerRadius: barWidth / 2)
                // The softer bars are translucent: the card first, so the
                // resting line stays behind them instead of showing through.
                context.fill(bar, with: .color(VESSColor.card))
                context.fill(bar, with: .color(hour.start == latest ? VESSColor.heart : VESSColor.heart.opacity(0.5)))
            }
        }
        .accessibilityHidden(true)
    }
}

#if DEBUG
#Preview("My statistics") {
    @Previewable @State var path = NavigationPath()
    @Previewable @Namespace var zoom
    let store = LocalStore.preview()
    ScrollView {
        if let profile = store.profile {
            YouStatistics(profile: profile, path: $path, zoom: zoom)
                .padding(VESSSpacing.screenInset)
        }
    }
    .background(VESSColor.background)
    .previewEnvironment(store)
    .preferredColorScheme(.dark)
}
#endif

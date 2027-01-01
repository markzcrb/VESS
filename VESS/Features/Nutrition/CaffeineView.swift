import SwiftUI

/// Caffeine for a day: what was logged against the 400 mg daily limit, an
/// estimate of what's still in the body (5-hour half-life) with the amount at
/// 22:00, and a grid to log a caffeinated drink in one tap. Reached from
/// Nutrition › Drinks and from the Add a drink sheet.
struct CaffeineView: View {
    let day: Date

    @Environment(LocalStore.self) private var store
    @Environment(FoodLogUndo.self) private var undo
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showError = false
    /// One height for every symbol, so titles line up across tiles.
    @ScaledMetric(relativeTo: .body) private var iconHeight: CGFloat = 22

    private let calendar = Calendar.current

    /// Every drink with caffeine, in catalog order.
    /// The offered drinks with caffeine, in the sheet's order (cola is no
    /// longer offered, so it doesn't repeat the soft drink).
    private static let caffeinated = DrinkCategory.allCases.flatMap(\.presets).filter { $0.caffeineMilligramsPer100Milliliters > 0 }

    var body: some View {
        let now = AppClock.now
        let isToday = calendar.isDate(day, inSameDayAs: now)
        let start = calendar.startOfDay(for: day)
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? now
        // The evening before still counts toward what's in the body.
        let logs = store.hydrationLogs(from: start.addingTimeInterval(-24 * 3600), to: end)
        let dayLogs = logs.filter { calendar.isDate($0.loggedAt, inSameDayAs: day) && $0.caffeineMilligrams > 0 }
        let total = CaffeineModel.total(logs, on: day, calendar: calendar)
        let evening = CaffeineModel.evening(of: day, calendar: calendar)

        ScrollView {
            VStack(alignment: .leading, spacing: VESSSpacing.section) {
                summary(total: total, isToday: isToday)
                inYourSystem(logs: logs, start: start, end: end, evening: evening, now: isToday ? now : nil)
                quickLog(isToday: isToday)
                if !dayLogs.isEmpty {
                    VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
                        VESSSectionHeader(title: isToday ? "Today's caffeine" : "That day's caffeine")
                        VESSRowGroup {
                            ForEach(dayLogs.sorted(by: HydrationLog.isNewerFirst)) { log in
                                DrinkLogRow(log: log, value: .caffeine)
                            }
                        }
                    }
                    // One card per drink under the card-row header.
                    .vessRowStyle(.cards)
                }
            }
            .padding(.horizontal, VESSSpacing.screenInset)
            .padding(.bottom, VESSSpacing.huge)
            // Every section header bold and in sentence case.
            .vessSentenceCaseHeaders()
        }
        .vessScreenBackground(.caffeine)
        .vessDetailTitle("Caffeine")
        .vessHidesTabBar()
        .vessErrorAlert(isPresented: $showError)
    }

    // MARK: Sections

    /// The ring: mg logged against the limit. Above it, a calm line.
    private func summary(total: Double, isToday: Bool) -> some View {
        let limit = CaffeineModel.dailyLimit(for: store.profile)
        return VStack(spacing: VESSSpacing.lg) {
            VESSScoreRing(
                value: VESSFormat.grams(total),
                unit: "mg",
                label: "Caffeine",
                sublabel: Text("of \(VESSFormat.grams(limit))\u{00A0}mg \(isToday ? Text("today") : Text("that day"))"),
                progress: min(CaffeineModel.limitShare(of: total, limit: limit), 1),
                metric: .carbs,
                day: day
            )
            if total > limit {
                Text("\(VESSFormat.grams(total - limit))\u{00A0}mg above the \(VESSFormat.grams(limit))\u{00A0}mg daily limit.")
                    .vessTextStyle(.bodyM)
                    .foregroundStyle(VESSColor.secondaryText)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .vessOnBand()
    }

    /// The decay curve as a chart card: the estimate at 22:00 as the
    /// headline, a line at now and a dot at 22:00. Scrubbing shows the
    /// estimate at that time and fills the area up to it.
    private func inYourSystem(logs: [HydrationLog], start: Date, end: Date, evening: Date, now: Date?) -> some View {
        let chartStart = calendar.date(bySettingHour: 6, minute: 0, second: 0, of: start) ?? start
        let points = CaffeineModel.curve(logs, from: chartStart, to: end)
        let atEvening = CaffeineModel.remaining(logs, at: evening)
        let peak = max(points.map(\.milligrams).max() ?? 0, 50)
        let eveningPoint = points.min { abs($0.date.timeIntervalSince(evening)) < abs($1.date.timeIntervalSince(evening)) }
        let hours = [6, 12, 18, 24].compactMap { calendar.date(byAdding: .hour, value: $0, to: start) }
        let series = VESSChartSeries(
            points: points.map { VESSChartPoint(date: $0.date, value: $0.milligrams) },
            style: .area,
            xAxis: .hours(hours),
            xDomain: chartStart...end,
            yDomain: 0...(peak * 1.15),
            highlight: eveningPoint.map { VESSChartPoint(date: $0.date, value: $0.milligrams) },
            marker: now,
            axisLabel: { "\(VESSFormat.grams($0))\u{00A0}" + String(localized: "mg") }
        )
        return VStack(alignment: .leading, spacing: VESSSpacing.md) {
            VESSChartCard(
                title: Text("In your system"),
                hue: VESSColor.carbs,
                series: series,
                summary: summary(logs: logs, now: now, atEvening: atEvening)
            ) { selected in
                if let selected, let value = selected.value {
                    return VESSChartHeadline(value: "≈\u{00A0}\(VESSFormat.grams(value))", unit: String(localized: "mg"),
                                             caption: Text("Estimate at \(VESSFormat.time(selected.date))"),
                                             spokenValue: String(localized: "about \(VESSFormat.grams(value)) mg"))
                }
                // Today the 22:00 estimate still grows with every drink logged.
                return VESSChartHeadline(value: "≈\u{00A0}\(VESSFormat.grams(atEvening))", unit: String(localized: "mg"),
                                         caption: now == nil ? Text("Estimate at \(VESSFormat.time(evening))")
                                             : Text("Estimate at \(VESSFormat.time(evening)), from drinks logged so far"),
                                         spokenValue: String(localized: "about \(VESSFormat.grams(atEvening)) mg"))
            }
            Text("An estimate: caffeine halves about every \(VESSFormat.quantity(CaffeineModel.halfLifeHours)) hours, and this differs from person to person.")
                .vessTextStyle(.caption)
                .foregroundStyle(VESSColor.tertiaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// The chart for VoiceOver, as one full sentence: with now on today.
    private func summary(logs: [HydrationLog], now: Date?, atEvening: Double) -> Text {
        let evening = VESSFormat.grams(atEvening)
        guard let now else { return Text("Estimated caffeine in your system: about \(evening) mg at 22:00") }
        let current = VESSFormat.grams(CaffeineModel.remaining(logs, at: now))
        return Text("Estimated caffeine in your system: about \(current) mg now, about \(evening) mg at 22:00")
    }

    /// One tap logs a typical serving now (noon for an earlier day).
    private func quickLog(isToday: Bool) -> some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: VESSSpacing.sm), count: dynamicTypeSize.isAccessibilitySize ? 1 : 2)
        return VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            VESSSectionHeader(title: "Log caffeine")
            LazyVGrid(columns: columns, spacing: VESSSpacing.sm) {
                ForEach(Self.caffeinated, id: \.self) { preset in
                    tile(preset)
                }
            }
            Text("Typical values for a standard serving.")
                .vessTextStyle(.caption)
                .foregroundStyle(VESSColor.tertiaryText)
        }
    }

    private func tile(_ preset: DrinkPreset) -> some View {
        let volume = preset.defaultVolumeMilliliters
        let milligrams = preset.caffeineMilligramsPer100Milliliters * volume / 100
        let shape = RoundedRectangle(cornerRadius: VESSRadius.thumbnail, style: .continuous)
        return Button {
            log(preset)
        } label: {
            // Icon and "+" on top, so the name and amounts get the full width
            // and never break mid-word.
            VStack(alignment: .leading, spacing: VESSSpacing.xs) {
                HStack {
                    Image(systemName: preset.symbol)
                        .foregroundStyle(VESSColor.secondaryText)
                        .frame(height: iconHeight)
                    Spacer(minLength: VESSSpacing.sm)
                    Image(systemName: "plus")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(VESSColor.tertiaryText)
                }
                .accessibilityHidden(true)
                Text(preset.title)
                    .vessTextStyle(.bodyMStrong)
                    .foregroundStyle(VESSColor.text)
                // Non-breaking spaces keep "250 ml" and "125 mg" whole.
                Text("\(VESSFormat.milliliters(volume))\u{00A0}ml · \(VESSFormat.grams(milligrams))\u{00A0}mg")
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(VESSSpacing.md)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .frame(minHeight: VESSHitTarget.minimum)
            .background(VESSColor.fill, in: shape)
            .overlay(shape.strokeBorder(VESSColor.divider))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(Text(preset.title)), \(VESSFormat.milliliters(volume))\u{00A0}ml, \(VESSFormat.grams(milligrams))\u{00A0}mg caffeine"))
        .accessibilityHint("Logs it")
        .accessibilityIdentifier("caffeine.log.\(preset.rawValue)")
    }

    // MARK: Actions

    private func log(_ preset: DrinkPreset) {
        guard let profile = store.profile else { return }
        let volume = preset.defaultVolumeMilliliters
        let drink = preset.drink(
            name: String(localized: preset.title),
            hydrationContributionPercent: DrinkFacts.contributionPercent(preset, profile: profile)
        )
        let log = drink.log(userID: profile.id, volumeMilliliters: volume, at: DrinkTime.defaultTime(on: day, calendar: calendar))
        do {
            try store.add(log)
            undo.show(Text("Added \(VESSFormat.milliliters(volume))\u{00A0}ml of \(drink.name)")) { store in
                try store.deleteHydrationLog(id: log.id)
            }
        } catch {
            showError = true
        }
    }
}

#if DEBUG
#Preview("Caffeine · Dark") {
    NavigationStack {
        CaffeineView(day: AppClock.now)
    }
    .previewEnvironment(LocalStore.preview())
    .preferredColorScheme(.dark)
}

#Preview("Caffeine · Light") {
    NavigationStack {
        CaffeineView(day: AppClock.now)
    }
    .previewEnvironment(LocalStore.preview())
    .preferredColorScheme(.light)
}
#endif

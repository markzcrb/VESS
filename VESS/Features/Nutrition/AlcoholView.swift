import SwiftUI

/// A01 Alcohol: what was logged, as facts. No ring, no target and no score:
/// alcohol is never a goal, and the page never praises, blames or suggests
/// drinking. Pushed from W01 › Alcohol, the drink sheet's Alcohol group and
/// Insights. Never on Today. With `pregnant` the page stays neutral and
/// offers no tips.
struct AlcoholView: View {
    /// Inside the drink sheet: Log a drink goes back to it instead of
    /// opening another.
    var onLogDrink: (() -> Void)?

    @Environment(LocalStore.self) private var store
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.vessSheetPushContext) private var sheetPush
    @State private var logsDrink = false
    @State private var showsInfo = false

    private let calendar = Calendar.current

    var body: some View {
        let now = AppClock.now
        let start = calendar.startOfDay(for: now)
        let monthStart = calendar.date(byAdding: .day, value: -29, to: start) ?? start
        let weeksStart = calendar.date(byAdding: .weekOfYear, value: -7, to: start) ?? start
        let logs = store.hydrationLogs(from: min(monthStart, weeksStart), to: now)
        let week = AlcoholRules.period(logs, days: 7, endingOn: now, calendar: calendar)
        let month = AlcoholRules.period(logs, days: 30, endingOn: now, calendar: calendar)
        let weekStart = week.days.first?.day ?? start
        let weekLogs = AlcoholRules.alcoholic(logs).filter { $0.loggedAt >= weekStart }.sorted(by: HydrationLog.isNewerFirst)
        let pregnant = store.profile?.pregnant ?? false

        ScrollView {
            VStack(alignment: .leading, spacing: VESSSpacing.section) {
                hero(week)
                Text(Self.headline(week))
                    .vessTextStyle(.editorialL)
                    .foregroundStyle(VESSColor.text)
                    .fixedSize(horizontal: false, vertical: true)
                logged(weekLogs)
                lastThirty(month, logs: logs.filter { $0.loggedAt >= monthStart })
                perWeek(AlcoholRules.weeks(logs, count: 7, endingOn: now, calendar: calendar))
                VESSRowGroup {
                    NavigationLink {
                        SoberView(startKind: .alcohol)
                            .vessRowStyle(.hairline)
                            .vessSentenceCaseHeaders(false)
                            .vessSheetPush("Sober", in: sheetPush)
                    } label: {
                        VESSListRow(systemImage: "calendar.badge.checkmark", title: Text("Start an alcohol-free streak"), subtitle: Text("Sober: one day at a time"))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("alcohol.streak")
                }
                .vessRowStyle(.cards)
                ActivityFootnote(text: Text(pregnant
                    ? "Alcohol counts in your energy, not in Fuel or water. UMEVA shows what you log and doesn't judge it."
                    : "Alcohol counts in your energy, not in Fuel or water. UMEVA shows what you log and doesn't judge it. If you'd like support with drinking, your doctor can help."))
                HowItsCalculatedLink(anchor: .alcohol)
            }
            .padding(.horizontal, VESSSpacing.screenInset)
            .padding(.bottom, VESSSpacing.huge)
            // Section headers in sentence case; the log and the 30-day
            // figures are card rows.
            .vessSentenceCaseHeaders()
        }
        .vessScreenBackground(.alcohol)
        .vessDetailTitle("Alcohol")
        .vessHidesTabBar()
        .sheet(isPresented: $logsDrink) { AddDrinkSheet(day: now, initialCategory: .alcohol) }
        .vessHeaderAccessory {
            VESSToolbarInfoButton(label: "One standard drink") { showsInfo = true }
                .foregroundStyle(VESSColor.text)
        }
        .sheet(isPresented: $showsInfo) { AlcoholInfoSheet() }
    }

    // MARK: Sections

    /// "3,5 drinks · on 2 days · 5 alcohol-free days", then the seven days:
    /// a filled circle with the drinks, or an empty one for none.
    private func hero(_ week: AlcoholRules.Period) -> some View {
        VStack(spacing: VESSSpacing.md) {
            Text("Last 7 days")
                .vessTextStyle(.labelCaps)
                .foregroundStyle(VESSColor.text)
            VESSMetric(
                value: Text(VESSFormat.quantity(week.totalDrinks)),
                context: Text(week.totalDrinks == 1 ? "drink" : "drinks"),
                style: .displayHero
            )
            .foregroundStyle(VESSColor.text)
            Text("on ^[\(week.drinkingDays) day](inflect: true) · ^[\(week.alcoholFreeDays) alcohol-free day](inflect: true)")
                .vessTextStyle(.bodyS)
                .foregroundStyle(VESSColor.secondaryText)
            HStack(spacing: 0) {
                ForEach(week.days, id: \.day) { day in
                    DayCircle(day: day)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.top, VESSSpacing.xs)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("alcohol.hero")
        .vessOnBand()
    }

    /// Factual: how many days with a drink and without. Nothing else.
    static func headline(_ week: AlcoholRules.Period) -> LocalizedStringResource {
        if week.drinkingDays == 0 { return "No alcohol logged in the last 7 days." }
        return "^[\(week.drinkingDays) day](inflect: true) with a drink in the last 7, and \(week.alcoholFreeDays) without."
    }

    private func logged(_ logs: [HydrationLog]) -> some View {
        VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
            VESSSectionHeader(title: "What you logged")
            if logs.isEmpty {
                Text("Nothing logged this week.")
                    .vessTextStyle(.bodyM)
                    .foregroundStyle(VESSColor.secondaryText)
                    // Lines up with the card-row header above it.
                    .padding(.horizontal, VESSRowCard.headerInset)
            } else {
                VESSRowGroup {
                    ForEach(logs) { log in
                        VESSListRow(title: Text(Self.title(log)), subtitle: Self.subtitle(log),
                                    value: Text("\(VESSFormat.calories(log.alcoholCalories))\u{00A0}kcal"), showsChevron: false)
                    }
                }
                .vessListChanges(logs.map(\.id))
            }
            Button("Log a drink") {
                if let onLogDrink { onLogDrink() } else { logsDrink = true }
            }
            .buttonStyle(.vessSecondary)
            .padding(.top, VESSSpacing.xs)
            .accessibilityIdentifier("alcohol.logDrink")
        }
        // One card per drink under the card-row header.
        .vessRowStyle(.cards)
    }

    /// "Wine · 150 ml · 12,5 %".
    static func title(_ log: HydrationLog) -> String {
        let volume = "\(VESSFormat.milliliters(log.volumeMilliliters))\u{00A0}ml"
        guard let abv = AlcoholRules.percentByVolume(grams: log.alcoholGrams ?? 0, milliliters: log.volumeMilliliters) else {
            return "\(log.drinkName) · \(volume)"
        }
        return "\(log.drinkName) · \(volume) · \(VESSFormat.number(abv, fractionLength: 0...1))\u{00A0}%"
    }

    /// "Saturday 20:22 · 1,5 drinks".
    static func subtitle(_ log: HydrationLog) -> Text {
        let day = log.loggedAt.formatted(.dateTime.weekday(.wide))
        return Text("\(day) \(VESSFormat.time(log.loggedAt)) · \(DrinkFacts.drinksText(AlcoholRules.drinks(log)))")
    }

    private func lastThirty(_ month: AlcoholRules.Period, logs: [HydrationLog]) -> some View {
        VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
            VESSSectionHeader(title: "Last 30 days")
            VESSRowGroup {
                VESSListRow(title: Text("Drinks per week, average"), value: Text(VESSFormat.number(AlcoholRules.averagePerWeek(month), fractionLength: 1...1)), showsChevron: false)
                VESSListRow(title: Text("Alcohol-free days"), value: Text("\(month.alcoholFreeDays) of \(month.days.count)"), showsChevron: false)
                VESSListRow(title: Text("Energy from alcohol"), value: Text("\(VESSFormat.calories(month.calories))\u{00A0}kcal"), showsChevron: false)
                if let most = AlcoholRules.mostLogged(logs) {
                    VESSListRow(title: Text("Most logged"), value: Text(verbatim: most), showsChevron: false)
                }
            }
        }
        // One card per figure.
        .vessRowStyle(.cards)
    }

    private func perWeek(_ weeks: [AlcoholRules.Week]) -> some View {
        VStack(alignment: .leading, spacing: VESSSpacing.md) {
            VESSSectionHeader(title: "Drinks per week · Last 7 weeks")
            VESSWeekBars(
                bars: weeks.map { .init(day: $0.start, value: $0.drinks) },
                target: nil,
                targetLabel: nil,
                tint: VESSColor.alcohol,
                labels: weeks.map { "\($0.number)" }
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Drinks per week")
            .accessibilityValue(Text(weeks.map { "Week \($0.number): \(VESSFormat.quantity($0.drinks))" }.joined(separator: ", ")))
        }
    }

    /// "10 g of pure alcohol: about 250 ml of 5 % beer, 100 ml of 12,5 % wine
    /// or 30 ml of 40 % spirit", from `AlcoholRules`.
    static var standardDrink: String {
        func amount(_ abv: Double) -> String {
            let ml = (AlcoholRules.millilitersForOneDrink(percentByVolume: abv) / 10).rounded() * 10
            return "\(VESSFormat.milliliters(ml))\u{00A0}ml of \(VESSFormat.number(abv, fractionLength: 0...1))\u{00A0}%"
        }
        let grams = VESSFormat.grams(AlcoholRules.gramsPerStandardDrink)
        return String(localized: "\(grams)\u{00A0}g of pure alcohol: about \(amount(5)) beer, \(amount(12.5)) wine or \(amount(40)) spirit.")
    }
}

/// One day of the strip: filled in the alcohol hue with the drinks on a
/// day with any, empty on an alcohol-free day; the weekday under it.
private struct DayCircle: View {
    let day: AlcoholRules.Day

    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 38

    var body: some View {
        VStack(spacing: VESSSpacing.xs) {
            ZStack {
                Circle()
                    .fill(day.isAlcoholFree ? Color.clear : VESSColor.alcohol.opacity(0.35))
                Circle()
                    .strokeBorder(day.isAlcoholFree ? VESSColor.borderStrong : VESSColor.alcohol, lineWidth: 1)
                if !day.isAlcoholFree {
                    Text(verbatim: VESSFormat.number(day.drinks, fractionLength: 1...1))
                        .vessTextStyle(.caption)
                        .monospacedDigit()
                        .foregroundStyle(VESSColor.text)
                        .minimumScaleFactor(0.7)
                }
            }
            .frame(width: min(size, 46), height: min(size, 46))
            Text(day.day, format: .dateTime.weekday(.narrow))
                .vessTextStyle(.caption)
                .foregroundStyle(VESSColor.tertiaryText)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(day.day, format: .dateTime.weekday(.wide)))
        .accessibilityValue(day.isAlcoholFree ? Text("Alcohol-free") : DrinkFacts.drinksText(day.drinks))
    }
}

/// A01's info: what one standard drink is, and how alcohol's energy counts.
private struct AlcoholInfoSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: VESSSpacing.lg) {
                VESSSectionHeader(title: "One standard drink")
                Text(AlcoholView.standardDrink)
                    .vessTextStyle(.bodyM)
                    .foregroundStyle(VESSColor.text)
                    .fixedSize(horizontal: false, vertical: true)
                VESSSectionHeader(title: "Energy")
                Text("Alcohol counts in your energy, at 7 kcal a gram on top of the drink's other kcal. It doesn't count in Fuel or toward water.")
                    .vessTextStyle(.bodyM)
                    .foregroundStyle(VESSColor.text)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
            }
            .padding(.horizontal, VESSSpacing.screenInset)
            .vessContentTop(VESSSpacing.md)
            .vessSheetHeader("Alcohol", leading: .close { dismiss() })
        }
        .presentationDetents([.medium])
    }
}

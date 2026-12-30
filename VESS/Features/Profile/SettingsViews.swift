import SwiftUI
import UniformTypeIdentifiers

// MARK: - E05 Apple Health

/// What VESS reads from Apple Health, read-only. iOS controls access, so the
/// four types are plain rows, not switches.
struct AppleHealthView: View {
    @Environment(LocalStore.self) private var store
    @Environment(HealthDataStore.self) private var health

    var body: some View {
        let stepsTarget = store.profile?.dailyStepsTarget ?? UserProfile.defaultStepsTarget

        ProfilePage(title: "Apple Health") {
            ProfileIntro(title: "Read-only, on your terms.", text: "UMEVA reads movement, sleep, heart and body data from Apple Health to show it in Activity, Today, Health and You. It never writes to Health.")

            VESSRowGroup {
                VESSListRow(title: Text("Status"), value: Text(health.state.statusTitle), showsChevron: false)
                VESSListRow(
                    title: Text("Last sync"),
                    value: health.state.snapshot.map { Text(VESSFormat.time($0.updatedAt)) } ?? Text(verbatim: "—"),
                    showsChevron: false
                )
            }
            .vessHairlineBottom()

            VStack(alignment: .leading, spacing: VESSSpacing.xs) {
                VESSSectionHeader(title: "Read from Health")
                VESSRowGroup {
                    VESSListRow(title: Text("Steps"), showsChevron: false)
                    VESSListRow(title: Text("Workouts"), showsChevron: false)
                    VESSListRow(title: Text("Active energy"), showsChevron: false)
                    VESSListRow(title: Text("Weight, body fat and waist"), showsChevron: false)
                    VESSListRow(title: Text("Sleep analysis"), showsChevron: false)
                    VESSListRow(title: Text("Heart rate, resting, walking and HRV"), showsChevron: false)
                    VESSListRow(title: Text("State of Mind"), showsChevron: false)
                    VESSListRow(title: Text("Mindful minutes"), showsChevron: false)
                }
                .vessHairlineBottom()
                ActivityFootnote(text: Text("iOS decides what UMEVA can read and doesn't tell apps what you turned off, so a type without data may simply be off. To change access, open the Health app, tap your profile, then Apps › UMEVA."))
            }

            #if DEBUG
            // The real error, per kind, for device testing.
            if let error = health.lastError {
                VStack(alignment: .leading, spacing: VESSSpacing.xs) {
                    VESSSectionHeader(title: "Debug · last error")
                    Text(verbatim: error)
                        .vessTextStyle(.caption)
                        .foregroundStyle(VESSColor.secondaryText)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("health.debugError")
                }
            }
            #endif

            switch health.state {
            case .notConnected where health.canConnect:
                Button("Connect Apple Health") { Task { await health.connect(stepsTarget: stepsTarget) } }
                    .buttonStyle(.vessPrimary)
                    .accessibilityIdentifier("health.connect")
            case .failed:
                Button("Retry") { Task { await health.refresh(stepsTarget: stepsTarget) } }
                    .buttonStyle(.vessSecondary)
            default:
                EmptyView()
            }
        }
    }
}

// MARK: - E06 Notifications

/// Meal reminders (PRODUCT-LOGIC.md #12), a link to supplement reminders,
/// and quiet hours (22:00–07:00 until changed), which every reminder keeps.
struct NotificationsView: View {
    @Environment(LocalStore.self) private var store
    @Environment(ReminderService.self) private var reminders
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var showDenied = false
    @State private var showError = false

    var body: some View {
        let supplementsOn = store.supplements.filter(\.reminderEnabled).count

        ProfilePage(title: "Notifications", rowStyle: .cards) {
            ProfileIntro(title: "A nudge, when it helps.")

            VESSRowGroup {
                ProfileToggleRow(
                    title: Text("Meal reminders"),
                    subtitle: Text("30 minutes after a main meal's usual time, only if it isn't logged"),
                    isOn: Binding(get: { reminders.mealRemindersOn }, set: setMealReminders)
                )
                .accessibilityIdentifier("notifications.meals")
                NavigationLink(value: ProfileRoute.supplements) {
                    VESSListRow(systemImage: "pills", title: Text("Supplement reminders"), value: Text("\(supplementsOn) on"))
                }
                .buttonStyle(.plain)
            }
            .vessHairlineBottom()

            if showDenied || (reminders.isDenied && reminders.mealRemindersOn) {
                NotificationsDeniedNote {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
            }

            VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
                VESSSectionHeader(title: "Quiet hours")
                VESSRowGroup {
                    quietRow("moon", Text("From"), sheetTitle: "Quiet hours from", minutes: \.start)
                        .accessibilityIdentifier("notifications.quietFrom")
                    quietRow("sunrise", Text("To"), sheetTitle: "Quiet hours to", minutes: \.end)
                        .accessibilityIdentifier("notifications.quietTo")
                }
                .vessHairlineBottom()
                ActivityFootnote(text: Text("No reminders in these hours: meals, habits and supplements. Reminders are scheduled on this iPhone; nothing is sent to a server."))
            }
        }
        .task { await reminders.refreshAuthorization() }
        .vessErrorAlert(isPresented: $showError)
    }

    /// "From · 22:00 ›", opening a time sheet; saves and plans again.
    private func quietRow(_ systemImage: String, _ title: Text, sheetTitle: LocalizedStringResource, minutes: WritableKeyPath<QuietHours, Int>) -> some View {
        VESSDateRow(systemImage: systemImage, title: title, date: quietBinding(minutes), components: .hourAndMinute, sheetTitle: sheetTitle)
    }

    private func quietBinding(_ minutes: WritableKeyPath<QuietHours, Int>) -> Binding<Date> {
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: AppClock.now)
        return Binding(
            get: {
                let quiet = store.profile?.quietHours ?? .standard
                return calendar.date(byAdding: .minute, value: quiet[keyPath: minutes], to: day) ?? day
            },
            set: { date in
                guard var profile = store.profile else { return }
                var quiet = profile.quietHours ?? .standard
                let parts = calendar.dateComponents([.hour, .minute], from: date)
                quiet[keyPath: minutes] = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
                profile.quietHours = quiet
                do {
                    try store.saveProfile(profile)
                    Task { await reminders.sync(store: store) }
                } catch {
                    showError = true
                }
            }
        )
    }

    private func setMealReminders(_ on: Bool) {
        guard on else {
            reminders.mealRemindersOn = false
            Task { await reminders.sync(store: store) }
            return
        }
        Task {
            let granted = await reminders.requestPermissionIfNeeded()
            withAnimation(reduceMotion ? nil : VESSMotion.selection) { showDenied = !granted }
            if granted {
                reminders.mealRemindersOn = true
                await reminders.sync(store: store)
            }
        }
    }

}

// MARK: - E07 Privacy

/// What VESS stores where, an export of everything, and Delete all data.
struct PrivacyView: View {
    @Environment(LocalStore.self) private var store
    @Environment(\.vessHaptics) private var haptics
    @Environment(AIConsentStore.self) private var consent
    @Environment(ReminderService.self) private var reminders
    @Environment(PriceStore.self) private var prices
    @Environment(ProfileMirror.self) private var mirror
    @Environment(AccountStore.self) private var account
    @Environment(FoodLogUndo.self) private var foodUndo
    @Environment(StrengthSessionEngine.self) private var strength

    @State private var confirmDelete = false
    @State private var asking: AIFeature?
    @AppStorage(SoberSettings.shareWithCoachKey) private var shareSober = false
    @AppStorage(SoberSettings.consentVersionKey) private var soberConsent = 0
    @AppStorage(SoberSettings.lockKey) private var locksSober = false
    @State private var asksSober = false
    @State private var showError = false

    var body: some View {
        let now = AppClock.now
        let export = (try? store.exportData(now: now)).map {
            VESSExportFile(data: $0, name: "UMEVA-export-\(now.formatted(.iso8601.year().month().day())).json")
        }

        ProfilePage(title: "Privacy", rowStyle: .cards) {
            ProfileIntro(title: "Your data stays yours.")

            VESSRowGroup {
                fact("On this iPhone", "Everything you log: meals, drinks, workouts, pantry, plans, supplements, habits, cycle days, the Coach conversation and your profile.")
                fact("Coach", "Only when you ask: your question, the conversation so far and a summary of recent logs go to the AI processor through UMEVA's server, once. UMEVA doesn't store them.")
                fact("Photo estimates", "Only when you take or pick a photo of a meal, a menu or a grocery receipt: the whole photo, made smaller and without location or camera details, goes to the AI processor once. UMEVA doesn't store it. A receipt can show prices, the store, the date, and card or loyalty numbers; UMEVA asks the processor to return only food and drink items. Nothing is logged or added to your pantry until you confirm.")
                fact("AI Chef", "Only when you create a recipe: your pantry list, the choices you made, your diet, the ingredients you don't eat, your allergies and today's protein gap go to the AI processor once. UMEVA doesn't store them, nutrition is calculated on this iPhone, and the recipe is saved only if you save it.")
                fact("Account", "Only for Coach, photo estimates and AI Chef: your email or Apple ID, a daily count of AI uses and the times of your requests from the last 24 hours, to stop abuse (never what you asked), and with UMEVA+ your subscription. Besides that, the server keeps anonymous daily totals of AI usage, with no link to you. Delete your account any time in Account.")
                fact("Cycle tracking", "Off unless you turn it on. Cycle days stay on this iPhone and are never shared with Apple Health. Coach gets your cycle day and next estimated window only if you turn on Share cycle with Coach.")
                fact("Sober", "Your trackers, check-ins, cravings and slips stay on this iPhone. Coach gets the kind, streak, goal and this week's check-ins only if you turn on Share Sober with Coach, never your reasons or notes. Check-in reminders never name the habit.")
                fact("Open Food Facts", "When you search or scan, the search words or the barcode go to Open Food Facts to find the product, and for Better swaps the product's category. Nothing else is sent.")
                fact("Prices", "With an account, when prices are shown: your shopping country's code and the foods to price go to UMEVA's server. Never your location.")
                fact("Apple Health", "Read only: steps, workouts, active energy, weight, body fat, waist, sleep, heart rate, HRV, State of Mind and mindful minutes. UMEVA shows them but doesn't keep a copy. Only steps, active energy, workouts, sleep, resting heart rate, HRV, the stress estimate and weight go into Coach's summary, when you ask.")
                fact("Pregnant", "Set in You › Body and stored on this iPhone. While it's on, Coach's summary says so, so Coach never suggests losing weight.")
                fact("Reminders", "Scheduled on this iPhone, never on a server.")
                fact("Nothing else", "No analytics and no ads. An account only if you use Coach, photo estimates or AI Chef.")
            }
            .vessHairlineBottom()
            // An explanatory table, not settings: stays hairline.
            .vessRowStyle(.hairline)

            VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
                VESSSectionHeader(title: "AI features")
                VESSRowGroup {
                    consentToggle(.coach, title: "Coach", detail: "Sends your question and a summary of recent logs.")
                    consentToggle(.photo, title: "Photo estimates", detail: "Sends the whole photo you take or pick: a meal, a menu or a receipt. A receipt can show prices, the store, the date, and card or loyalty numbers; only food and drink items are asked for.")
                    consentToggle(.chef, title: "AI Chef", detail: "Sends your pantry list, recipe choices, diet, avoid list and allergies.")
                }
                .vessHairlineBottom()
                Text("Processed by \(AIProcessor.displayName) through UMEVA's server. UMEVA doesn't store it. \(AIProcessor.company) processes it under its API terms.")
                    .vessTextStyle(.caption)
                    .foregroundStyle(VESSColor.tertiaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .sheet(item: $asking) { feature in
                AIConsentSheet(feature: feature, onAllow: {})
                    .vessRowStyle(.hairline)
            }

            VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
                VESSSectionHeader(title: "Sober")
                VESSRowGroup {
                    ProfileToggleRow(
                        title: Text("Share Sober with Coach"),
                        subtitle: Text("Kind, streak, goal and this week's check-ins. Never your reasons or notes."),
                        isOn: Binding(
                            get: { shareSober && soberConsent == SoberSettings.consentVersion },
                            set: { on in if on { asksSober = true } else { shareSober = false; soberConsent = 0 } }
                        )
                    )
                    .accessibilityIdentifier("privacy.shareSober")
                    ProfileToggleRow(title: Text("Lock Sober with Face ID"), subtitle: Text("Sober asks for Face ID or your passcode each time it opens."), isOn: $locksSober)
                        .accessibilityIdentifier("privacy.lockSober")
                }
                .vessHairlineBottom()
            }
            .confirmationDialog("Share Sober with Coach?", isPresented: $asksSober, titleVisibility: .visible) {
                Button("Share with Coach") { shareSober = true; soberConsent = SoberSettings.consentVersion }
            } message: {
                Text("When you ask Coach something, it gets each tracker's kind, the days in the streak, the goal and this week's check-ins, sent to \(AIProcessor.displayName) through UMEVA's server and not stored. Your reasons and craving notes never leave this iPhone. Turn it off here any time.")
            }

            if let export {
                VESSRowGroup {
                    ShareLink(item: export, preview: SharePreview(Text("UMEVA data export"))) {
                        VESSListRow(systemImage: "square.and.arrow.up", title: Text("Export my data"), subtitle: Text("Everything stored on this iPhone, as a JSON file. Includes your Sober trackers and notes."))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("privacy.export")
                }
                .vessHairlineBottom()
            }

            Button("Delete all data", role: .destructive) { confirmDelete = true }
                .buttonStyle(.vessSecondary)
                .foregroundStyle(VESSColor.criticalText)
                .accessibilityIdentifier("privacy.delete")
                .confirmationDialog("Delete all data?", isPresented: $confirmDelete, titleVisibility: .visible) {
                    Button("Delete all data", role: .destructive, action: deleteAll)
                } message: {
                    Text("Your profile, meals, drinks, workouts, pantry, plans, supplements, habits, cycle days, Sober trackers and the Coach conversation will be removed from this iPhone. Your account, if you have one, is deleted separately in Account. This can't be undone.")
                }
        }
        .vessErrorAlert(isPresented: $showError, retry: deleteAll)
    }

    /// On means allowed. Turning it on asks with the consent sheet first.
    private func consentToggle(_ feature: AIFeature, title: LocalizedStringResource, detail: LocalizedStringResource) -> some View {
        ProfileToggleRow(
            title: Text(title),
            subtitle: Text(detail),
            isOn: Binding(
                get: { consent.isGranted(feature) },
                set: { on in if on { asking = feature } else { consent.revoke(feature) } }
            )
        )
        .accessibilityIdentifier("privacy.consent.\(feature.rawValue)")
    }

    private func fact(_ title: LocalizedStringResource, _ detail: LocalizedStringResource) -> some View {
        VESSRow(title: Text(title), subtitle: Text(detail), subtitleLineLimit: 12) { EmptyView() } trailing: { EmptyView() }
            .accessibilityElement(children: .combine)
    }

    private func deleteAll() {
        do {
            try LocalDataWipe.run(store: store, consent: consent, reminders: reminders, mirror: mirror, prices: prices, account: account, undo: foodUndo, strength: strength)
            haptics.play(.warning)
        } catch {
            showError = true
        }
    }
}

/// The export, written to a temporary file when shared.
nonisolated struct VESSExportFile: Transferable {
    let data: Data
    let name: String

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .json) { file in
            let url = URL.temporaryDirectory.appending(path: file.name)
            try file.data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            return SentTransferredFile(url)
        }
    }
}

// MARK: - E09 Settings

/// Appearance, plus what follows the iPhone's own settings.
struct SettingsView: View {
    @AppStorage(AppAppearance.storageKey) private var appearance = AppAppearance.default
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let calendar = Calendar.current
        let weekStart = calendar.standaloneWeekdaySymbols[(calendar.firstWeekday - 1) % 7]
        let language = Locale.current.localizedString(forLanguageCode: Locale.current.language.languageCode?.identifier ?? "en") ?? "English"

        ProfilePage(title: "Appearance", rowStyle: .cards) {
            ProfileIntro(title: "Make UMEVA feel familiar.")

            VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
                VESSSectionHeader(title: "Appearance")
                VESSRowGroup {
                    ForEach(AppAppearance.allCases, id: \.self) { option in
                        AppearanceRow(option: option, isSelected: appearance == option) { appearance = option }
                    }
                }
                .vessHairlineBottom()
                .accessibilityIdentifier("you.appearance")
            }

            VESSRowGroup {
                VESSListRow(systemImage: "calendar.circle", title: Text("Week starts on"), value: Text(verbatim: weekStart), showsChevron: false)
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                } label: {
                    VESSListRow(systemImage: "globe.europe.africa", title: Text("Language"), value: Text(verbatim: language))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens Settings")
            }
            .vessHairlineBottom()

            ActivityFootnote(text: Text("Week start and language follow your iPhone's settings. Units are metric."))
                .padding(.bottom, VESSRowCard.afterText)

            VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
                VESSSectionHeader(title: "About")
                VESSRowGroup {
                    // The full attribution wraps instead of ending in "…".
                    VESSRow(
                        title: Text("Data sources"),
                        subtitle: Text("Generic foods: USDA FoodData Central (public domain). Products: Open Food Facts, ODbL."),
                        subtitleLineLimit: 3,
                        leading: {
                            // Hidden at accessibility sizes, like VESSListRow's icons.
                            if !dynamicTypeSize.isAccessibilitySize { VESSRowIcon(systemImage: "book.closed") }
                        },
                        trailing: { EmptyView() }
                    )
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("settings.dataSources")
                }
                .vessHairlineBottom()
            }
        }
    }
}

/// An Appearance choice: its icon, name and what it does, a radio mark.
private struct AppearanceRow: View {
    let option: AppAppearance
    let isSelected: Bool
    let action: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var markSize: CGFloat = VESSRowCard.radio

    var body: some View {
        Button(action: action) {
            VESSRow(title: Text(option.title), subtitle: Text(option.subtitle), subtitleLineLimit: 2, leading: {
                // Hidden at accessibility sizes, like VESSListRow's icons.
                if !dynamicTypeSize.isAccessibilitySize { VESSRowIcon(systemImage: option.symbol) }
            }, trailing: {
                radio
            // Centred on title and subtitle; at accessibility sizes the
            // mark stays on the title's line instead of moving below.
            }, keepsTrailingOnTitleLine: dynamicTypeSize.isAccessibilitySize)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
    }

    /// An empty ring, or a filled one with a dot: primary ink, not a hue.
    private var radio: some View {
        let size = min(markSize, VESSRowCard.radio * VESSRowCard.radioMarkMaxScale)
        return ZStack {
            Circle()
                .strokeBorder(isSelected ? VESSColor.text : VESSColor.borderStrong, lineWidth: VESSRowCard.radioStroke)
            if isSelected {
                Circle().fill(VESSColor.text)
                Circle().fill(VESSColor.card).frame(width: size * VESSRowCard.radioCentreRatio, height: size * VESSRowCard.radioCentreRatio)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - E10 Help

enum HelpArticle: String, Hashable, CaseIterable {
    case gettingStarted, estimates, planning, appleHealth

    var systemImage: String {
        switch self {
        case .gettingStarted: "flag"
        case .estimates: "plusminus.circle"
        case .planning: "cart"
        case .appleHealth: "heart"
        }
    }

    var title: LocalizedStringResource {
        switch self {
        case .gettingStarted: "Getting started"
        case .estimates: "How estimates work"
        case .planning: "Plan, grocery and pantry"
        case .appleHealth: "Apple Health"
        }
    }

    var paragraphs: [LocalizedStringResource] {
        switch self {
        case .gettingStarted: [
            "Tap + to log a meal or a drink: search, scan a barcode, or enter it yourself. Today shows how your day is going against your own targets.",
            "Fuel is a summary of what you've logged today, from 0 to 100. It only rises as you log, and it isn't a health measurement.",
            "You can change your targets, diet and what to avoid at any time under You.",
        ]
        case .estimates: [
            "Foods from the built-in list show typical values. Products from Open Food Facts are community data, and UMEVA says so. What you enter yourself is used as you entered it.",
            "Energy for workouts you enter is estimated from type, duration, effort and your weight, so it's shown with ≈. Recorded workouts use Apple Health's measurement.",
            "UMEVA never estimates steps.",
        ]
        case .planning: [
            "Plan your week's meals from saved foods and meals. Suggestions follow your diet and what you avoid, and prefer what's in your pantry and expires soon.",
            "The grocery list is built from the meals you've planned, minus what you already have. Checking an item doesn't store it; Done shopping moves checked items into your pantry.",
        ]
        case .appleHealth: [
            "UMEVA reads steps, workouts, active energy, weight, body fat, waist, sleep, heart rate, heart rate variability, State of Mind and mindful minutes from Apple Health. It never writes to Health. Only steps and recorded workouts leave your iPhone, in Coach's summary when you ask Coach.",
            "Sleep, Heart and Stress (You › Health) are read and estimated on your iPhone. Stress is an estimate against your own baseline, not a medical measurement.",
            "iOS decides what UMEVA can read. To change access, open the Health app, tap your profile, then Apps › UMEVA.",
        ]
        }
    }
}

struct HelpView: View {
    var body: some View {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "—"
        let build = info?["CFBundleVersion"] as? String ?? "—"

        ProfilePage(title: "Help", rowStyle: .cards) {
            ProfileIntro(title: "A little clarity.")
            VESSRowGroup {
                ForEach(HelpArticle.allCases, id: \.self) { article in
                    NavigationLink(value: ProfileRoute.helpArticle(article)) {
                        VESSListRow(systemImage: article.systemImage, title: Text(article.title))
                    }
                    .buttonStyle(.plain)
                }
            }
            .vessHairlineBottom()
            ActivityFootnote(text: Text("UMEVA \(version) (\(build))"))
        }
    }
}

struct HelpArticleView: View {
    let article: HelpArticle

    var body: some View {
        ProfilePage(title: "Help") {
            Text(article.title)
                .vessTextStyle(.editorialL)
                .foregroundStyle(VESSColor.text)
                .accessibilityAddTraits(.isHeader)
            ForEach(Array(article.paragraphs.enumerated()), id: \.offset) { _, paragraph in
                Text(paragraph)
                    .vessTextStyle(.bodyM)
                    .foregroundStyle(VESSColor.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: - E08 VESS+ (DEBUG only)



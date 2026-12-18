import OSLog
import SwiftUI

/// Opens the local store, then shows onboarding or the main tabs depending
/// on whether a profile exists.
struct AppRootView: View {
    @State private var store: LocalStore?
    @State private var lookup: FoodLookupService?
    /// The strength session (W01), next to the store: closing its sheet keeps it.
    @State private var strength: StrengthSessionEngine?
    /// The session's Live Activity follows `strength`.
    @State private var restActivity = RestActivityController()
    /// Counts rests that ended in the foreground, for their haptic.
    @State private var restEndedCount = 0
    @State private var health = Self.makeHealth()
    @State private var foodUndo = FoodLogUndo()
    @State private var reminders = Self.makeReminders()
    @State private var haptics = VESSHaptics()
    @State private var account: AccountStore
    /// UMEVA+ as the server sees it: plan and daily limits.
    @State private var planStore: PlanStore
    @State private var consent = AIConsentStore.make()
    @State private var catalog = RecipeCatalog()
    /// USDA generic foods, read in the background with the recipes.
    @State private var genericFoods: GenericFoodDatabase
    /// Approximate prices (PRICES-API.md), cached on this iPhone.
    @State private var prices: PriceStore
    /// The profile's answers in the user's iCloud, when that's on.
    @State private var mirror = ProfileMirror.make()
    @AppStorage(AppAppearance.storageKey) private var appearance = AppAppearance.default
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The on-disk store is opening off the main thread.
    @State private var isOpening: Bool
    /// B01 at a cold launch, until the store is ready (at most
    /// `VESSMotion.splashMaximum`) and the wordmark has un-drawn. DEBUG
    /// in-memory stores skip it; a warm resume never shows it (this view
    /// stays alive).
    @State private var showsSplash: Bool
    /// B01's un-draw, 0 (whole) to 1 (gone), then its fade (`splashOpacity`)
    /// as the next screen comes in; the overlay goes once that has finished.
    @State private var splashUndrawProgress: CGFloat = 0
    @State private var splashOpacity: Double = 1
    /// Before B02 only the launch colour fades; the wordmark stays.
    @State private var splashBackgroundOpacity: Double = 1
    /// The `splashMaximum` timer starts once, at the first frame.
    @State private var splashCapStarted = false
    /// The whole wordmark has been on screen `splashMinimumHold` since the
    /// first frame; only then may it un-draw.
    @State private var splashHeld = false
    /// Where B02 put its wordmark (`WelcomeWordmarkCentredKey`).
    @State private var welcomeWordmarkCentred: Bool?
    /// B03, once, between the last onboarding answer and Today.
    @State private var showsAllSet = false
    /// B03 as "Welcome back": restored from iCloud.
    @State private var isWelcomeBack = false

    init() {
        let account = AccountStore.make()
        _account = State(initialValue: account)
        _planStore = State(initialValue: PlanStore(account: account, defaults: Self.planDefaults()))
        let genericFoods = GenericFoodDatabase()
        _genericFoods = State(initialValue: genericFoods)
        _prices = State(initialValue: PriceStore(account: account, usda: genericFoods))
        // DEBUG flags build an in-memory store at once (captures, UI tests);
        // the real store opens in the background (see `openLiveStore`).
        let store = Self.makeDebugStore()
        _store = State(initialValue: store)
        _lookup = State(initialValue: store.map { Self.makeLookup(store: $0) })
        let strength = store.map { StrengthSessionEngine(store: $0) }
        _strength = State(initialValue: strength)
        #if DEBUG
        // Captures: W01 as in Figma, over a finished session.
        if ProcessInfo.processInfo.arguments.contains("-strengthDemo"), let store, let strength {
            StrengthDemo.seed(store: store, engine: strength)
        }
        // Captures: six months of sessions for W03 and W04.
        if ProcessInfo.processInfo.arguments.contains("-strengthStatsDemo"), let store {
            StrengthDemo.seedHistory(store: store)
        }
        // Captures and UI tests: R07's training week.
        if ProcessInfo.processInfo.arguments.contains("-strengthPlanDemo"), let store {
            StrengthDemo.seedPlan(store: store)
        }
        #endif
        _isOpening = State(initialValue: store == nil)
        _showsSplash = State(initialValue: store == nil)
        #if DEBUG
        // Captures: B03 over a seeded profile.
        _showsAllSet = State(initialValue: ProcessInfo.processInfo.arguments.contains("-captureAllSet"))
        #endif
        if store != nil { LaunchTiming.mark("store") }
    }

    var body: some View {
        Group {
            if let store, let lookup, let strength {
                Group {
                    if store.profile == nil {
                        OnboardingFlow { restored in
                            isWelcomeBack = restored
                            showsAllSet = true
                        }
                            .transition(.opacity)
                    } else if showsAllSet, let profile = store.profile {
                        AllSetView(profile: profile,
                                   isWelcomeBack: isWelcomeBack,
                                   showsConnectHealth: health.canConnect && !health.hasConnected,
                                   onOpenToday: closeAllSet,
                                   onConnectHealth: {
                                       Task {
                                           await health.connect(stepsTarget: profile.dailyStepsTarget)
                                           closeAllSet()
                                       }
                                   })
                        .transition(.opacity)
                    } else {
                        RootTabView()
                            .transition(.opacity)
                    }
                }
                .environment(store)
                .environment(lookup)
                .environment(health)
                .environment(foodUndo)
                .environment(reminders)
                .environment(account)
                .environment(consent)
                .environment(catalog)
                .environment(genericFoods)
                .environment(prices)
                .environment(mirror)
                .environment(planStore)
                .environment(strength)
                // The Live Activity follows the session: at launch (adopting
                // one left running) and on every change.
                .onChange(of: strength.session, initial: true) {
                    restActivity.sync(engine: strength, display: StrengthDisplay(unit: store.profile?.strengthWeightUnit))
                }
                // Launch looked for a session left open and found none: an
                // activity left running ends.
                .onChange(of: strength.hasLookedForOpenSession) {
                    restActivity.sync(engine: strength, display: StrengthDisplay(unit: store.profile?.strengthWeightUnit))
                }
                // The rest's end: a notification while in the background, and
                // the haptic here in the foreground.
                .onChange(of: strength.rest, initial: true) { _, rest in
                    reminders.syncRestOver(endsAt: rest?.endsAt)
                }
                .task(id: RestWatch(rest: strength.rest, isActive: scenePhase == .active)) { await endRest(strength) }
                .vessHaptic(.success, trigger: restEndedCount)
                // The iCloud copy follows the profile (when that's on).
                .onChange(of: store.profile, initial: true) { _, profile in
                    if let profile { mirror.save(profile) }
                }
                // The bundled recipes and generic foods, read in the background
                // once the UI is up.
                .task { await catalog.load(foods: genericFoods) }
                // Supplement reminders' Taken logs into this store.
                .onAppear { NotificationResponder.shared.attach(store) }
                // From launch: every verified transaction is finished and sent
                // to the server; the trial reminder follows the subscription.
                .task { await PlusStore.listen(reminders, plan: planStore) }
                // Signed in: the plan and limits from the server, once at
                // launch and after each sign-in. Signed out: nothing is assumed.
                .task(id: account.isSignedIn) { await planStore.syncForSession() }
                .animation(reduceMotion ? VESSMotion.reducedCrossfade : .default, value: store.profile == nil)
                .animation(reduceMotion ? VESSMotion.reducedCrossfade : .default, value: showsAllSet)
                #if DEBUG
                // Captures: one reminder of a kind, as the app builds it.
                .task { await NotificationDemo.run(store: store) }
                // Captures: the UMEVA+ paywall.
                .fullScreenCover(isPresented: .constant(ProcessInfo.processInfo.arguments.contains("-capturePaywall"))) {
                    VESSPlusView()
                        .environment(store)
                        .environment(reminders)
                        .environment(account)
                        .environment(planStore)
                }
                // Captures: the design system gallery, all pages or one
                // (`-galleryPage N`, from 1).
                .fullScreenCover(isPresented: .constant(ProcessInfo.processInfo.arguments.contains("-captureGallery"))) {
                    DesignSystemGallery(page: UserDefaults.standard.object(forKey: "galleryPage") == nil
                                        ? nil : min(max(UserDefaults.standard.integer(forKey: "galleryPage") - 1, 0), DesignSystemGallery.pageCount - 1))
                }
                // Captures: B04 as after a trial purchase.
                .fullScreenCover(isPresented: .constant(ProcessInfo.processInfo.arguments.contains("-capturePlusWelcome"))) {
                    PlusWelcomeView(welcome: PlusWelcome(id: 0, isTrial: true, endsAt: AppClock.now.addingTimeInterval(7 * 86_400),
                                                         willAutoRenew: true, reminderAt: AppClock.now.addingTimeInterval(5 * 86_400),
                                                         limits: .init(coach: 15, photo: 10, chef: 5)),
                                    onAskCoach: {}, onDone: {})
                }
                #endif
                // One success tap for every log, wherever it came from.
                .vessHaptic(.success, trigger: foodUndo.loggedCount)
            } else if isOpening {
                // The splash above covers this while the store opens.
                VESSColor.launchBackground
                    .ignoresSafeArea()
                    .task { await openLiveStore() }
            } else {
                StoreUnavailableView {
                    isOpening = true
                }
            }
        }
        // B01 over the first frame; leaves once the store is ready (or failed
        // to open). Before Today it is held `splashMinimumHold` first.
        .overlay {
            if showsSplash {
                LaunchSplash(undrawProgress: splashUndrawProgress, backgroundOpacity: splashBackgroundOpacity)
                    .opacity(splashOpacity)
            }
        }
        .onChange(of: isOpening, initial: true) { _, opening in
            if !opening { hideSplash() }
        }
        // B02 measured: the splash may leave now that it knows where B02's
        // wordmark is.
        .onPreferenceChange(WelcomeWordmarkCentredKey.self) { centred in
            welcomeWordmarkCentred = centred
            if !isOpening { hideSplash() }
        }
        .vessHapticsHost(haptics)
        // Chrome is greyscale; links and CTAs set the link accent themselves.
        .tint(VESSColor.text)
        .onAppear {
            LaunchTiming.firstFrame()
            guard showsSplash, !splashCapStarted else { return }
            splashCapStarted = true
            // Held at least the minimum; a store that is already open leaves now.
            Task {
                try? await Task.sleep(for: .seconds(VESSMotion.splashMinimumHold))
                splashHeld = true
                if !isOpening { hideSplash() }
            }
            // Never held past the maximum, even if the store is still opening.
            Task {
                try? await Task.sleep(for: .seconds(VESSMotion.splashMaximum))
                hideSplash(atMaximum: true)
            }
        }
        .preferredColorScheme(appearance.colorScheme)
        // Apple Health is read when the app opens and each time it returns.
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { refreshOnActive() }
        }
        #if DEBUG
        // `-healthRefreshLoop`: Apple Health is read again every second, so
        // UI tests can check that a refresh never pops a pushed screen.
        .task {
            guard ProcessInfo.processInfo.arguments.contains("-healthRefreshLoop") else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                if let profile = store?.profile { await health.refresh(stepsTarget: profile.dailyStepsTarget) }
            }
        }
        #endif
        // Back in the foreground: the plan again only if the answer is old.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await planStore.syncIfStale() } }
        }
        // A meal logged today drops its reminder.
        .background {
            if let store { MealReminderSync(store: store, reminders: reminders) }
        }
    }

    /// B01 leaves: the letters un-draw (Λ to U), then the next screen fades
    /// in as U finishes, so the wordmark never sits over it. Before
    /// onboarding (B02 next) the wordmark stays and B02 fades in around it.
    /// Reduce Motion: a plain crossfade. Called once the store is ready and by the
    /// `splashMinimumHold` and `splashMaximum` timers; the first call that may
    /// leave wins. If B02 puts its wordmark at the top (small screens, large
    /// text), the wordmark un-draws as before Today.
    private func hideSplash(atMaximum: Bool = false) {
        guard showsSplash, splashOpacity == 1, splashBackgroundOpacity == 1 else { return }
        #if DEBUG
        // Captures: B01 stays.
        if ProcessInfo.processInfo.arguments.contains("-captureSplash") { return }
        #endif
        // B02 with its wordmark on the same pixels: only the launch colour
        // fades, so B02 comes in around a wordmark that never dims, and the
        // splash goes once B02 is fully drawn under it. Until B02 has been
        // measured, wait for its preference (at the maximum, un-draw).
        if !reduceMotion, store != nil, store?.profile == nil,
           welcomeWordmarkCentred ?? !atMaximum {
            guard welcomeWordmarkCentred != nil else { return }
            withAnimation(VESSMotion.splashReveal, completionCriteria: .removed) {
                splashBackgroundOpacity = 0
            } completion: {
                LaunchTiming.interactive()
                showsSplash = false
            }
            return
        }
        if reduceMotion {
            withAnimation(VESSMotion.reducedCrossfade, completionCriteria: .removed) {
                splashOpacity = 0
            } completion: {
                LaunchTiming.interactive()
                showsSplash = false
            }
            return
        }
        // The whole wordmark first stays `splashMinimumHold`; the hold timer
        // calls this again then.
        guard splashHeld else { return }
        // Both start in this one transaction, so they stay in step even when
        // a busy main thread delays the first frame of either: the fade
        // begins as U finishes, never mid un-draw.
        withAnimation(VESSMotion.splashUndrawProgress) { splashUndrawProgress = 1 }
        withAnimation(VESSMotion.splashReveal.delay(VESSMotion.splashUndraw), completionCriteria: .removed) {
            splashOpacity = 0
        } completion: {
            LaunchTiming.interactive()
            showsSplash = false
        }
    }

    private func closeAllSet() {
        showsAllSet = false
    }

    private func refreshOnActive() {
        guard let store, let profile = store.profile else { return }
        Task {
            await health.refresh(stepsTarget: profile.dailyStepsTarget)
            await reminders.sync(store: store)
        }
    }

    /// Opens the on-disk store: the container (and any migration) off the
    /// main thread, then the store on it.
    private func openLiveStore() async {
        do {
            // A supplement's Taken may have opened it already, in the background.
            let opened: LocalStore
            if let existing = NotificationResponder.shared.store {
                opened = existing
            } else {
                let container = try await Task.detached(priority: .userInitiated) { try LocalStore.liveContainer() }.value
                opened = LocalStore(container: container)
            }
            NotificationResponder.shared.attach(opened)
            store = opened
            lookup = Self.makeLookup(store: opened)
            strength = StrengthSessionEngine(store: opened)
            LaunchTiming.mark("store")
            // The launch's "became active" came before the store was open.
            if scenePhase == .active { refreshOnActive() }
        } catch {
            Logger(subsystem: AppLog.subsystem, category: "App").fault("Opening the store failed: \(error.localizedDescription, privacy: .public)")
        }
        isOpening = false
    }

    /// The live on-device store. Debug builds also accept two launch arguments:
    /// - `-uiTesting`: start with an empty in-memory store (UI tests).
    /// - `-seedProfileOnly`: a profile with history but nothing logged today (S1).
    /// - `-seedNewUser`: a profile and nothing else (You's first-day states).
    /// - `-seedSampleData`: start with clearly labeled sample data, in memory,
    ///   never written to the real store.
    /// With DEBUG launch flags, an in-memory store with sample data; otherwise
    /// `nil`, and the real store opens in the background.
    private static func makeDebugStore() -> LocalStore? {
        do {
            #if DEBUG
            let arguments = ProcessInfo.processInfo.arguments
            if arguments.contains("-uiTesting") || arguments.contains("-seedSampleData") || arguments.contains("-seedProfileOnly")
                || arguments.contains("-seedNewUser") {
                if arguments.contains("-uiTesting") {
                    // Sober's privacy settings start off, like the rest of a
                    // test's state: a lock left on from using the app would
                    // show Face ID over S01.
                    for key in [SoberSettings.lockKey, SoberSettings.shareWithCoachKey, SoberSettings.consentVersionKey] {
                        UserDefaults.standard.removeObject(forKey: key)
                    }
                }
                let store = try LocalStore.inMemory()
                let data = MockData(now: AppClock.now, calendar: .current)
                if arguments.contains("-seedNewUser") {
                    try store.saveProfile(data.profile)
                } else if arguments.contains("-seedProfileOnly") {
                    // S1: a profile and history, nothing logged today.
                    try store.saveProfile(data.profile)
                    for entry in data.foodHistory { try store.add(entry) }
                } else if arguments.contains("-seedSampleData") {
                    try store.seed(data)
                    // The website's persona (SiteCaptures): coffee, the
                    // week's plan, an alcohol-free streak.
                    if SiteCaptures.isOn {
                        try SiteCaptures.seed(into: store, data: data, now: AppClock.now, calendar: .current)
                    }
                    // I09: dinner and two extras logged, a full day.
                    if arguments.contains("-seedFullDay") {
                        for entry in data.fullDayExtras { try store.add(entry) }
                    }
                    // Nutrition › Favourites and My foods with something in them.
                    if arguments.contains("-savedFoodsDemo") {
                        try MockData.seedSavedFoods(into: store, data: data)
                    }
                    // 14: six habits with four weeks of ticks.
                    if arguments.contains("-habitsDemo") {
                        try MockData.seedHabits(into: store, now: AppClock.now, calendar: .current)
                    }
                    // R02: six own recipes, two from AI Chef, some cooked before.
                    if arguments.contains("-recipesDemo") {
                        try MockData.seedRecipes(into: store, now: AppClock.now, calendar: .current)
                    }
                    // AI Chef's on-device check (UI test): also allergic to soy.
                    if arguments.contains("-allergicToSoy"), var profile = store.profile {
                        profile.allergies.insert(.soy)
                        try store.saveProfile(profile)
                    }
                    // 13: cycle tracking on, with six cycles of history
                    // (`-cycleOn`) or nothing logged yet (`-cycleOnEmpty`).
                    if arguments.contains("-cycleOn") || arguments.contains("-cycleOnEmpty"), var profile = store.profile {
                        profile.cycleTrackingEnabled = true
                        try store.saveProfile(profile)
                        if arguments.contains("-cycleOn") {
                            for day in MockData.cycleDays(now: AppClock.now, calendar: .current) {
                                try store.save(day, calendar: .current)
                            }
                        }
                    }
                }
                return store
            }
            #endif
            return nil
        } catch {
            Logger(subsystem: AppLog.subsystem, category: "App").fault("Opening the store failed: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    /// Apple Health through the read-only HealthKit reader; disconnected
    /// until the user connects. Debug builds use the demo snapshot with
    /// `-seedSampleData`, and accept `-healthSyncing` (S2, D06),
    /// `-healthNotConnected` (S4), `-healthNothingShared`, `-healthError`
    /// (D07, last known values) and `-healthStale` (last read 3 h ago).
    private static func makeHealth() -> HealthDataStore {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-healthSyncing") {
            return HealthDataStore(state: .syncing)
        }
        if arguments.contains("-seedSampleData") {
            let demo = MockData(now: AppClock.now, calendar: .current).health
            let service = DemoHealthService(snapshot: demo)
            if arguments.contains("-healthNothingShared") {
                return HealthDataStore(state: .nothingShared, service: service, didRequestAccess: false)
            }
            if arguments.contains("-healthNotConnected") {
                return HealthDataStore(state: .notConnected, service: service, didRequestAccess: false)
            }
            // Last read 3 hours ago, and the read at launch fails: Today dims
            // its Health rings, with Retry (which then succeeds).
            if arguments.contains("-healthStale") {
                let failsOnce = DemoHealthService(snapshot: demo, failsFirst: .init())
                return HealthDataStore(state: .available(demo), service: failsOnce, didRequestAccess: true,
                                       lastSuccessAt: AppClock.now.addingTimeInterval(-3 * 3600))
            }
            if arguments.contains("-healthError") {
                return HealthDataStore(state: .failed(lastKnown: demo), service: DemoHealthService(snapshot: demo, fails: true), didRequestAccess: true)
            }
            return HealthDataStore(state: .available(demo), service: service, didRequestAccess: false)
        }
        if arguments.contains("-uiTesting") {
            // `-healthBasicsDemo`: Apple Health has the demo basics to restore.
            if arguments.contains("-healthBasicsDemo") {
                return HealthDataStore(service: DemoHealthService(snapshot: MockData(now: AppClock.now, calendar: .current).health), didRequestAccess: false)
            }
            return HealthDataStore()
        }
        #endif
        return HealthDataStore(service: HealthKitService())
    }

    /// The plan's cache; UI tests and captures use a throwaway one.
    private static func planDefaults() -> UserDefaults {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-uiTesting") || ProcessInfo.processInfo.arguments.contains("-aiMock") {
            let suite = "VESS.debugPlan"
            UserDefaults().removePersistentDomain(forName: suite)
            return UserDefaults(suiteName: suite) ?? .standard
        }
        #endif
        return .standard
    }

    /// Waits for the rest's end, then ends it with the haptic. Only in the
    /// foreground: in the background the rest is left as it is, so its
    /// notification and Live Activity stay; it ends quietly on return (a
    /// rest more than 2 s over has no haptic).
    private func endRest(_ engine: StrengthSessionEngine) async {
        guard scenePhase == .active else { return }
        // A loop: a sleep can wake a little early on the wall clock.
        while let endsAt = engine.rest?.endsAt, AppClock.now < endsAt {
            try? await Task.sleep(for: .seconds(endsAt.timeIntervalSince(AppClock.now)))
            guard !Task.isCancelled else { return }
        }
        guard let endsAt = engine.rest?.endsAt, scenePhase == .active else { return }
        let isLate = AppClock.now.timeIntervalSince(endsAt) > 2
        if engine.endRestIfOver(), !isLate {
            restEndedCount += 1
        }
    }

    /// UI tests never schedule notifications.
    private static func makeReminders() -> ReminderService {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-uiTesting") {
            return ReminderService(center: nil)
        }
        #endif
        return ReminderService()
    }

    /// Online lookups use Open Food Facts. UI tests (`-uiTesting`) never touch
    /// the network, so they behave as if offline.
    private static func makeLookup(store: LocalStore) -> FoodLookupService {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        // `-foodOffline` shows the offline search state in captures.
        if arguments.contains("-uiTesting") || arguments.contains("-foodOffline") {
            return FoodLookupService(store: store, provider: OfflineFoodProvider())
        }
        #endif
        return FoodLookupService(store: store, provider: OpenFoodFactsClient())
    }
}

/// What the rest's end waits on: the rest, and whether UMEVA is in the foreground.
private struct RestWatch: Equatable {
    let rest: RestTimer?
    let isActive: Bool
}

/// Shown only if on-device storage can't be opened.
private struct StoreUnavailableView: View {
    let retry: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("Something went wrong", systemImage: "exclamationmark.circle")
        } description: {
            Text("UMEVA couldn't open your data on this iPhone. Your data hasn't been changed.")
        } actions: {
            Button("Try again", action: retry)
                .buttonStyle(.vessPrimary)
                .frame(maxWidth: 240)
        }
        .background(VESSColor.background)
    }
}

/// A meal logged today drops its reminder. A leaf of its own: each store
/// write re-reads today's entries here instead of re-rendering the whole
/// root (that cost the frame after every swipe-delete).
private struct MealReminderSync: View {
    let store: LocalStore
    let reminders: ReminderService

    var body: some View {
        #if DEBUG
        let _ = SwipeTrace.event("reminderSync.body")
        #endif
        // Initially too: the live store opens after the first frame.
        Color.clear.onChange(of: store.foodEntryCount(on: AppClock.now, calendar: .current), initial: true) {
            Task { await reminders.sync(store: store) }
        }
    }
}

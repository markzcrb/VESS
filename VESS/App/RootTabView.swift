import OSLog
import SwiftUI

/// Top-level destinations: four tabs plus the Add action.
enum AppTab: Hashable {
    case today
    case nutrition
    case plan
    case you
    /// Not a destination: selecting it opens the Add sheet.
    case add
}

/// The app's navigation shell: the native tab bar with Today, Nutrition,
/// Plan and You, and Add as the separate trailing button. Each tab owns its
/// own `NavigationStack`.
struct RootTabView: View {
    @State private var selection: AppTab = .today
    /// The one sheet over the tabs: the Add sheet or W01. A single item, so
    /// going from Add to the session is a swap SwiftUI sequences itself, not
    /// a second sheet presented while the first is still going down.
    @State private var sheet: RootSheet?
    /// The Add sheet is on its way down: a new "+" waits for it to finish.
    @State private var isAddDismissing = false
    /// A "+" made while the sheet was going down, shown once it's gone.
    @State private var pendingAdd: AddFoodRequest?
    /// Counts taps on Add; see `tabSelection`.
    @State private var addTaps = 0
    /// Builds the Add sheet once, off screen, soon after launch.
    @State private var isPrewarming = false
    @State private var didPrewarm = false
    /// Counts re-selections per tab: each scrolls that tab to the top.
    @State private var reselects: [AppTab: Int] = [:]
    /// Counts requests to open Coach from elsewhere (B04); Today opens it.
    @State private var coachRequests = 0
    /// Counts Today › Diary taps; Nutrition shows today on each.
    @State private var diaryRequests = 0
    #if DEBUG
    @State private var demoScreenShown = false
    @State private var shareDemoShown = false
    @State private var summaryDemoShown = false
    /// `-captureDateSheet date|time`: which picker sheet to show for captures.
    private static var captureDateSheet: String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-captureDateSheet"), index + 1 < arguments.count else { return nil }
        return arguments[index + 1]
    }
    /// `-captureSheet number|confirm|consent|signin|code|codeError`: a small floating sheet over Today.
    /// With `-uiTesting` also `country` (Where you shop's country picker),
    /// `productCheck` (the demo product's check; `-captureProductCheckScrolled`),
    /// `supplement` (the supplement editor), `addIngredient`
    /// `cycleDay` (Log a cycle day), `pantryItem` and `groceryItem`.
    private static var captureSheet: String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-captureSheet"), index + 1 < arguments.count else { return nil }
        return arguments[index + 1]
    }
    /// A real binding, so the sheet's own ✕ and swipe can close it in checks.
    @State private var captureSheetShown = Self.captureSheet != nil
    #endif
    @State private var didResumeStrength = false
    @Environment(StrengthSessionEngine.self) private var strength
    @Environment(FoodLogUndo.self) private var undo

    private let calendar = Calendar.current

    var body: some View {
        // Read here so each Add tap re-renders the tab view.
        let _ = addTaps
        TabView(selection: tabSelection) {
            Tab(value: .today) {
                TodayView(coachRequests: coachRequests)
                    .vessFoodUndoToast()
                    .environment(\.vessTabReselect, reselects[.today, default: 0])
            } label: {
                tabLabel("Today", icon: .symbol("sun.max"), tab: .today)
            }
            Tab(value: .nutrition) {
                NutritionView(diaryRequests: diaryRequests)
                    .vessFoodUndoToast()
                    .environment(\.vessTabReselect, reselects[.nutrition, default: 0])
            } label: {
                tabLabel("Nutrition", icon: .asset(.tabFork, filled: .tabForkFill), tab: .nutrition)
            }
            Tab(value: .plan) {
                PlanView()
                    .vessFoodUndoToast()
                    .environment(\.vessTabReselect, reselects[.plan, default: 0])
            } label: {
                tabLabel("Plan", icon: .asset(.tabCalendar, filled: .tabCalendarFill), tab: .plan)
            }
            Tab(value: .you) {
                ProfileView()
                    .vessFoodUndoToast()
                    .environment(\.vessTabReselect, reselects[.you, default: 0])
            } label: {
                tabLabel("You", icon: .symbol("person"), tab: .you)
            }
            if #available(iOS 27.0, *) {
                // The pinned trailing slot draws Add as its own circle.
                Tab("Add", systemImage: "plus", value: .add, role: .prominent) {
                    Color.clear
                }
            } else {
                // Before iOS 27: a plain last tab. Selecting it opens the
                // sheet and keeps the current tab (`tabSelection`).
                Tab(value: .add) {
                    Color.clear
                } label: {
                    Label("Add", systemImage: "plus")
                        .accessibilityAddTraits(.isButton)
                }
            }
        }
        .tint(VESSColor.text)
        // A tapped supplement reminder: You, where Supplements opens.
        .onChange(of: NotificationResponder.shared.opensSupplements, initial: true) { _, opens in
            if opens { selection = .you }
        }
        #if DEBUG
        // The swipe clip on a food row (`-swipeDemo food`) plays in the diary.
        .onAppear {
            // As after a real launch: Today is built and shown first, then
            // the diary (`-swipeDemoDirect`: straight to the diary;
            // `-swipeDemoTabs`: Plan and You first, as after a while in the
            // app; `-swipeDemoTabs plan` or `you`: that one only).
            if SwipeDemo.isFood {
                if ProcessInfo.processInfo.arguments.contains("-swipeDemoDirect") {
                    selection = .nutrition
                } else {
                    Task {
                        for tab in SwipeDemo.visitedTabs + [.nutrition] {
                            await SwipeDemo.wait(1)
                            selection = tab
                        }
                    }
                }
            }
            // `-planSegmentDemo`, `-planWeekOffset N`: Plan.
            if PlanDemo.isOn { selection = .plan }
            // `-captureYou`, `-captureProfile`, `-captureSettings`,
            // `-captureRoute <name>`: You (and a screen on its stack) for captures.
            let arguments = ProcessInfo.processInfo.arguments
            if arguments.contains("-captureYou") || arguments.contains("-captureProfile") || arguments.contains("-captureSettings")
                || arguments.contains("-captureRoute") { selection = .you }
            // `-captureNutrition`: the Nutrition diary.
            if arguments.contains("-captureNutrition") { selection = .nutrition }
            // `-captureCoach`: Coach over Today with a fixed conversation.
            if arguments.contains("-captureCoach") {
                Task { try? await Task.sleep(for: .seconds(1)); coachRequests += 1 }
            }
            if StrengthDemo.screen != nil { demoScreenShown = true }
            if StrengthDemo.opensShare { shareDemoShown = true }
            if StrengthDemo.opensSummary { summaryDemoShown = true }
        }
        #endif
        .vessHaptic(.selection, trigger: selection)
        .vessHaptic(.add, trigger: addTaps)
        // Another tab: the Undo toast stays with the screen it was shown on.
        .onChange(of: selection) { undo.dismissForNavigation() }
        // Entry points elsewhere open the same sheet on their type.
        .vessRootActions(rootActions)
        #if DEBUG
        // Captures and UI tests: R08 over the app (`-strengthShareDemo`).
        .sheet(isPresented: $shareDemoShown) {
            StrengthShareDemoSheet()
                .vessRootActions(rootActions)
        }
        // Captures: the workout summary over the app (`-strengthSummaryDemo`).
        .sheet(isPresented: $summaryDemoShown) {
            StrengthSummarySheet(summary: StrengthDemo.summary(now: AppClock.now), display: StrengthDisplay(unit: nil))
                .vessRootActions(rootActions)
        }
        // Captures: W03 or W04 over the app (`-strengthScreen w03|w04`).
        .fullScreenCover(isPresented: $demoScreenShown) {
            NavigationStack {
                if StrengthDemo.screen == "w03" {
                    StrengthExerciseDetailView(exerciseId: "bench-press", exerciseName: "Bench press")
                } else {
                    StrengthStatsView()
                }
            }
            .vessRootActions(rootActions)
        }
        #endif
        // A session left open (the app was closed or killed) comes back on launch.
        .task {
            guard !didResumeStrength else { return }
            didResumeStrength = true
            if strength.resume(), sheet == nil { showsStrength = true }
        }
        // Finished or discarded: W01 closes, with any sheet over it.
        .onChange(of: strength.isActive) { _, isActive in
            if !isActive { showsStrength = false }
        }
        .sheet(item: Binding(
            get: { sheet },
            set: { new in
                // Dismissal starts here; it finishes in onDismiss.
                if new == nil, addRequest != nil { isAddDismissing = true }
                sheet = new
            }
        ), onDismiss: {
            isAddDismissing = false
            if let pendingAdd {
                self.pendingAdd = nil
                // Never over W01: it has just taken the Add sheet's place.
                if !showsStrength { addRequest = pendingAdd }
            }
        }) { item in
            // One presentation for all three: Add › Start swaps to W01, and
            // W01 › Finish to the summary, inside the same sheet, cross-fading
            // (a different sheet id made SwiftUI dismiss and re-present,
            // showing Today in between). Each item still builds fresh content.
            ZStack {
                Group {
                    switch item {
                    case .add(let request): AddSheet(request: request)
                    case .strength: StrengthSessionView()
                    case .summary(let item): StrengthSummarySheet(summary: item.summary, display: item.display)
                    }
                }
                .id(item.contentID)
                .transition(.opacity)
            }
            // Sheet content doesn't inherit the modifiers above `.sheet`:
            // the same actions again (Add › Strength › Start, UMEVA+ › Ask Coach).
            .vessRootActions(rootActions)
        }
        // Pre-warm (first "+" took 1–1.5 s): a few seconds after launch,
        // build the sheet's content and search field one time, invisibly,
        // so a later first tap only has to present it.
        .background {
            if isPrewarming {
                AddSheet(request: AddFoodRequest(meal: .likely(at: AppClock.now, calendar: calendar), day: AppClock.now, type: .food))
                    .environment(\.vessAddSheetPrewarm, true)
                    .vessRootActions(rootActions)
                    .frame(width: 1, height: 1)
                    .opacity(0.01)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .task {
                        try? await Task.sleep(for: .milliseconds(400))
                        isPrewarming = false
                    }
            }
        }
        #if DEBUG
        // Captures: `-captureAdd` opens Add on Food; `-captureCoachSettings`
        // and `-captureCreateWithAI` show those sheets over Today.
        .task {
            guard ProcessInfo.processInfo.arguments.contains("-captureAdd") else { return }
            try? await Task.sleep(for: .seconds(3))
            requestAdd(.food)
        }
        // Captures: `-captureAddType <type>` opens Add on that type.
        .task {
            guard let type = CaptureFlags.addType else { return }
            try? await Task.sleep(for: .seconds(3))
            requestAdd(type)
        }
        // `-captureAddIngredient`, `-captureAddToSlot`: those screens over the app.
        .sheet(isPresented: .constant(CaptureFlags.opensAddIngredient)) {
            AddIngredientSheet { _ in }
                .vessRootActions(rootActions)
        }
        .fullScreenCover(isPresented: .constant(CaptureFlags.opensAddToSlot)) {
            NavigationStack { AddToSlotView(day: AppClock.now, meal: .dinner) }
                .vessRootActions(rootActions)
        }
        // Captures: `-captureAddDrink` opens Add on Drink.
        .task {
            guard ProcessInfo.processInfo.arguments.contains("-captureAddDrink") else { return }
            try? await Task.sleep(for: .seconds(3))
            requestAdd(.drink)
        }
        // Captures: `-captureDateSheet date|time`, the date or time sheet over the app.
        .sheet(isPresented: .constant(Self.captureDateSheet != nil)) {
            if Self.captureDateSheet == "time" {
                VESSDateSheet(title: "Reminder time", value: AppClock.now, components: .hourAndMinute) { _ in }
            } else {
                VESSDateSheet(title: "Sober since", value: AppClock.now, components: .date, range: .distantPast ... AppClock.now) { _ in }
            }
        }
        // Captures: `-captureSheet <kind>`, one of the small floating sheets.
        .sheet(isPresented: $captureSheetShown) {
            switch Self.captureSheet {
            case "confirm":
                VESSConfirmSheet(systemImage: "trash", title: "Discard this workout?",
                                 message: "No set is checked yet, so there is nothing to save.",
                                 confirmTitle: "Discard", role: .destructive, onConfirm: {}, onCancel: {})
            case "consent":
                AIConsentSheet(feature: .coach) {}
            case "signin":
                AISignInSheet()
            // The email code step: three digits typed, or a full code
            // turned down. Set in place; nothing is sent.
            case "code":
                AISignInSheet(captureCode: ("482", false))
            case "codeError":
                AISignInSheet(captureCode: ("482915", true))
            case "country" where ProcessInfo.processInfo.arguments.contains("-uiTesting"):
                // As ShoppingLocationFields presents it; the choice isn't saved.
                CountryPickerSheet(selection: .constant(ShoppingLocation.current()?.countryCode))
                    .vessSentenceCaseHeaders(false)
            case "productCheck" where ProcessInfo.processInfo.arguments.contains("-uiTesting"):
                ProductCheckCaptureSheet()
            // The supplement editor on the first supplement; nothing is saved
            // unless Save is tapped.
            case "supplement" where ProcessInfo.processInfo.arguments.contains("-uiTesting"):
                CaptureSupplementEditor()
            // Add ingredient, as the recipe editor opens it (`-captureQuery`
            // fills the search). Nothing is added.
            case "addIngredient" where ProcessInfo.processInfo.arguments.contains("-uiTesting"):
                AddIngredientSheet { _ in }
            // Log a cycle day for today, down to its multiline note.
            case "cycleDay" where ProcessInfo.processInfo.arguments.contains("-uiTesting"):
                CycleDaySheet(date: AppClock.now)
            // Add to pantry and Add to the grocery list; nothing is saved
            // unless Add is tapped.
            case "pantryItem" where ProcessInfo.processInfo.arguments.contains("-uiTesting"):
                AddPantryItemSheet()
            case "groceryItem" where ProcessInfo.processInfo.arguments.contains("-uiTesting"):
                AddGroceryItemSheet()
            default:
                NumberEditSheet(title: "Calories", unit: "kcal", value: 2250, range: 1200...6000, step: 50) { _ in }
            }
        }
        .sheet(isPresented: .constant(ProcessInfo.processInfo.arguments.contains("-captureCoachSettings"))) {
            CoachSettingsSheet()
                .vessRootActions(rootActions)
        }
        .sheet(isPresented: .constant(ProcessInfo.processInfo.arguments.contains("-captureCreateWithAI"))) {
            CreateWithAISheet(meal: .dinner, useSoon: [], proteinGap: nil)
                .vessRootActions(rootActions)
        }
        // `-captureNewTracker`: Sober's new tracker sheet; `-captureRecipeEditor`
        // (with `-recipesDemo`): the editor on the first own recipe.
        // `-captureAddHabit`: Add a habit with its suggestions;
        // `-captureAddExercise`: Strength's Add exercise list.
        .sheet(isPresented: .constant(ProcessInfo.processInfo.arguments.contains("-captureAddHabit"))) {
            AddHabitSheet(editing: nil)
                .vessRootActions(rootActions)
        }
        .sheet(isPresented: .constant(ProcessInfo.processInfo.arguments.contains("-captureAddExercise"))) {
            StrengthExercisePicker(title: "Add exercise") { _ in }
                .vessRootActions(rootActions)
        }
        .sheet(isPresented: .constant(ProcessInfo.processInfo.arguments.contains("-captureNewTracker"))) {
            NewTrackerSheet(tracker: nil, kind: .alcohol) { _ in }
                .vessRootActions(rootActions)
        }
        .fullScreenCover(isPresented: .constant(ProcessInfo.processInfo.arguments.contains("-captureRecipeEditor"))) {
            CaptureRecipeEditor()
        }
        .task {
            // `-cameraTiming`: open Add on Photo three times (one cold, two
            // warm), so the console shows how long the camera takes.
            guard CameraTiming.isPrinting else { return }
            // The light test keeps one sheet open while it runs.
            let isLightTest = ProcessInfo.processInfo.arguments.contains("-cameraLightTest")
            try? await Task.sleep(for: .seconds(3))
            for _ in 0..<(isLightTest ? 1 : 3) {
                UserDefaults.standard.set(AddType.photo.rawValue, forKey: "add.lastType")
                UserDefaults.standard.set(AppClock.now.timeIntervalSince1970, forKey: "add.lastTypeAt")
                requestAdd(nil)
                try? await Task.sleep(for: .seconds(isLightTest ? 16 : 4))
                addRequest = nil
                try? await Task.sleep(for: .seconds(3))
            }
        }
        .task { TabBarTrace.startIfAsked() }
        .task {
            // `-pushDemo`: Add on Food, then on Drink; each sheet runs its pushes.
            guard PushDemo.isOn else { return }
            await PushDemo.wait(6)
            requestAdd(ProcessInfo.processInfo.arguments.contains("-pushDemoDrink") ? .drink : .food)
            await PushDemo.wait(24)
            addRequest = nil
        }
        .task {
            guard PushDemo.opensDrinksDay else { return }
            await PushDemo.wait(2)
            requestAdd(.drink)
        }
        #endif
        .task {
            guard !didPrewarm else { return }
            didPrewarm = true
            // Late enough not to compete with the first taps after launch
            // (at 1 s it landed right on them); a "+" before then just
            // builds the sheet itself.
            try? await Task.sleep(for: .seconds(4))
            // Not under any sheet: W01 doesn't need a hidden Add sheet built.
            guard sheet == nil else { return }
            isPrewarming = true
        }
    }

    private enum TabIcon {
        /// An SF Symbol; selected, its `.fill` variant.
        case symbol(String)
        /// A custom outline asset and its filled twin.
        case asset(ImageResource, filled: ImageResource)
    }

    /// Outline icons when unselected, filled when selected. Unselected icons
    /// are pre-tinted and drawn as originals, so the glass bar shows them
    /// dimmed like the reference. The native bar draws its own copies of
    /// these images, so symbol effects on them never play; the system's
    /// selection animation is the only motion.
    private func tabLabel(_ title: LocalizedStringResource, icon: TabIcon, tab: AppTab) -> some View {
        Label {
            Text(title)
        } icon: {
            tabImage(icon, isSelected: selection == tab)
        }
    }

    /// Made once per icon and state: building them on every body pass cost
    /// ~110 ms of the first frame.
    private static var tabImages: [String: Image] = [:]

    private func tabImage(_ icon: TabIcon, isSelected: Bool) -> Image {
        let key: String = switch icon {
        case .symbol(let name): "\(name).\(isSelected)"
        case .asset(let resource, _): "\(String(describing: resource)).\(isSelected)"
        }
        if let cached = Self.tabImages[key] { return cached }
        let base: UIImage? = switch icon {
        case .symbol(let name): UIImage(systemName: isSelected ? "\(name).fill" : name)
        case .asset(let outline, let filled): UIImage(resource: isSelected ? filled : outline)
        }
        guard let base else { return Image(systemName: "questionmark") }
        let image = isSelected
            ? Image(uiImage: base.withRenderingMode(.alwaysTemplate))
            : Image(uiImage: base.withTintColor(UIColor(VESSColor.tertiaryText), renderingMode: .alwaysOriginal))
        Self.tabImages[key] = image
        return image
    }

    /// The Add sheet's request, if it is the sheet shown. Setting `nil`
    /// closes only the Add sheet, never W01.
    private var addRequest: AddFoodRequest? {
        get {
            if case .add(let request) = sheet { request } else { nil }
        }
        nonmutating set {
            if let newValue {
                sheet = .add(newValue)
            } else if case .add = sheet {
                sheet = nil
            }
        }
    }

    /// W01, the strength session. Closing it keeps the session.
    private var showsStrength: Bool {
        get {
            if case .strength = sheet { true } else { false }
        }
        nonmutating set {
            if newValue {
                sheet = .strength
            } else if case .strength = sheet {
                sheet = nil
            }
        }
    }

    /// The app-wide actions, for the tabs and for every root sheet and cover:
    /// presented content doesn't inherit the environment set around `.sheet`.
    private var rootActions: VESSRootActions {
        VESSRootActions(
            openAdd: VESSOpenAddAction { type in requestAdd(type) },
            openCoach: VESSOpenCoachAction {
                // From a sheet (UMEVA+ › Ask Coach in Add): close it first.
                closeRootSheet()
                selection = .today
                coachRequests += 1
            },
            openDiary: VESSOpenDiaryAction {
                closeRootSheet()
                diaryRequests += 1
                selection = .nutrition
            },
            // From the Add sheet this swaps it for W01 as one presentation;
            // a queued "+" is moot.
            openStrength: VESSOpenStrengthAction {
                pendingAdd = nil
                withAnimation(VESSMotion.sheetContentSwap) { showsStrength = true }
            },
            // W01 › Finish: the saved session's summary takes W01's place.
            showStrengthSummary: VESSShowStrengthSummaryAction { summary, display in
                withAnimation(VESSMotion.sheetContentSwap) {
                    sheet = .summary(StrengthSummaryItem(summary: summary, display: display))
                }
            }
        )
    }

    /// Closes the root sheet, with anything over it, as a swipe down would.
    private func closeRootSheet() {
        guard sheet != nil else { return }
        if addRequest != nil { isAddDismissing = true }
        sheet = nil
    }

    /// Opens the Add sheet, or, while the last one is still going down,
    /// opens it the moment that finishes, so a "+" is never lost.
    private func requestAdd(_ type: AddType?) {
        // W01 is on screen: Add waits for the session to close.
        guard !showsStrength else { return }
        undo.dismissForNavigation()
        let request = AddFoodRequest(meal: .likely(at: AppClock.now, calendar: calendar), day: AppClock.now, type: type)
        if AddSheet.initialType(for: request) == .photo {
            CameraTiming.tapped()
            // Built now, so the sheet's Photo only has to start it.
            PhotoCameraController.shared.prewarm()
        }
        if isAddDismissing || addRequest != nil {
            pendingAdd = request
        } else {
            addRequest = request
        }
    }

    /// Selecting Add presents the sheet and leaves the current tab selected.
    ///
    /// The tab bar selects the (empty) Add tab before asking the binding,
    /// and nothing told it to go back, so its blank content stayed on screen
    /// until the sheet's first build finished (about 2 s, sometimes dropping
    /// the sheet). Bumping `addTaps` re-renders the tab view at once, so it
    /// reads `selection` again and returns to the current tab; the sheet is
    /// presented on the next turn of the run loop, after that.
    private var tabSelection: Binding<AppTab> {
        Binding(
            get: { selection },
            set: { newValue in
                guard newValue == .add else {
                    // The current tab again: back to its top.
                    if newValue == selection { reselects[newValue, default: 0] += 1 }
                    selection = newValue
                    return
                }
                addTaps += 1
                AddSheetTiming.tapped()
                Task { @MainActor in
                    requestAdd(nil)
                }
            }
        )
    }
}

#if DEBUG
#Preview("Dark") {
    RootTabView()
        .previewEnvironment(LocalStore.preview())
        .preferredColorScheme(.dark)
}

#Preview("Light") {
    RootTabView()
        .previewEnvironment(LocalStore.preview())
        .preferredColorScheme(.light)
}
#endif

/// Opens Coach on Today from anywhere (B04's "Ask Coach something"). Set by
/// `RootTabView`; call it like a function, `openCoach()`.
struct VESSOpenCoachAction {
    let handler: () -> Void

    func callAsFunction() { handler() }

    static let none = VESSOpenCoachAction {}
}

extension EnvironmentValues {
    @Entry var vessOpenCoach: VESSOpenCoachAction = .none
}

/// Activity › Start strength workout (or Resume): shows W01 over the tabs.
/// Set by `RootTabView`; start the session first, then call it.
struct VESSOpenStrengthAction {
    let handler: () -> Void

    func callAsFunction() { handler() }

    static let none = VESSOpenStrengthAction {}
}

extension EnvironmentValues {
    @Entry var vessOpenStrength: VESSOpenStrengthAction = .none
}

/// The actions `RootTabView` puts in the environment, applied as one set
/// wherever it presents content.
struct VESSRootActions {
    let openAdd: VESSOpenAddAction
    let openCoach: VESSOpenCoachAction
    let openDiary: VESSOpenDiaryAction
    let openStrength: VESSOpenStrengthAction
    let showStrengthSummary: VESSShowStrengthSummaryAction
}

extension View {
    func vessRootActions(_ actions: VESSRootActions) -> some View {
        environment(\.vessOpenAdd, actions.openAdd)
            .environment(\.vessOpenCoach, actions.openCoach)
            .environment(\.vessOpenDiary, actions.openDiary)
            .environment(\.vessOpenStrength, actions.openStrength)
            .environment(\.vessShowStrengthSummary, actions.showStrengthSummary)
    }
}

/// W01 › Finish: swaps W01 for the summary of the session just saved, as
/// one presentation. Set by `RootTabView` on its sheet's content.
struct VESSShowStrengthSummaryAction {
    let handler: (WorkoutSummary, StrengthDisplay) -> Void

    func callAsFunction(_ summary: WorkoutSummary, display: StrengthDisplay) { handler(summary, display) }

    static let none = VESSShowStrengthSummaryAction { _, _ in }
}

extension EnvironmentValues {
    @Entry var vessShowStrengthSummary: VESSShowStrengthSummaryAction = .none
}

/// Today › Diary: switches to the Nutrition tab, on today. Set by
/// `RootTabView`; call it like a function, `openDiary()`.
struct VESSOpenDiaryAction {
    let handler: () -> Void

    func callAsFunction() { handler() }

    static let none = VESSOpenDiaryAction {}
}

extension EnvironmentValues {
    @Entry var vessOpenDiary: VESSOpenDiaryAction = .none
}

/// DEBUG: how long the first "+" takes, tap to the sheet's content on
/// screen. Console: subsystem "VESS", category "Timing".
enum AddSheetTiming {
    #if DEBUG
    private static var tapDate: Date?
    private static let logger = Logger(subsystem: AppLog.subsystem, category: "Timing")
    #endif

    static func tapped() {
        #if DEBUG
        tapDate = .now
        #endif
    }

    static func appeared() {
        #if DEBUG
        guard let tapDate else { return }
        Self.tapDate = nil
        logger.notice("Add sheet: tap → appear \(Int(Date.now.timeIntervalSince(tapDate) * 1000), privacy: .public) ms")
        #endif
    }
}

#if DEBUG
extension SwipeDemo {
    /// `-swipeDemoTabs [plan|you]`: the tabs the food clip opens before the diary.
    static var visitedTabs: [AppTab] {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-swipeDemoTabs") else { return [] }
        let next = index + 1 < arguments.count ? arguments[index + 1] : ""
        switch next {
        case "plan": return [.plan]
        case "you": return [.you]
        default: return [.plan, .you]
        }
    }
}
#endif

/// What the root sheet shows: one item, so Add, W01 and the summary never compete.
private enum RootSheet: Identifiable {
    case add(AddFoodRequest)
    case strength
    case summary(StrengthSummaryItem)

    /// The same for every case: going from one to another swaps the content
    /// of the sheet on screen instead of dismissing it and presenting anew.
    /// Only `nil` closes the sheet.
    var id: String { "root" }

    /// The content's identity inside the sheet (`.id`), so each item starts fresh.
    var contentID: String {
        switch self {
        case .add(let request): "add-\(request.id)"
        case .strength: "strength"
        case .summary(let item): "summary-\(item.id)"
        }
    }
}

/// A finished session's summary, in the root sheet.
private struct StrengthSummaryItem {
    let id = UUID()
    let summary: WorkoutSummary
    let display: StrengthDisplay
}

#if DEBUG
/// The supplement editor on the last supplement (the seeded one with a
/// reminder), once the sample data is in.
private struct CaptureSupplementEditor: View {
    @Environment(LocalStore.self) private var store

    var body: some View {
        if let supplement = store.supplements.last {
            SupplementEditSheet(supplement: supplement)
        }
    }
}

/// The recipe editor on the first own recipe, once the demo recipes are in.
private struct CaptureRecipeEditor: View {
    @Environment(LocalStore.self) private var store

    var body: some View {
        if CaptureFlags.opensNewRecipe {
            RecipeEditorView(recipe: nil)
        } else if let recipe = store.userRecipes.first {
            RecipeEditorView(recipe: recipe)
        }
    }
}
#endif

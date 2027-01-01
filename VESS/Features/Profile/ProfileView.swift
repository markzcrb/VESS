import SwiftUI

/// You (11): who you are, My statistics (sleep, heart, steps, nutrition,
/// water, strength, weight), daily goals and preferences, and the settings
/// screens (E01–E10).
struct ProfileView: View {
    @Environment(LocalStore.self) private var store
    #if DEBUG
    @Environment(RecipeCatalog.self) private var catalog
    #endif
    @Environment(\.vessHaptics) private var haptics
    @Environment(HealthDataStore.self) private var health
    @Environment(AccountStore.self) private var account
    @AppStorage(AppAppearance.storageKey) private var appearance = AppAppearance.default
    /// Read so the row updates when Where you shop changes.
    @AppStorage(ShoppingLocation.countryKey) private var shopCountry = ""
    @State private var showError = false
    @State private var confirmCycleOff = false
    @State private var confirmCycleDelete = false
    @State private var showPlus = false
    @Environment(PlanStore.self) private var planStore
    /// So a tapped supplement reminder can push Supplements.
    @State private var path = NavigationPath()
    /// Where the My statistics cards zoom from.
    @Namespace private var statsZoom
    /// The centred YOU title shows once the profile row is under the bar.
    @State private var showsTitle = false
    @State private var headerHeight: CGFloat = 0
    /// The page starts under the transparent bar, just below the status
    /// bar: both measured, the status bar on the stack and the status bar
    /// plus the navigation bar on the page.
    @State private var statusBarInset: CGFloat = 0
    @State private var barInset: CGFloat = 0
    /// Anything scrolled under the status bar: its strip turns opaque.
    @State private var isScrolled = false
    @ScaledMetric(relativeTo: .title2) private var avatarSize = VESSSize.profileAvatar
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        #if DEBUG
        let _ = SwipeTrace.event("profile.body")
        #endif
        NavigationStack(path: $path) {
            if let profile = store.profile {
                ScrollView {
                    VStack(alignment: .leading, spacing: VESSSpacing.section) {
                        header(profile)
                            .vessOnBand()
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
                        YouStatistics(profile: profile, path: $path, zoom: statsZoom)
                        // Settings below the statistics: one card per row.
                        VStack(alignment: .leading, spacing: VESSRowCard.headerAbove) {
                            goals(profile)
                            healthAndHabits
                            preferences(profile)
                            accountGroup
                            dataAndPrivacy
                            group("Notifications") { link(.notifications, icon: "bell", title: "Notifications") }
                            group("Appearance") {
                                link(.settings, icon: "circle.lefthalf.filled", title: "Appearance", value: Text(appearance.title))
                            }
                            group("Support") { link(.help, icon: "questionmark.circle", title: "Help") }
                            group("About") { link(.sources, icon: "book.closed", title: "Sources and methods") }
                        }
                        .vessRowStyle(.cards)
                    }
                    .padding(.horizontal, VESSSpacing.screenInset)
                    .padding(.top, VESSSpacing.xxs)
                    .padding(.bottom, VESSSpacing.huge)
                }
                .contentMargins(.top, statusBarInset, for: .scrollContent)
                .contentMargins(.top, barInset, for: .scrollIndicators)
                // Our own backdrop below; the system edge would cover the row at rest.
                .vessScrollEdgeEffectHidden(for: .top)
                .onScrollGeometryChange(for: CGFloat.self) { geometry in
                    geometry.contentOffset.y + geometry.contentInsets.top
                } action: { _, scrolled in
                    // The title once the row is past the navigation bar.
                    let navigationBar = max(barInset - statusBarInset, 0)
                    let under = scrolled > VESSSpacing.xxs + headerHeight - navigationBar
                    let scrolledUnder = scrolled > 0
                    guard under != showsTitle || scrolledUnder != isScrolled else { return }
                    if reduceMotion {
                        showsTitle = under
                        isScrolled = scrolledUnder
                    } else {
                        withAnimation(VESSMotion.fade) {
                            showsTitle = under
                            isScrolled = scrolledUnder
                        }
                    }
                }
                .ignoresSafeArea(.container, edges: .top)
                // Measured outside the page, which ignores the top safe area.
                .background {
                    Color.clear.onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { barInset = $0 }
                }
                .overlay(alignment: .top) { youBarBackdrop }
                #if DEBUG
                // `-captureScrolled [y]`: the lower stat cards, for captures
                // (optional anchor 0...1 down the content; 0.2 by default).
                .defaultScrollAnchor(Self.captureScrollAnchor)
                #endif
                // Back from a pushed screen keeps the list where it was.
                .vessStableBottomInset()
                .vessScreenBackground(clipsUnderBar: false)
                .vessScrollsToTopOnReselect()
                .vessTabBarFade()
                // The centred YOU title appears once the profile row has
                // scrolled under the bar; at rest the row leads the page.
                .vessDetailTitle("You", showsTitle: showsTitle)
                .profileDestinations()
                .healthDestinations()
                // What My statistics opens.
                .activityDestinations()
                .fuelDestinations()
                .hydrationDestinations()
                .youCardDestinations(zoom: statsZoom)
                .vessErrorAlert(isPresented: $showError)
                .vessDismissesUndoOnNavigation(path: path.count)
                .fullScreenCover(isPresented: $showPlus) { VESSPlusView() }
                #if DEBUG
                .navigationDestination(for: CaptureScreen.self) { screen in
                    switch screen {
                    case .cycle: CycleView()
                    case .pantry: PantryView()
                    case .recipe:
                        // The user's first recipe, else the first catalog recipe that fits them.
                        if let recipe = store.userRecipes.first ?? catalog.recipes.first(where: { recipe in
                            store.profile.map { RecipeFit.check(recipe, preferences: $0.preferences, allergies: $0.allergies).fits } ?? false
                        }) {
                            RecipeView(recipe: recipe)
                        }
                    case .addToSlot: AddToSlotView(day: AppClock.now, meal: .dinner)
                    case .nutrients: NutrientsView(day: AppClock.now)
                    case .foodDetail:
                        // The most recent food, as Add's Recent opens it. Nothing is logged.
                        if let food = store.recentFoods(limit: 1, now: AppClock.now).first {
                            FoodDetailView(food: food, day: AppClock.now, meal: .constant(.dinner), onLogged: {})
                        }
                    case .createFood:
                        // Create a food on the brand band, as outside the Add sheet. Nothing is saved.
                        CustomFoodForm { _ in }
                    case .recipeList:
                        // A collection's list: the recipes that fit the user.
                        if let profile = store.profile {
                            let items = RecipeDiscover.items(catalog.recipes, preferences: profile.preferences, allergies: profile.allergies)
                            RecipeListScreen(title: "Recipes", items: Array(RecipeDiscover.listed(items, meal: .all, preferences: profile.preferences).filter(\.fit.fits).prefix(8)))
                        }
                    case .myRecipes:
                        // Recipes › Mine, with `-recipesDemo` for its sections.
                        ScrollView {
                            MyRecipesContent()
                                .padding(.horizontal, VESSSpacing.screenInset)
                        }
                        .defaultScrollAnchor(Self.captureRouteScrollAnchor ?? .top, for: .initialOffset)
                        .vessScreenBackground()
                    }
                }
                #endif
            }
        }
        #if DEBUG
        // `-captureRouteScrolled y`: the pushed capture route scrolled to an
        // anchor (0...1 down the content), so lower rows are in frame.
        .defaultScrollAnchor(Self.captureRouteScrollAnchor, for: .initialOffset)
        #endif
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { statusBarInset = $0 }
        #if DEBUG
        // `-captureProfile`: You › Profile; `-captureSettings`: You ›
        // Appearance (E09, the settings screen). For captures.
        .onAppear {
            let arguments = ProcessInfo.processInfo.arguments
            if arguments.contains("-captureProfile") { path = NavigationPath([ProfileRoute.profile]) }
            if arguments.contains("-captureSettings") { path = NavigationPath([ProfileRoute.settings]) }
            if let index = arguments.firstIndex(of: "-captureRoute"), index + 1 < arguments.count {
                Self.appendCaptureRoute(arguments[index + 1], to: &path)
            }
        }
        #endif
        // A tapped supplement reminder opens Supplements, with a standard push.
        .onChange(of: NotificationResponder.shared.opensSupplements, initial: true) { _, opens in
            guard opens else { return }
            NotificationResponder.shared.openedSupplements()
            path = NavigationPath([ProfileRoute.supplements])
        }
    }

    /// Opaque behind the status bar once anything scrolls under it, and
    /// behind the navigation bar too once the title shows, so no text is
    /// ever visible behind them.
    private var youBarBackdrop: some View {
        VESSColor.background
            .frame(height: showsTitle ? barInset : (isScrolled ? statusBarInset : 0))
            .overlay(alignment: .bottom) {
                if showsTitle { VESSHairline() }
            }
            .frame(maxWidth: .infinity)
            .ignoresSafeArea(.container, edges: .top)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// The profile row: avatar, name, "Profile", to Profile. Borderless,
    /// set on the page like the rows below it.
    #if DEBUG
    private static var captureScrollAnchor: UnitPoint? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-captureScrolled") else { return nil }
        let y = index + 1 < arguments.count ? Double(arguments[index + 1]) : nil
        return UnitPoint(x: 0.5, y: y ?? 0.2)
    }
    #endif

    #if DEBUG
    /// Screens outside the You stack's own routes, pushed for captures.
    enum CaptureScreen: Hashable {
        case cycle, recipe, pantry, addToSlot, recipeList, nutrients, foodDetail, myRecipes, createFood
    }

    private static var captureRouteScrollAnchor: UnitPoint? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-captureRouteScrolled"), index + 1 < arguments.count,
              let y = Double(arguments[index + 1]) else { return nil }
        return UnitPoint(x: 0.5, y: y)
    }

    /// `-captureRoute <name>`: a screen the You stack can push, for captures
    /// (weight, energy and caffeine for the chart cards).
    private static func appendCaptureRoute(_ name: String, to path: inout NavigationPath) {
        switch name {
        case "account": path.append(ProfileRoute.account)
        case "shopping": path.append(ProfileRoute.shopping)
        case "sober": path.append(ProfileRoute.sober)
        case "goals": path.append(ProfileRoute.goals)
        case "body": path.append(ProfileRoute.body)
        case "notifications": path.append(ProfileRoute.notifications)
        case "privacy": path.append(ProfileRoute.privacy)
        case "help": path.append(ProfileRoute.help)
        case "sleep": path.append(HealthRoute.sleep)
        case "heart": path.append(HealthRoute.heart)
        case "stress": path.append(HealthRoute.stress)
        case "activityHistory": path.append(ActivityRoute.history)
        case "steps": path.append(ActivityRoute.steps(day: AppClock.now))
        case "strengthStats": path.append(ActivityRoute.strengthStats)
        case "healthHub": path.append(HealthRoute.hub)
        case "activity": path.append(ActivityRoute.activity)
        case "insights": path.append(FuelRoute.insights)
        case "alcohol": path.append(HydrationRoute.alcohol)
        case "nutritionPrefs": path.append(ProfileRoute.nutrition)
        case "cycle": path.append(CaptureScreen.cycle)
        case "recipe": path.append(CaptureScreen.recipe)
        case "pantry": path.append(CaptureScreen.pantry)
        case "addToSlot": path.append(CaptureScreen.addToSlot)
        case "recipeList": path.append(CaptureScreen.recipeList)
        case "myRecipes": path.append(CaptureScreen.myRecipes)
        case "nutrients": path.append(CaptureScreen.nutrients)
        case "foodDetail": path.append(CaptureScreen.foodDetail)
        case "createFood": path.append(CaptureScreen.createFood)
        case "hydration": path.append(HydrationRoute.hydration)
        case "hydrationHistory": path.append(HydrationRoute.history)
        case "supplements": path.append(ProfileRoute.supplements)
        case "habits": path.append(ProfileRoute.habits)
        case "weight": path.append(ProfileRoute.weight)
        case "fuel": path.append(FuelRoute.fuel)
        case "energy": path.append(FuelRoute.energy)
        case "caffeine": path.append(HydrationRoute.caffeine(day: AppClock.now))
        default: break
        }
    }
    #endif

    private func header(_ profile: UserProfile) -> some View {
        NavigationLink(value: ProfileRoute.profile) {
            // The chevron sits outside the row, so it stays at the trailing
            // edge when the row stacks at accessibility sizes.
            HStack(spacing: VESSSpacing.xs) {
                VESSRow(
                    title: Text(profile.name.isEmpty ? String(localized: "You") : profile.name),
                    subtitle: Text("Profile"),
                    titleStyle: .titleL
                ) {
                    ProfileAvatar(name: profile.name, size: min(avatarSize, VESSSize.profileAvatarMax))
                } trailing: {
                    EmptyView()
                }
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(VESSColor.tertiaryText)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("you.header")
    }

    private func goals(_ profile: UserProfile) -> some View {
        let targets = profile.nutritionTargets
        return VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
            VESSSectionHeader(title: "Daily goals")
            VESSCardGroup {
                link(.goals, icon: "flame", title: "Energy", value: Text("\(VESSFormat.calories(targets.calories))\u{00A0}kcal"))
                link(.goals, icon: "fish", title: "Protein", value: Text("\(VESSFormat.grams(targets.proteinGrams))\u{00A0}g"))
                link(.goals, icon: "drop", title: "Water", value: Text("\(VESSFormat.liters(fromMilliliters: profile.waterTargetMilliliters))\u{00A0}L"))
                link(.goals, icon: "figure.walk", title: "Steps", value: Text(VESSFormat.steps(Double(profile.dailyStepsTarget))))
            }
        }
    }

    private func preferences(_ profile: UserProfile) -> some View {
        VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
            VESSSectionHeader(title: "Preferences")
            VESSCardGroup {
                link(.nutrition, icon: "fork.knife", title: "Diet", value: Text(profile.dietTitle))
                link(.shopping, icon: "cart", title: "Where you shop", value: shoppingCountry)
                ProfileToggleRow(
                    systemImage: "calendar",
                    title: Text("Cycle tracking"),
                    subtitle: Text("Log periods and see an estimate. Stays on this iPhone unless you share it with Coach."),
                    isOn: Binding(get: { profile.isCycleTrackingOn }, set: { setCycleTracking($0, profile: profile) })
                )
                .accessibilityIdentifier("you.cycleTracking")
                .confirmationDialog("Turn off cycle tracking?", isPresented: $confirmCycleOff, titleVisibility: .visible) {
                    Button("Keep data on this iPhone") { saveCycleTracking(false) }
                        .keyboardShortcut(.defaultAction)
                    Button("Delete cycle data", role: .destructive) { confirmCycleDelete = true }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("Kept data stays hidden and comes back when you turn tracking on again.")
                }
                .alert("Delete cycle data?", isPresented: $confirmCycleDelete) {
                    Button("Delete", role: .destructive, action: deleteCycleData)
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("Every logged cycle day will be removed from this iPhone. This can't be undone.")
                }
            }
        }
    }

    /// Switching off with logged days asks first: keep them (hidden, and
    /// restored when switched on again) or delete them after a second confirm.
    private func setCycleTracking(_ isOn: Bool, profile: UserProfile) {
        if !isOn, !store.cycleDays.isEmpty {
            confirmCycleOff = true
            return
        }
        saveCycleTracking(isOn)
    }

    private func saveCycleTracking(_ isOn: Bool) {
        guard var updated = store.profile else { return }
        updated.cycleTrackingEnabled = isOn
        do {
            try store.saveProfile(updated)
        } catch {
            showError = true
        }
    }

    private func deleteCycleData() {
        do {
            try store.deleteCycleData()
            haptics.play(.warning)
            saveCycleTracking(false)
        } catch {
            showError = true
        }
    }

    /// Health screens and what you track.
    private var healthAndHabits: some View {
        group("Health & habits") {
            NavigationLink(value: HealthRoute.hub) {
                VESSListRow(systemImage: "heart", title: Text("Health"), subtitle: Text("Sleep, heart, stress and body"))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("you.health")
            link(.body, icon: "figure.stand", title: "Body")
            link(.habits, icon: "checklist", title: "Habits")
            link(.sober, icon: "leaf", title: "Sober")
            link(.supplements, icon: "pills", title: "Supplements")
        }
    }

    private var accountGroup: some View {
        group("Account") {
            link(.account, icon: "person.crop.circle", title: "Account", value: account.isSignedIn ? Text("Signed in") : Text("Not signed in"))
            // P02 is shown full screen, with its own close.
            Button { showPlus = true } label: {
                VESSListRow(iconAsset: "UmevaMark", title: Text("UMEVA+"), value: plusStatus)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("you.plus")
        }
    }

    private var dataAndPrivacy: some View {
        group("Data & privacy") {
            link(.privacy, icon: "lock", title: "Privacy and data")
            link(.appleHealth, icon: "heart.text.square", title: "Apple Health", value: Text(health.state.statusTitle))
        }
    }

    /// A titled group of settings rows, one card each.
    private func group<Rows: View>(_ title: LocalizedStringResource, @ViewBuilder rows: () -> Rows) -> some View {
        VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
            VESSSectionHeader(title: title)
            VESSCardGroup { rows() }
        }
    }

    /// The UMEVA+ badge, from the server's answer.
    private var plusStatus: Text {
        switch planStore.status {
        case .plus: Text("Active")
        // Higher limits for testing, not a subscription.
        case .tester: Text("Test account")
        case .activating: Text("Updating…")
        case .otherAccount: Text("Other account")
        case .signInNeeded: Text("Sign in")
        case .free: Text("Free")
        }
    }

    /// The chosen country, else the one suggested from the iPhone's region.
    private var shoppingCountry: Text? {
        let code = ShoppingLocation.isCountry(shopCountry) ? shopCountry : ShoppingLocation.suggestedCountryCode()
        return code.map { Text(verbatim: ShoppingLocation(countryCode: $0).countryName()) }
    }

    private func link(_ route: ProfileRoute, icon: String? = nil, title: LocalizedStringResource, value: Text? = nil) -> some View {
        NavigationLink(value: route) {
            VESSListRow(systemImage: icon, title: Text(title), value: value)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Routes

/// The You screens, pushed by value on the You stack.
enum ProfileRoute: Hashable {
    case goals, profile, body, weight, nutrition, supplements, appleHealth, notifications, privacy, settings, help, habits, account, sober, shopping, sources
    case helpArticle(HelpArticle)
}

extension View {
    func profileDestinations() -> some View {
        navigationDestination(for: ProfileRoute.self) { route in
            switch route {
            case .goals: GoalsView()
            case .profile: PersonalProfileView()
            case .body: BodyView()
            case .weight: WeightDetailView()
            case .nutrition: NutritionPreferencesView()
            case .supplements: SupplementsView()
            case .appleHealth: AppleHealthView()
            case .notifications: NotificationsView()
            case .privacy: PrivacyView()
            case .settings: SettingsView()
            case .shopping: ShoppingLocationView()
            case .help: HelpView()
            case .sources: SourcesView()
            case .habits: HabitsView()
            case .sober: SoberView()
            case .account: AccountView()
            case .helpArticle(let article): HelpArticleView(article: article)
            }
        }
    }
}

// MARK: - Shared rows

/// A hairline row with a checkmark when selected (Direction, Diet, Appearance).
struct ProfileCheckRow: View {
    let title: Text
    var subtitle: Text?
    /// A country's flag before the title (the country picker).
    var flagCode: String?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VESSRow(title: title, subtitle: subtitle, leading: {
                if let flagCode { VESSFlag(code: flagCode) }
            }, trailing: {
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(VESSColor.text)
                        .accessibilityHidden(true)
                }
            }, keepsTrailingOnTitleLine: true)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
    }
}

/// A row with a switch: hairline, or its own card in the card row style.
struct ProfileToggleRow: View {
    var systemImage: String?
    let title: Text
    var subtitle: Text?
    @Binding var isOn: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.vessRowStyle) private var rowStyle

    var body: some View {
        let isCard = rowStyle == .cards
        Toggle(isOn: $isOn) {
            // The icon sits by the title, not centred on a long subtitle;
            // at accessibility sizes it goes, as in VESSListRow.
            HStack(alignment: .top, spacing: isCard ? VESSRowCard.iconGap : VESSRow<EmptyView, EmptyView>.leadingGap) {
                if let systemImage, !dynamicTypeSize.isAccessibilitySize { VESSRowIcon(systemImage: systemImage) }
                VStack(alignment: .leading, spacing: isCard ? VESSRowCard.lineGap : VESSSpacing.xxs) {
                    title
                        .vessTextStyle(isCard ? .rowCardTitle : .bodyM)
                        .foregroundStyle(VESSColor.text)
                    subtitle?
                        .vessTextStyle(isCard ? .rowCardSubtitle : .bodyS)
                        .foregroundStyle(VESSColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .toggleStyle(.vess)
        .padding(.vertical, VESSSpacing.sm)
        .frame(minHeight: VESSSize.rowHeight)
        .vessRowCardInsets(hasSubtitle: subtitle != nil)
        // On a card, a tap anywhere on it switches, not only on the
        // switch's own button (which still takes the taps it covers).
        .modifier(CardToggleTap(isOn: $isOn, isActive: isCard))
    }
}

private struct CardToggleTap: ViewModifier {
    @Binding var isOn: Bool
    let isActive: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if isActive {
            content
                .contentShape(RoundedRectangle(cornerRadius: VESSRadius.rowCard, style: .continuous))
                .onTapGesture {
                    withAnimation(reduceMotion ? nil : VESSMotion.selection) { isOn.toggle() }
                }
        } else {
            content
        }
    }
}

/// The editorial line and optional intro at the top of each You screen.
struct ProfileIntro: View {
    let title: LocalizedStringResource
    var text: LocalizedStringResource?
    @Environment(\.vessRowStyle) private var rowStyle

    var body: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.md) {
            Text(title)
                .vessTextStyle(.editorialL)
                .foregroundStyle(VESSColor.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let text {
                Text(text)
                    .vessTextStyle(.bodyM)
                    .foregroundStyle(VESSColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.bottom, rowStyle == .cards ? VESSRowCard.afterText : 0)
    }
}

/// The scroll page every You destination uses.
struct ProfilePage<Content: View>: View {
    let title: LocalizedStringResource
    /// `.cards`: settings rows as one card per row (`settings-rows.png`),
    /// sections `VESSRowCard.headerAbove` apart.
    var rowStyle: VESSRowStyle = .hairline
    /// Sentence-case section headers over hairline content and chips
    /// (Nutrition preferences); card pages have them already.
    var sentenceCaseHeaders = false
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: rowStyle == .cards ? VESSRowCard.headerAbove : VESSSpacing.xl) {
                content
            }
            .vessRowStyle(rowStyle)
            .vessSentenceCaseHeaders(sentenceCaseHeaders)
            // Full width, so short pages (Help articles) aren't centred.
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, VESSSpacing.screenInset)
            .padding(.top, VESSSpacing.xs)
            .padding(.bottom, VESSSpacing.huge)
        }
        // The brand band on all of You's pages; section gradients stay on
        // their sections' screens.
        .vessScreenBackground()
        .vessDetailTitle(title)
        .vessHidesTabBar()
    }
}

// MARK: - Display

extension WellnessGoal {
    /// "Maintaining" in the You header.
    var shortTitle: LocalizedStringResource {
        switch self {
        case .loseWeight: "Losing weight"
        case .maintainWeight: "Maintaining"
        case .gainWeight: "Gaining weight"
        default: title
        }
    }
}

extension UserProfile {
    /// "Pescatarian", "No restrictions", "Vegetarian".
    /// A description kept from an earlier build stands in for "No restrictions".
    var dietTitle: LocalizedStringResource {
        if preferences.diet == .noRestrictions, let customDietDescription {
            return LocalizedStringResource(stringLiteral: customDietDescription)
        }
        return preferences.diet.title
    }
}

extension HealthSyncState {
    /// "Connected", "Not connected"…
    var statusTitle: LocalizedStringResource {
        switch self {
        case .notConnected: "Not connected"
        case .nothingShared: "Nothing shared"
        case .syncing: "Syncing…"
        case .available: "Connected"
        case .failed: "Couldn't sync"
        }
    }
}

#if DEBUG
#Preview {
    ProfileView()
        .previewEnvironment(LocalStore.preview())
        .preferredColorScheme(.dark)
}
#endif

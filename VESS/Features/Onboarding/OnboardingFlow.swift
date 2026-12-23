import SwiftUI
import UIKit

/// Progressive onboarding: B02, then one question per screen. "I already
/// use UMEVA" signs in first, then restores instead of asking again: the
/// profile from the user's iCloud ("Welcome back"), or, with nothing to
/// restore, the basics from Apple Health and one short screen for the rest.
/// The log itself is only ever on the iPhone it was made on. Finishing
/// saves the profile; `onFinish(restored)` runs first, so the app shows B03
/// (or B03 as "Welcome back").
struct OnboardingFlow: View {
    var onFinish: (_ restored: Bool) -> Void = { _ in }
    @Environment(LocalStore.self) private var store
    @Environment(AccountStore.self) private var account
    @Environment(ProfileMirror.self) private var mirror
    @Environment(HealthDataStore.self) private var health
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// DEBUG `-captureDraft` fills age 29, height 178 and weight 72, so the
    /// number steps can be captured with a value next to the unit.
    @State private var draft: OnboardingDraft = {
        let draft = OnboardingDraft()
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-captureDraft") {
            draft.ageText = "29"
            draft.heightText = "178"
            draft.weightText = "72"
        }
        #endif
        return draft
    }()
    /// DEBUG `-captureShopStep` opens on Where you shop, and
    /// `-captureStep <n>` on the step with raw value n, for captures.
    @State private var step: OnboardingStep = {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-captureShopStep") { return .shop }
        if let index = arguments.firstIndex(of: "-captureStep"), index + 1 < arguments.count,
           let raw = Int(arguments[index + 1]), let step = OnboardingStep(rawValue: raw) {
            return step
        }
        #endif
        return .welcome
    }()
    @State private var isMovingForward = true
    @State private var showError = false
    @State private var pendingHealthPreference: Bool?
    @State private var showSignIn = false

    /// After "I already use UMEVA" and sign-in.
    private enum Restore: Equatable {
        case checking
        case nothing
        case quickSetup(HealthProfileBasics)
    }
    /// DEBUG `-captureQuickSetup` opens Quick setup with nothing from
    /// Apple Health, for captures.
    @State private var restore: Restore? = {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-captureQuickSetup") {
            return .quickSetup(HealthProfileBasics())
        }
        #endif
        return nil
    }()
    @State private var isReadingHealth = false
    /// The Age, Height or Weight field is being edited: Continue keeps
    /// room for the keyboard's Done bar below it.
    @State private var editsNumber = false
    /// The step whose content is scrolled under the header (hairline shown).
    @State private var scrolledStep: OnboardingStep?
    /// The Apple Health step's request is open.
    @State private var isRequestingHealth = false
    /// "Restore from Apple Health" completed its request and read.
    @State private var didReadHealthBasics = false

    var body: some View {
        ZStack {
            // The brand screens' plain pearl / graphite, through every question.
            BrandBackground()

            if let restore {
                restoreScreen(restore)
                    .transition(.opacity)
            } else if step == .welcome {
                WelcomeView(onStart: { go(to: .goal) }, onSignIn: signIn)
                    .transition(.opacity)
            } else {
                questionScreen
                    .transition(.opacity)
            }
        }
        .sheet(isPresented: $showSignIn) {
            if account.isSignedIn { afterSignIn() }
        } content: {
            AISignInSheet(title: "Welcome back.",
                          text: "Signing in brings back Coach, photo estimates and AI Chef, and UMEVA+ comes back with your Apple Account. Your log is never stored in your account.")
        }
        .animation(reduceMotion ? nil : VESSMotion.spring, value: restore)
        .vessErrorAlert(isPresented: $showError) {
            if let pendingHealthPreference { finish(prefersAppleHealth: pendingHealthPreference) }
        }
    }

    // MARK: Question screens

    private var questionScreen: some View {
        let shownStep = step
        return VStack(spacing: 0) {
            // Its own height, never squeezed: at large sizes with the keyboard
            // up, the VStack compressed it and the scroll view's clip edge rose
            // into the progress line, slicing the content under it. Opaque in
            // the screen's colour, with a hairline only while content is
            // scrolled under it.
            progressHeader
                // Room under the progress line, so content scrolled under the
                // header is cut clear of it. Taken from the content's top
                // padding: nothing moves at rest.
                .padding(.bottom, VESSSpacing.sm)
                .fixedSize(horizontal: false, vertical: true)
                .background {
                    BrandBackground()
                        .overlay(alignment: .bottom) {
                            if scrolledStep == step {
                                VESSHairline().transition(.opacity)
                            }
                        }
                }
                .animation(reduceMotion ? nil : VESSMotion.fade, value: scrolledStep == step)
                .zIndex(1)

            // The whole scroll view is replaced per step, inside a ZStack so the
            // outgoing and incoming steps overlay each other during the
            // transition. (In the VStack they were laid out together, which
            // left a ghost of the previous step and blocked taps.)
            ZStack {
                ScrollView {
                    stepContent
                        .padding(.horizontal, VESSSpacing.screenInset)
                        .padding(.top, VESSSpacing.xl - VESSSpacing.sm)
                        .padding(.bottom, VESSSpacing.xl)
                }
                // Dragging closes the keyboard right away: while the keyboard follows
                // the finger, the Done bar rides over the docked Continue.
                .scrollDismissesKeyboard(.immediately)
                // Per step: the outgoing step's scroll view can't clear or
                // set the incoming step's hairline.
                .onScrollGeometryChange(for: Bool.self) { geometry in
                    geometry.contentOffset.y > -geometry.contentInsets.top
                } action: { _, isScrolled in
                    if isScrolled {
                        scrolledStep = shownStep
                    } else if scrolledStep == shownStep {
                        scrolledStep = nil
                    }
                }
                .id(step)
                .transition(stepTransition)
            }
            .frame(maxHeight: .infinity)
            .clipped()
            .vessKeyboardDoneButton()

            // Docked above the keyboard. (Hiding it while the keyboard is up
            // moved the layout under taps when focus changed between fields.)
            footer
                .padding(.horizontal, VESSSpacing.screenInset)
                .padding(.top, VESSSpacing.sm)
                .padding(.bottom, VESSSpacing.md)
        }
        // Age, Height, Weight: room for the Done bar from the moment the
        // number field takes focus, before the keyboard rises. Waiting for the bar left Done over
        // Continue on iOS 27.2 (keyboard avoidance settled short of the late
        // bar). The scroll view is already this short when the keyboard
        // scrolls the field into view, so the field ends above Continue.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if step.asksNumber && editsNumber {
                Color.clear
                    .frame(height: VESSSize.keyboardDoneBar + VESSSpacing.xs)
                    .accessibilityHidden(true)
            }
        }
        // Set from the step it lands on: number steps focus their field as
        // they appear (Height to Weight keeps the keyboard up), other steps
        // have none. A late keyboard-hide from the outgoing step can't leave
        // the flag cleared under an open number pad, and a stale flag can't
        // reserve dead space on a step without one.
        .onChange(of: step) {
            editsNumber = step.asksNumber
            // A step's scroll view starts at rest; a step left scrolled
            // never reports its way back, so its hairline would return stale.
            scrolledStep = nil
        }
        .task {
            for await _ in NotificationCenter.default.notifications(named: UIResponder.keyboardWillHideNotification) {
                editsNumber = false
            }
        }
    }

    private var progressHeader: some View {
        let questions = OnboardingStep.questions
        let index = (questions.firstIndex(of: step) ?? 0) + 1

        // Back · centred tracked-caps title · step counter at the 20 pt
        // margin, then a neutral progress line (progress isn't a link).
        // VoiceOver: Back, title, step, in that order.
        return VStack(spacing: VESSSpacing.sm) {
            ZStack {
                // The title is centred on the screen, not between the controls.
                Text(step.headerTitle)
                    .vessTextStyle(.labelCaps)
                    .foregroundStyle(VESSColor.text)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilitySortPriority(2)
                    .multilineTextAlignment(.center)
                    // Clear of the back button and the counter on either side.
                    .padding(.horizontal, VESSSpacing.screenInset + VESSHitTarget.minimum)
                    .frame(maxWidth: .infinity, minHeight: VESSHitTarget.minimum)
                HStack {
                    // The circular ‹ of the sheet headers (Coach, Profile).
                    VESSIconButton(systemImage: "chevron.left", label: "Back") {
                        if let previous = step.previous { go(to: previous) }
                    }
                    .accessibilitySortPriority(3)
                    Spacer()
                    Text(verbatim: "\(index)/\(questions.count)")
                        .vessTextStyle(.caption)
                        .foregroundStyle(VESSColor.secondaryText)
                        .monospacedDigit()
                        .accessibilityLabel(Text("Step \(index) of \(questions.count)"))
                        .accessibilitySortPriority(1)
                }
                // The circle, not its hit area, on the 20 pt margin.
                .padding(.leading, VESSSpacing.screenInset - (VESSHitTarget.minimum - VESSSize.iconButton) / 2)
                .padding(.trailing, VESSSpacing.screenInset)
            }
            .accessibilityElement(children: .contain)

            VESSVesselLine(value: Double(index) / Double(questions.count), tint: VESSColor.text)
                .padding(.horizontal, VESSSpacing.screenInset)
                .animation(reduceMotion ? nil : VESSMotion.spring, value: index)
        }
        .padding(.top, VESSSpacing.xs)
        // Like a navigation bar, the header stops growing at large sizes.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    @ViewBuilder
    private var stepContent: some View {
        switch step {
        case .welcome: EmptyView()
        case .goal: GoalStep(draft: draft)
        case .name: NameStep(draft: draft)
        case .age: AgeStep(draft: draft) { editsNumber = true }
        case .sex: SexStep(draft: draft)
        case .height: HeightStep(draft: draft) { editsNumber = true }
        case .weight: WeightStep(draft: draft) { editsNumber = true }
        case .activity: ActivityStep(draft: draft)
        case .diet: DietStep(draft: draft)
        case .restrictions: RestrictionsStep(draft: draft)
        case .focus: FocusStep(draft: draft)
        case .shop: ShopStep(draft: draft)
        case .appleHealth: AppleHealthStep()
        }
    }

    @ViewBuilder
    private var footer: some View {
        if step == .appleHealth {
            // Always on to the system sheet (App Review 5.1.1(iv)); the user
            // chooses there.
            Button("Continue", action: requestHealthThenFinish)
                .buttonStyle(.vessPrimary)
                .disabled(isRequestingHealth)
                .accessibilityIdentifier("onboarding.continue")
        } else if step == .shop {
            // The secondary action as a text link under Continue (R04), as
            // Welcome's "I already use UMEVA".
            VStack(spacing: VESSSpacing.xs) {
                Button("Continue") {
                    if let country = draft.shopCountry {
                        ShoppingLocation(countryCode: country).save()
                    }
                    if let next = step.next { go(to: next) }
                }
                .buttonStyle(.vessPrimary)
                .accessibilityIdentifier("onboarding.continue")
                Button("Skip") {
                    if let next = step.next { go(to: next) }
                }
                .buttonStyle(.brandText)
                .accessibilityIdentifier("onboarding.skip")
            }
        } else {
            Button("Continue") {
                if let next = step.next { go(to: next) }
            }
            .buttonStyle(.vessPrimary)
            .disabled(!draft.isComplete(step))
            .accessibilityIdentifier("onboarding.continue")
        }
    }

    private var stepTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        let edge: Edge = isMovingForward ? .trailing : .leading
        return .asymmetric(
            insertion: .move(edge: edge).combined(with: .opacity),
            removal: .opacity
        )
    }

    // MARK: Actions

    private func go(to newStep: OnboardingStep) {
        isMovingForward = newStep > step
        withAnimation(reduceMotion ? nil : VESSMotion.spring) {
            step = newStep
        }
    }

    private func signIn() {
        if account.isSignedIn {
            afterSignIn()
        } else {
            showSignIn = true
        }
    }

    // MARK: Restore

    @ViewBuilder
    private func restoreScreen(_ stage: Restore) -> some View {
        switch stage {
        case .checking:
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityLabel(Text("Looking for your profile"))
        case .nothing:
            NothingToRestoreView(canUseHealth: health.canConnect, isReadingHealth: isReadingHealth,
                                 onHealth: restoreFromHealth, onSetUpAgain: setUpAgain)
        case .quickSetup(let basics):
            QuickSetupView(draft: draft, basics: basics) { finish(prefersAppleHealth: didReadHealthBasics) }
        }
    }

    /// Signed in: the profile from iCloud if there is one, then "Welcome
    /// back"; otherwise the "Nothing to restore" screen. Never the questions.
    private func afterSignIn() {
        restore = .checking
        Task {
            if let mirrored = await mirror.load() {
                do {
                    onFinish(true)
                    try store.saveProfile(mirrored.makeProfile(now: .now, calendar: .current))
                } catch {
                    restore = .nothing
                    showError = true
                }
            } else {
                restore = .nothing
            }
        }
    }

    private func restoreFromHealth() {
        isReadingHealth = true
        Task {
            let read = await health.readBasics()
            didReadHealthBasics = read != nil
            let basics = read ?? HealthProfileBasics()
            draft.prefill(with: basics, now: .now, calendar: .current)
            isReadingHealth = false
            restore = .quickSetup(basics)
        }
    }

    private func setUpAgain() {
        restore = nil
        go(to: .goal)
    }

    /// The Apple Health step's Continue: the system sheet, then finish
    /// whatever the user chose there. `prefersAppleHealth` is whether the
    /// request completed (Health never says what was allowed); then the
    /// first read, so Today has the values.
    private func requestHealthThenFinish() {
        guard !isRequestingHealth else { return }
        isRequestingHealth = true
        Task {
            let completed = await health.requestAccess()
            isRequestingHealth = false
            finish(prefersAppleHealth: completed)
            if completed, let profile = store.profile {
                await health.refresh(stepsTarget: profile.dailyStepsTarget)
            }
        }
    }

    private func finish(prefersAppleHealth: Bool) {
        pendingHealthPreference = prefersAppleHealth
        guard let profile = draft.makeProfile(prefersAppleHealth: prefersAppleHealth, now: .now, calendar: .current) else {
            // A required answer is missing; return to the first incomplete step.
            if let incomplete = OnboardingStep.questions.first(where: { !draft.isComplete($0) }) {
                go(to: incomplete)
            }
            return
        }
        do {
            onFinish(false)
            try store.saveProfile(profile)
        } catch {
            showError = true
        }
    }
}

private extension OnboardingStep {
    /// Steps whose one input is a number pad, with the keyboard's Done bar.
    var asksNumber: Bool {
        self == .age || self == .height || self == .weight
    }

    /// The centred caps title above each question.
    var headerTitle: LocalizedStringResource {
        switch self {
        case .welcome: "Welcome"
        case .goal: "Goal"
        case .name, .age, .sex, .height, .weight: "About you"
        case .activity: "Activity"
        case .diet: "Diet"
        case .restrictions: "Avoid"
        case .focus: "Focus"
        case .shop: "Where you shop"
        case .appleHealth: "Apple Health"
        }
    }
}

#if DEBUG
#Preview("Onboarding") {
    OnboardingFlow()
        .environment(LocalStore.preview(.empty))
        .environment(AccountStore.make())
        .environment(ProfileMirror(storage: nil))
        .environment(HealthDataStore())
}
#endif

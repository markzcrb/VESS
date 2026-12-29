import SwiftUI

/// Where a question sits in onboarding ("Step 6 of 12"), set by
/// `OnboardingFlow` for the step line above the title.
struct OnboardingStepPosition: Equatable, Sendable {
    let index: Int
    let count: Int
}

extension EnvironmentValues {
    @Entry var onboardingStepPosition: OnboardingStepPosition?
}

/// Shared layout for a question: the question as the Day Word-sized title,
/// one line of context, then the answers. Section headers are sentence
/// case; option and value rows are card rows (`.vessRowStyle(.cards)` on
/// each group, so headers over chips stay flush with the margin).
private struct QuestionScaffold<Content: View>: View {
    let title: LocalizedStringKey
    var subtitle: LocalizedStringKey?
    @ViewBuilder let content: Content

    @Environment(\.onboardingStepPosition) private var position

    var body: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xl) {
            // 12 pt, as R04: at 8 the subtitle read as part of the title.
            VStack(alignment: .leading, spacing: VESSSpacing.sm) {
                // "STEP 6 OF 12" above the title (R04). VoiceOver hears the
                // step from the progress bar in the header instead.
                if let position {
                    Text("Step \(position.index) of \(position.count)")
                        .vessTextStyle(.labelCaps)
                        .foregroundStyle(VESSColor.secondaryText)
                        .padding(.bottom, VESSSpacing.xxs)
                        .accessibilityHidden(true)
                }
                Text(title)
                    .vessTextStyle(.dayWord)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if let subtitle {
                    Text(subtitle)
                        .vessTextStyle(.bodyM)
                        .foregroundStyle(VESSColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            content
        }
        .vessSentenceCaseHeaders()
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Step 2: Goal

struct GoalStep: View {
    @Bindable var draft: OnboardingDraft

    var body: some View {
        QuestionScaffold(title: "What brings you to UMEVA?", subtitle: "Choose the one that matters most right now.") {
            VESSRowGroup {
                ForEach(WellnessGoal.allCases, id: \.self) { goal in
                    VESSOptionRow(title: goal.title, isSelected: draft.goal == goal) {
                        draft.goal = goal
                    }
                }
            }
            .vessRowStyle(.cards)
        }
    }
}

// MARK: - Steps 3-7: About you, one answer per screen

struct NameStep: View {
    @Bindable var draft: OnboardingDraft
    /// Return: the same path as Continue.
    var onSubmit: () -> Void
    @FocusState private var isFocused: Bool

    var body: some View {
        QuestionScaffold(title: "What should we call you?", subtitle: "Optional. Used to greet you.") {
            VStack(alignment: .leading, spacing: VESSSpacing.xs) {
                HStack(spacing: VESSSpacing.xs) {
                    TextField(text: $draft.name, prompt: Text(verbatim: "")) { Text("Name") }
                        .focused($isFocused)
                        .textContentType(.givenName)
                        // Return goes on, as Continue does (outsiders-1/2).
                        .submitLabel(.next)
                        .onSubmit(onSubmit)
                        .vessTextStyle(.inputHero)
                        .foregroundStyle(VESSColor.text)
                        // Drawn, not a system placeholder: that one is under 4.5:1.
                        .background(alignment: .leading) {
                            if draft.name.isEmpty {
                                Text("Your name")
                                    .vessTextStyle(.inputHero)
                                    .foregroundStyle(VESSColor.tertiaryText)
                                    .lineLimit(1)
                                    // Shrinks rather than truncates at AX5.
                                    .minimumScaleFactor(0.5)
                                    .accessibilityHidden(true)
                            }
                        }
                        .accessibilityIdentifier("onboarding.name")
                    if !draft.name.isEmpty {
                        Button {
                            draft.name = ""
                            // Back to typing, as a system clear button does.
                            isFocused = true
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .vessTextStyle(.titleL)
                                .foregroundStyle(VESSColor.tertiaryText)
                                .frame(minWidth: VESSHitTarget.minimum, minHeight: VESSHitTarget.minimum)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("Clear name"))
                        .accessibilityIdentifier("onboarding.name.clear")
                    }
                }
                Rectangle()
                    .fill(isFocused ? VESSColor.borderStrong : VESSColor.divider)
                    .frame(height: 1)
                    .accessibilityHidden(true)
            }
            .onAppear { isFocused = true }
        }
    }
}

struct AgeStep: View {
    @Bindable var draft: OnboardingDraft
    /// The number field took focus (the keyboard's Done bar is coming).
    var onFocus: () -> Void

    var body: some View {
        QuestionScaffold(title: "How old are you?", subtitle: "Used to estimate your starting targets. You can change them anytime.") {
            VESSNumberField("Age", text: $draft.ageText, unit: "years",
                            spokenValue: Int(draft.ageText).map { String(localized: "\($0) years") },
                            style: .inputHero, focusesOnAppear: true, onFocus: onFocus)
                .keyboardType(.numberPad)
                .accessibilityIdentifier("onboarding.age")
        }
    }
}

struct SexStep: View {
    @Bindable var draft: OnboardingDraft

    var body: some View {
        QuestionScaffold(title: "Which sex should the estimate use?", subtitle: "Energy formulas differ by sex. Prefer not to say uses a value in between.") {
            // One row of three; stacked option cards when the row doesn't fit.
            VESSOptionSegments(label: "Sex", selection: $draft.sex, options: Sex.allCases.map { ($0, $0.title) })
        }
    }
}

struct HeightStep: View {
    @Bindable var draft: OnboardingDraft
    var onFocus: () -> Void

    var body: some View {
        QuestionScaffold(title: "How tall are you?", subtitle: "Used to estimate your starting targets. You can change them anytime.") {
            VESSNumberField("Height", text: $draft.heightText, unit: "cm",
                            spokenValue: draft.heightText.isEmpty ? nil : String(localized: "\(draft.heightText)\u{00A0}cm"),
                            style: .inputHero, focusesOnAppear: true, onFocus: onFocus)
                .keyboardType(.decimalPad)
                .accessibilityIdentifier("onboarding.height")
        }
    }
}

struct WeightStep: View {
    @Bindable var draft: OnboardingDraft
    var onFocus: () -> Void

    var body: some View {
        QuestionScaffold(
            title: "What do you weigh?",
            subtitle: "Used to estimate your starting targets. You can change them anytime."
        ) {
            VESSNumberField("Weight", text: $draft.weightText, unit: "kg",
                            spokenValue: draft.weightText.isEmpty ? nil : String(localized: "\(draft.weightText)\u{00A0}kg"),
                            style: .inputHero, focusesOnAppear: true, onFocus: onFocus)
                .keyboardType(.decimalPad)
                .accessibilityIdentifier("onboarding.weight")
        }
    }
}

// MARK: - Step 4: Activity

struct ActivityStep: View {
    @Bindable var draft: OnboardingDraft

    var body: some View {
        QuestionScaffold(title: "How active is a typical week?", subtitle: "Count everyday movement as well as exercise.") {
            VESSRowGroup {
                ForEach(ActivityLevel.allCases, id: \.self) { level in
                    VESSOptionRow(title: level.title, detail: level.detail, isSelected: draft.activityLevel == level) {
                        draft.activityLevel = level
                    }
                }
            }
            .vessRowStyle(.cards)
        }
    }
}

// MARK: - Step 5: Diet

struct DietStep: View {
    @Bindable var draft: OnboardingDraft

    /// P01's options: one diet, and any of the "also prefer" chips.
    var body: some View {
        QuestionScaffold(title: "How do you like to eat?") {
            VStack(alignment: .leading, spacing: VESSSpacing.xl) {
                VESSRowGroup {
                    ForEach(Diet.allCases, id: \.self) { diet in
                        VESSOptionRow(title: diet.title, isSelected: draft.diet == diet) {
                            draft.diet = diet
                        }
                    }
                }
                .vessRowStyle(.cards)
                VStack(alignment: .leading, spacing: VESSSpacing.md) {
                    VESSSectionHeader(title: "Also prefer · any")
                    VESSChipFlow {
                        ForEach(FoodPreference.allCases, id: \.self) { preference in
                            VESSChip(title: preference.title, isSelected: draft.alsoPrefer.contains(preference)) {
                                draft.alsoPrefer.formSymmetricDifference([preference])
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Step 6: Allergies and restrictions

struct RestrictionsStep: View {
    @Bindable var draft: OnboardingDraft

    var body: some View {
        QuestionScaffold(title: "Anything you avoid?", subtitle: "Select all that apply, or continue if none do.") {
            VStack(alignment: .leading, spacing: VESSSpacing.lg) {
                VESSChipFlow {
                    ForEach(Allergen.allCases, id: \.self) { allergen in
                        VESSChip(title: allergen.title, isSelected: draft.allergies.contains(allergen)) {
                            draft.allergies.formSymmetricDifference([allergen])
                        }
                    }
                }
                VESSTextField("Other", text: $draft.otherRestriction, prompt: Text("Anything else, optional"), sentenceCaseTitle: true)
            }
        }
    }
}

// MARK: - Step 7: Focus areas

struct FocusStep: View {
    @Bindable var draft: OnboardingDraft

    var body: some View {
        QuestionScaffold(title: "What matters to you?", subtitle: "UMEVA will bring these forward. Choose any.") {
            VESSChipFlow {
                ForEach(FocusArea.allCases, id: \.self) { area in
                    VESSChip(title: area.title, isSelected: draft.focusAreas.contains(area)) {
                        draft.focusAreas.formSymmetricDifference([area])
                    }
                }
            }
        }
    }
}

// MARK: - Step 8: Where you shop

struct ShopStep: View {
    @Bindable var draft: OnboardingDraft

    var body: some View {
        QuestionScaffold(title: "Where do you shop?", subtitle: "Food search shows products sold there first, and prices use its currency. You can change it in You.") {
            ShoppingLocationFields(countryCode: $draft.shopCountry)
                .vessRowStyle(.cards)
        }
    }
}

// MARK: - Step 9: Apple Health

/// Explains what VESS reads from Apple Health and why. Its Continue always
/// opens the system sheet, where the user chooses (App Review 5.1.1(iv)).
struct AppleHealthStep: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        QuestionScaffold(
            title: "Apple Health",
            subtitle: "UMEVA can use what Apple Health already knows, so you log less."
        ) {
            VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
                VESSSectionHeader(title: "Read from Health")
                VESSRowGroup {
                    // Every type HealthKitService asks for (candidateTypes), so
                    // this matches the system sheet that follows.
                    reason("Steps and active energy", detail: "Reflects how much you move", systemImage: "figure.walk")
                    reason("Workouts", detail: "So you don't log them twice", systemImage: "dumbbell")
                    reason("Weight, body fat and waist", detail: "Shown in You, with their trends", systemImage: "scalemass")
                    reason("Sleep", detail: "Your nights and their patterns", systemImage: "bed.double")
                    reason("Heart rate and HRV", detail: "Resting heart and stress patterns", systemImage: "heart")
                    reason("State of Mind and mindful minutes", detail: "Shown next to your stress estimate, never part of it", systemImage: "brain.head.profile")
                }
            }
            .vessRowStyle(.cards)
            // All six fit above Continue and the privacy line at the default
            // size; accessibility sizes scroll.
            .vessCompactRowCards()

            // Under Continue (OnboardingFlow's footer), except at
            // accessibility sizes, where docked it would cover the screen.
            if dynamicTypeSize.isAccessibilitySize {
                AppleHealthPrivacyLine()
            }
        }
    }

    private func reason(_ title: LocalizedStringKey, detail: LocalizedStringKey, systemImage: String) -> some View {
        VESSRow(
            title: Text(title),
            subtitle: Text(detail),
            // Hidden at accessibility sizes, like VESSListRow's icons, so
            // the text keeps the card's width.
            leading: { if !dynamicTypeSize.isAccessibilitySize { VESSRowIcon(systemImage: systemImage) } },
            trailing: { EmptyView() }
        )
        .accessibilityElement(children: .combine)
    }
}

/// What happens after the Apple Health step's Continue, and that UMEVA only
/// reads: under the button (outsiders-3), or after the reasons at
/// accessibility sizes.
struct AppleHealthPrivacyLine: View {
    var body: some View {
        Text("Next, Apple Health asks what to share. Choose there; you can change it anytime in the Health app. UMEVA only reads, never writes.")
            .vessTextStyle(.caption)
            .foregroundStyle(VESSColor.tertiaryText)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
    }
}

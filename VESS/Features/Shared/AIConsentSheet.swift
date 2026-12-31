import SwiftUI

/// Asked once before the first Coach message or photo estimate: what is
/// sent, to whom, and that VESS doesn't keep it (App Store 5.1.2(i)).
/// Allow stores consent for this feature and processor; Don't allow sends nothing.
struct AIConsentSheet: View {
    let feature: AIFeature
    let onAllow: () -> Void

    @Environment(AIConsentStore.self) private var consent
    @Environment(AccountStore.self) private var account
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var contentHeight: CGFloat = 0
    @State private var actionsHeight: CGFloat = 0
    /// The safe area under the pinned actions (the home indicator).
    @State private var actionsBottomInset: CGFloat = 0

    var body: some View {
        // A floating sheet sized to its content: the large leading title,
        // every fact about what is sent (none dropped for size), then the
        // note and both choices. Taller than the screen it stops at the
        // large detent and scrolls.
        ScrollView {
            VStack(alignment: .leading, spacing: VESSSpacing.xl) {
                VESSFloatingSheetHeader(title: title)

                VESSRowGroup {
                    // The recipient first, before the long list of what is sent.
                    fact("To whom", Text("\(AIProcessor.displayName), through UMEVA's server. Processed in the United States."))
                    fact("What is sent", sent)
                    fact("Kept?", Text("UMEVA doesn't store it. \(AIProcessor.company) processes it under its API terms."))
                    fact("What stays here", Text("Your log, profile and history stay on this iPhone."))
                }
                // One card per fact on the sheet's card surface.
                .vessRowStyle(.cards, onCardSurface: true)

                // At accessibility sizes the buttons end the page, so
                // what is sent isn't squeezed above a tall pinned area.
                if dynamicTypeSize.isAccessibilitySize { actions }
            }
            .padding(.horizontal, VESSSpacing.screenInset)
            .padding(.top, VESSSpacing.xxl)
            .padding(.bottom, VESSSpacing.md)
            .vessMeasuresFloatingSheet($contentHeight)
        }
        .scrollBounceBehavior(.basedOnSize)
        // When the facts overflow, the indicator shows there is more.
        .scrollIndicators(.visible)
        .scrollIndicatorsFlash(onAppear: true)
        // Otherwise the note and both choices stay pinned below the facts,
        // so Allow and Don't allow are always in view.
        .modifier(PinnedActions(isPinned: !dynamicTypeSize.isAccessibilitySize) {
            actions
                .padding(.horizontal, VESSSpacing.screenInset)
                .padding(.top, VESSSpacing.md)
                .padding(.bottom, VESSSpacing.xs)
                .vessMeasuresFloatingSheet($actionsHeight)
                .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { actionsBottomInset = $0 }
        })
        .vessFloatingSheetBackground()
        .vessFloatingSheet("consent.\(feature)", contentHeight: sheetHeight)
    }

    /// The facts plus the pinned actions and the safe area under them; 0
    /// until both are measured, so the sheet resizes once, not twice.
    private var sheetHeight: CGFloat {
        guard contentHeight > 0 else { return 0 }
        if dynamicTypeSize.isAccessibilitySize { return contentHeight }
        guard actionsHeight > 0 else { return 0 }
        return contentHeight + actionsHeight + actionsBottomInset
    }

    /// The actions as a bar under the scroll: the system's scroll edge
    /// effect on iOS 26, the card with a hairline before.
    private struct PinnedActions<Bar: View>: ViewModifier {
        let isPinned: Bool
        @ViewBuilder let bar: Bar

        func body(content: Content) -> some View {
            if !isPinned {
                content
            } else if #available(iOS 26, *) {
                content.safeAreaBar(edge: .bottom, spacing: 0) { bar }
            } else {
                content.safeAreaInset(edge: .bottom, spacing: 0) {
                    bar
                        .frame(maxWidth: .infinity)
                        .background(VESSColor.card.ignoresSafeArea(edges: .bottom))
                        .overlay(alignment: .top) { VESSHairline() }
                }
            }
        }
    }

    /// The note, Allow and Don't allow.
    private var actions: some View {
        VStack(spacing: VESSSpacing.xs) {
            Group {
                if account.isSignedIn {
                    Text("You can turn this off any time in You › Privacy and data.")
                } else {
                    Text("Needs an account. You can turn this off any time in You › Privacy and data.")
                }
            }
            .vessTextStyle(.bodyS)
            .foregroundStyle(VESSColor.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, VESSSpacing.xxs)
            Button("Allow") {
                consent.grant(feature)
                dismiss()
                onAllow()
            }
            .buttonStyle(.vessPrimary)
            .accessibilityIdentifier("consent.allow")
            Button("Don't allow") { dismiss() }
                .buttonStyle(.vessSecondary)
                .accessibilityIdentifier("consent.notNow")
        }
    }

    private var title: LocalizedStringResource {
        switch feature {
        case .coach: "Coach answers with AI."
        case .photo: "Meal, menu and receipt photos use AI."
        case .chef: "AI Chef writes recipes with AI."
        }
    }

    private var sent: Text {
        switch feature {
        case .coach:
            // Built from `CoachDisclosure`, which a test keeps equal to what is sent.
            Text("Your question, the conversation so far, and a summary made on this iPhone: \(CoachDisclosure.summary()). Nothing else from your log.")
        case .photo:
            Text("A photo of a meal, a menu or a grocery receipt, made smaller and without location or other details from the camera. The whole photo goes to the AI processor, and a receipt can show prices, the store, the date, and card or loyalty numbers. UMEVA asks it to return only food and drink items.")
        case .chef:
            Text("Your pantry list (names, and which to use soon), your choices for the recipe, your diet, the ingredients you don't eat, your allergies, and today's protein gap. Nothing else from your log. Nutrition is worked out on this iPhone, not by the AI.")
        }
    }

    /// Every word of a fact shows: a disclosure never truncates.
    private func fact(_ title: LocalizedStringResource, _ detail: Text) -> some View {
        VESSRow(title: Text(title), subtitle: detail, subtitleLineLimit: 40) { EmptyView() } trailing: { EmptyView() }
            .accessibilityElement(children: .combine)
    }
}

extension AIFeature: Identifiable {
    var id: Self { self }
}

extension View {
    /// Presents the consent sheet; `onAllow` runs after Allow, `onDismiss`
    /// once the sheet has gone (either way).
    func vessAIConsent(_ feature: AIFeature, isPresented: Binding<Bool>, onDismiss: (() -> Void)? = nil, onAllow: @escaping () -> Void) -> some View {
        sheet(isPresented: isPresented, onDismiss: onDismiss) {
            AIConsentSheet(feature: feature, onAllow: onAllow)
        }
    }
}

#Preview("Coach consent") {
    AIConsentSheet(feature: .coach, onAllow: {})
        .environment(AIConsentStore(defaults: UserDefaults(suiteName: "preview") ?? .standard))
        .environment(AccountStore(config: nil, transport: URLSessionTransport(), store: MemorySessionStore()))
        .preferredColorScheme(.dark)
}

import SwiftUI

/// 12: Coach. A calm chat about the user's own logs. The conversation stays
/// on this iPhone; each question goes to the server once, with a summary
/// (see "What Coach sees"), after a one-time consent and with an account.
struct CoachView: View {
    @Environment(LocalStore.self) private var store
    @Environment(AccountStore.self) private var account
    @Environment(PlanStore.self) private var planStore
    @State private var showPlus = false
    @Environment(AIConsentStore.self) private var consent
    @Environment(HealthDataStore.self) private var health
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @AppStorage(CoachSettings.shareCycleKey) private var shareCycle = false
    @AppStorage("coach.remaining") private var remaining = -1
    @AppStorage("coach.remainingDay") private var remainingDay = ""
    /// Moves the prompt chips on each time Coach opens.
    @AppStorage("coach.promptRotation") private var promptRotation = 0
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var draft = ""
    @State private var isSending = false
    @State private var failure: BackendError?
    @State private var pendingQuestion: String?
    @State private var showConsent = false
    @State private var showSettings = false
    @State private var showSignIn = false
    /// A chart in an answer that was tapped: its metric's screen.
    @State private var openChart: CoachChartRequest.Metric?
    @Environment(\.vessOpenAdd) private var openAdd
    @FocusState private var isComposerFocused: Bool

    private let calendar = Calendar.current
    /// The visible height of the conversation, for centring the empty state.
    @State private var emptyHeight: CGFloat = 0


    var body: some View {
        let messages = store.coachMessages

        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: VESSSpacing.xl) {
                    if showsEmptyState(messages) {
                        emptyState
                    } else {
                        Text(greeting)
                            .vessTextStyle(.bodyM)
                            .foregroundStyle(VESSColor.text)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    // Messages in a row from one sender sit close together.
                    ForEach(CoachMessageGroup.groups(messages, calendar: calendar)) { group in
                        messageGroup(group)
                    }

                    if isSending {
                        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
                            CoachLabel()
                            VESSChatBubble(side: .other) { CoachTypingIndicator() }
                        }
                        .transition(.opacity)
                        .accessibilityIdentifier("coach.thinking")
                    }

                    if let failure {
                        failureRow(failure)
                    }

                    Color.clear.frame(height: 1).id("bottom")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, VESSSpacing.screenInset)
                .padding(.top, VESSSpacing.md)
                .padding(.bottom, VESSSpacing.lg)
                // Empty: the state sits in the middle of the free space.
                .frame(minHeight: showsEmptyState(messages) ? emptyHeight : nil)
            }
            .onScrollGeometryChange(for: CGFloat.self) { $0.containerSize.height - $0.contentInsets.top - $0.contentInsets.bottom } action: { _, height in
                emptyHeight = max(0, height)
            }
            .scrollDismissesKeyboard(.interactively)
            // A tap in the conversation closes the keyboard too (links and
            // charts still open).
            .simultaneousGesture(TapGesture().onEnded {
                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            })
            .defaultScrollAnchor(.bottom)
            .onChange(of: messages.count) {
                // A new answer is read from its start; a question goes to the bottom.
                withAnimation(reduceMotion ? nil : VESSMotion.selection) {
                    if let last = messages.last, last.role == .assistant {
                        // The first answer of a turn: from its COACH label.
                        if let group = CoachMessageGroup.groups(messages, calendar: calendar).last, group.id == last.id {
                            proxy.scrollTo(group.scrollID, anchor: .top)
                        } else {
                            proxy.scrollTo(last.id, anchor: .top)
                        }
                    } else {
                        proxy.scrollTo("bottom", anchor: .bottom)
                    }
                }
            }
            .onChange(of: isSending) {
                withAnimation(reduceMotion ? nil : VESSMotion.selection) { proxy.scrollTo("bottom", anchor: .bottom) }
            }
            #if DEBUG
            // `-captureCoach`: a fixed conversation, never sent anywhere.
            .task {
                guard let state = CoachCaptureFixture.state, store.coachMessages.isEmpty else { return }
                for message in CoachCaptureFixture.messages(for: state, now: AppClock.now) { try? store.add(message) }
                switch state {
                case .chat: break
                case .typing: isSending = true
                case .error: failure = .offline
                }
                try? await Task.sleep(for: .seconds(1))
                let all = store.coachMessages
                if let index = CoachCaptureFixture.scrollIndex, all.indices.contains(index) {
                    proxy.scrollTo(all[index].id, anchor: .top)
                } else {
                    proxy.scrollTo("bottom", anchor: .bottom)
                }
            }
            #endif
        }
        // Messages fade out at the nav bar instead of running under COACH.
        .vessFadeUnderNavBar()
        .safeAreaInset(edge: .bottom, spacing: 0) { composer(isEmpty: messages.isEmpty) }
        .vessScreenBackground(.fuel, clipsUnderBar: false)
        .vessDetailTitle("Coach")
        .vessHidesTabBar()
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showSettings = true } label: {
                    Image(systemName: "gear")
                }
                .accessibilityLabel("Coach settings")
                .accessibilityIdentifier("coach.settings")
            }
        }
        .onAppear { promptRotation += 1 }
        // Dragging the chat closes the keyboard; there's no "Done" above it,
        // which would sit over the send button.
        .scrollDismissesKeyboard(.interactively)
        .sheet(isPresented: $showSettings) { CoachSettingsSheet() }
        .navigationDestination(item: $openChart) { metric in
            chartDetail(metric)
        }
        .sheet(isPresented: $showSignIn) { AISignInSheet() }
        // From the limit line in the footer or the failure row.
        .fullScreenCover(isPresented: $showPlus) { VESSPlusView() }
        .vessAIConsent(.coach, isPresented: $showConsent) {
            // A new question, or the Retry that asked for consent again.
            if let question = pendingQuestion { send(question) } else { request() }
        }
    }

    // MARK: Messages

    @ViewBuilder
    private func chartDetail(_ metric: CoachChartRequest.Metric) -> some View {
        switch metric {
        case .steps: StepsDetailView(day: AppClock.now)
        case .energy: EnergyDetailView()
        case .protein, .carbs, .fat, .fiber: MacrosDetailView()
        case .water, .caffeine: CaffeineView(day: AppClock.now)
        case .sleep: SleepView()
        case .weight, .bmi: BodyView()
        case .restingHeartRate, .hrv: HeartView()
        case .activeEnergy, .workouts: ActivityView()
        case .sugar: MacrosDetailView()
        case .stress: StressView()
        case .habits: HabitsView()
        case .supplements: SupplementsView()
        }
    }

    @ViewBuilder
    private func messageGroup(_ group: CoachMessageGroup) -> some View {
        let messages = VStack(alignment: .leading, spacing: VESSBubble.groupGap) {
            ForEach(group.messages) { message in
                bubble(message, isLastInGroup: message.id == group.messages.last?.id)
                    .id(message.id)
            }
        }
        VStack(alignment: .leading, spacing: VESSBubble.timeGap) {
            if group.role == .assistant {
                VStack(alignment: .leading, spacing: VESSSpacing.sm) {
                    CoachLabel()
                    messages
                }
            } else {
                messages
            }
            groupTime(group)
        }
        .id(group.scrollID)
        // A new turn fades in whole: label, bubbles and time.
        .transition(.opacity)
    }

    /// Under each group, on its side: when its last message was sent.
    private func groupTime(_ group: CoachMessageGroup) -> some View {
        let isUser = group.role == .user
        let time = VESSFormat.messageTime(group.messages[group.messages.count - 1].createdAt, now: AppClock.now, calendar: calendar)
        return Text(verbatim: time)
            .accessibilityLabel(Text("Sent \(time)"))
            .vessTextStyle(.caption)
            .foregroundStyle(VESSColor.tertiaryText)
            .monospacedDigit()
            .padding(.horizontal, VESSBubble.horizontalPadding)
            .padding(.trailing, isUser ? VESSBubble.userTrailingInset : 0)
            .frame(maxWidth: .infinity, alignment: isUser ? .trailing : .leading)
    }

    @ViewBuilder
    private func bubble(_ message: CoachMessage, isLastInGroup: Bool) -> some View {
        switch message.role {
        case .user:
            VESSChatBubble(side: .user, hasTail: isLastInGroup) {
                Text(verbatim: message.text)
                    .vessTextStyle(.bodyM)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("You: \(message.text)"))
        case .assistant:
            CoachAnswer(text: message.text) { metric in
                if metric == .water { openAdd(.drink) } else { openChart = metric }
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func failureRow(_ error: BackendError) -> some View {
        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            Text(error == .dailyLimit ? AILimitText.reached(.coach, plan: planStore, now: AppClock.now) : String(localized: error.message))
                .vessTextStyle(.bodyM)
                .foregroundStyle(VESSColor.warningText)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("coach.failure")
            switch error {
            case .offline, .upstream, .busy, .server, .invalidResponse, .badRequest, .slowDown:
                Button("Try again", action: retry)
                    .buttonStyle(.vessQuick)
                    // After slow_down, once the server's retry_after has passed.
                    .aiRetryCooldown(error)
                    .accessibilityIdentifier("coach.retry")
            case .notSignedIn:
                Button("Sign in") { showSignIn = true }
                    .buttonStyle(.vessQuick)
            case .dailyLimit:
                if AILimitText.offersPlus(planStore) {
                    Button("Get more with UMEVA+") { showPlus = true }
                        .buttonStyle(.vessQuick)
                        .accessibilityIdentifier("coach.getPlus")
                }
            case .notConfigured, .authRejected:
                EmptyView()
            }
        }
    }

    // MARK: Composer

    private func composer(isEmpty: Bool) -> some View {
        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
            // Three prompts from today, when empty and after each answer;
            // at accessibility sizes not while typing, so the chat stays visible.
            // Empty, the prompts sit in the centred empty state instead.
            if account.isSignedIn, !isSending, !showsEmptyState(store.coachMessages), isEmpty || store.coachMessages.last?.role == .assistant,
               !(dynamicTypeSize.isAccessibilitySize && isComposerFocused) {
                VESSBleedingRow {
                    HStack(spacing: VESSSpacing.xs) {
                        ForEach(CoachPrompts.today(store: store, health: health.state.snapshot, now: AppClock.now, calendar: calendar,
                                                   rotation: promptRotation + store.coachMessages.count / 2), id: \.self) { prompt in
                            Button(prompt) { ask(prompt) }
                                .buttonStyle(.vessQuick)
                        }
                    }
                }
                .transition(.opacity)
            }
            if account.isSignedIn {
                HStack(alignment: .bottom, spacing: VESSSpacing.sm) {
                    TextField("Ask Coach", text: $draft, prompt: Text("Ask Coach").foregroundStyle(VESSColor.tertiaryText), axis: .vertical)
                        .vessTextStyle(.bodyM)
                        .foregroundStyle(VESSColor.text)
                        .lineLimit(1...5)
                        .focused($isComposerFocused)
                        .submitLabel(.send)
                        // Multi-line fields don't submit: Return sends instead
                        // of starting a new line.
                        .onChange(of: draft) { _, text in
                            if text.count > InputLimits.coachQuestion {
                                draft = InputLimits.clamp(text, to: InputLimits.coachQuestion)
                                return
                            }
                            guard text.hasSuffix("\n") else { return }
                            draft = String(text.dropLast())
                            ask(draft)
                        }
                        .padding(.horizontal, VESSSpacing.md)
                        .padding(.vertical, VESSSpacing.sm)
                        .frame(minHeight: VESSHitTarget.control)
                        .accessibilityIdentifier("coach.input")
                    Button { ask(draft) } label: {
                        Image(systemName: "arrow.up")
                            .font(.body.weight(.semibold))
                            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                            .foregroundStyle(VESSColor.onAccent)
                            .frame(width: 36, height: 36)
                            .background(VESSColor.accentFill, in: Circle())
                            .frame(minWidth: VESSHitTarget.minimum, minHeight: VESSHitTarget.minimum)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(trimmed(draft).isEmpty || isSending)
                    .opacity(trimmed(draft).isEmpty || isSending ? 0.4 : 1)
                    .accessibilityLabel("Send")
                    .accessibilityIdentifier("coach.send")
                    .padding(.trailing, VESSSpacing.xxs)
                    .padding(.bottom, VESSSpacing.xxs)
                }
                .background(VESSColor.fill, in: RoundedRectangle(cornerRadius: VESSRadius.sheet, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: VESSRadius.sheet, style: .continuous).strokeBorder(VESSColor.divider))
            } else {
                Button("Sign in to ask Coach") { showSignIn = true }
                    .buttonStyle(.vessPrimary)
                    .accessibilityIdentifier("coach.signIn")
            }
            if !(dynamicTypeSize.isAccessibilitySize && isComposerFocused) { footer }
        }
        .padding(.horizontal, VESSSpacing.screenInset)
        .padding(.top, VESSSpacing.sm)
        .padding(.bottom, VESSSpacing.xs)
        .background(VESSColor.background.ignoresSafeArea(edges: .bottom))
        // The chat fades into the composer instead of meeting it at an edge.
        .background(alignment: .top) {
            LinearGradient(colors: [VESSColor.background.opacity(0), VESSColor.background], startPoint: .top, endPoint: .bottom)
                .frame(height: VESSSpacing.lg)
                .offset(y: -VESSSpacing.lg)
                .allowsHitTesting(false)
        }
    }

    private var footer: some View {
        VStack(spacing: VESSSpacing.xs) {
            Group {
                if let left = remainingToday, account.isSignedIn {
                    Text("^[\(left) question](inflect: true) left today · \(AIQuotaText.resets(after: AppClock.now)) Coach is an AI and can make mistakes. Check anything important.")
                } else {
                    Text("Coach is an AI and can make mistakes. Check anything important.")
                }
            }
            .vessTextStyle(.caption)
            .foregroundStyle(VESSColor.tertiaryText)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier("coach.footer")
            // None left on the free plan: the way to more, unless the
            // failure row above already offers it.
            if remainingToday == 0, account.isSignedIn, failure != .dailyLimit, AILimitText.offersPlus(planStore) {
                Button("Get more with UMEVA+") { showPlus = true }
                    .buttonStyle(.vessQuick)
                    .accessibilityIdentifier("coach.footer.getPlus")
            }
        }
    }

    // MARK: Sending

    /// No conversation yet: the centred empty state.
    private func showsEmptyState(_ messages: [CoachMessage]) -> Bool {
        messages.isEmpty && !isSending && failure == nil
    }

    /// The monogram, the greeting, what Coach can do, and today's prompts.
    private var emptyState: some View {
        VStack(spacing: VESSSpacing.md) {
            UMEVAMonogram(size: VESSSize.emptyStateMark)
                .foregroundStyle(VESSColor.secondaryText)
                .accessibilityHidden(true)
            VStack(spacing: VESSSpacing.xs) {
                Text(greeting)
                    .vessTextStyle(.bodyMStrong)
                    .foregroundStyle(VESSColor.text)
                Text("Ask about your food, sleep, steps or recovery.")
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            if account.isSignedIn {
                VESSChipFlow(centersRows: true) {
                    ForEach(CoachPrompts.today(store: store, health: health.state.snapshot, now: AppClock.now, calendar: calendar,
                                               rotation: promptRotation), id: \.self) { prompt in
                        Button(prompt) { ask(prompt) }
                            .buttonStyle(.vessQuick)
                    }
                }
                .padding(.top, VESSSpacing.xs)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier("coach.empty")
    }

    private var greeting: String {
        let hello = Greeting.text(for: AppClock.now, name: store.profile?.name ?? "", calendar: calendar)
        return String(localized: "\(hello). What's on your mind?")
    }

    /// From the last answer, while it's still the same (UTC) day on the server.
    private var remainingToday: Int? {
        remaining >= 0 && remainingDay == Self.serverDay(AppClock.now) ? remaining : nil
    }

    private func trimmed(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Asks for consent first, once; then sends.
    private func ask(_ text: String) {
        let question = InputLimits.clamp(trimmed(text), to: InputLimits.coachQuestion)
        guard !question.isEmpty, !isSending else { return }
        guard consent.isGranted(.coach) else {
            pendingQuestion = question
            showConsent = true
            return
        }
        send(question)
    }

    private func send(_ question: String) {
        pendingQuestion = nil
        draft = ""
        isComposerFocused = false
        let message = CoachMessage(id: UUID(), role: .user, text: question, createdAt: AppClock.now)
        do {
            try store.add(message)
        } catch {
            failure = .invalidResponse
            return
        }
        request()
    }

    /// Sends the conversation as it is (ending with the last question).
    private func retry() {
        request()
    }

    private func request() {
        // Every send, Retry included: consent revoked in Privacy since the
        // last answer stops it here.
        guard consent.isGranted(.coach) else {
            showConsent = true
            return
        }
        guard let context = CoachContextAssembler.context(
            store: store, health: health.state.snapshot, shareCycle: shareCycle, now: AppClock.now, calendar: calendar
        ) else { return }
        let body = CoachRequest.body(history: store.coachMessages, context: context, locale: CoachRequest.locale)
        failure = nil
        isSending = true
        Task {
            do {
                let reply: CoachReply = try await account.callFunction("coach", json: body)
                // The answer fades in (at once with Reduce Motion).
                try withAnimation(reduceMotion ? nil : .easeOut(duration: 0.35)) {
                    try store.add(CoachMessage(id: UUID(), role: .assistant, text: reply.reply, createdAt: AppClock.now))
                }
                if let left = reply.remaining { setRemaining(left) }
            } catch {
                let backend = BackendError.from(error)
                if backend == .dailyLimit { setRemaining(0) }
                failure = backend
            }
            isSending = false
        }
    }

    private func setRemaining(_ value: Int) {
        remaining = value
        remainingDay = Self.serverDay(AppClock.now)
    }

    /// The server counts uses per UTC day.
    static func serverDay(_ date: Date) -> String {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        let parts = utc.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}

/// An answer in blocks: paragraphs with bold and italic, lists with a
/// hanging bullet. Raw Markdown markers never show. Text sits in Coach's
/// bubbles; a chart or a today card sits between them at full width, never
/// inside a bubble.
struct CoachAnswer: View {
    let text: String
    var onOpenChart: (CoachChartRequest.Metric) -> Void = { _ in }

    @Environment(LocalStore.self) private var store
    @Environment(HealthDataStore.self) private var health

    /// A run of text blocks (one bubble), or a chart.
    private enum Segment {
        case text([CoachReplyFormat.Block])
        case chart(CoachChartRequest)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: VESSBubble.groupGap) {
            ForEach(Array(segments.enumerated()), id: \.offset) { offset, segment in
                switch segment {
                case .text(let blocks):
                    VESSChatBubble(side: .other) {
                        VStack(alignment: .leading, spacing: VESSSpacing.sm) {
                            ForEach(Array(blocks.enumerated()), id: \.offset) { index, block in
                                textBlock(block, namesSender: offset == 0 && index == 0)
                            }
                        }
                    }
                case .chart(let request):
                    // Drawn from this iPhone's data, never from the answer's numbers.
                    if request.isToday {
                        CoachTodayCard(metric: request.metric) { onOpenChart(request.metric) }
                    } else {
                        let series = CoachChartSeries.make(request, store: store, health: health.state.snapshot, now: AppClock.now, calendar: .current)
                        CoachChartCard(series: series) { onOpenChart(request.metric) }
                    }
                }
            }
        }
        .textSelection(.enabled)
    }

    private var segments: [Segment] {
        var segments: [Segment] = []
        var run: [CoachReplyFormat.Block] = []
        for block in CoachReplyFormat.blocks(text) {
            if case .chart(let request) = block {
                if !run.isEmpty { segments.append(.text(run)) }
                run = []
                segments.append(.chart(request))
            } else {
                run.append(block)
            }
        }
        if !run.isEmpty { segments.append(.text(run)) }
        return segments
    }

    /// The text, read as "Coach: …" when it opens the answer, the way the
    /// user's bubbles read "You: …".
    private func sentence(_ text: AttributedString, namesSender: Bool) -> Text {
        namesSender ? Text(text).accessibilityLabel(Text("Coach: \(text)")) : Text(text)
    }

    @ViewBuilder
    private func textBlock(_ block: CoachReplyFormat.Block, namesSender: Bool) -> some View {
        switch block {
        case .paragraph(let paragraph):
            styled(sentence(paragraph, namesSender: namesSender))
        case .list(let items):
            VStack(alignment: .leading, spacing: VESSSpacing.xs) {
                ForEach(items.indices, id: \.self) { index in
                    HStack(alignment: .firstTextBaseline, spacing: VESSSpacing.xs) {
                        Text(verbatim: "•").foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                        styled(sentence(items[index], namesSender: namesSender && index == 0))
                    }
                }
            }
        case .chart:
            EmptyView()
        }
    }

    /// The bubble's foreground, not `text`: Coach's bubble is light in Dark.
    private func styled(_ text: Text) -> some View {
        text
            .vessTextStyle(.bodyM)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Messages in a row from one sender, close in time: one turn, drawn
/// close together under one time.
nonisolated struct CoachMessageGroup: Identifiable, Equatable, Sendable {
    let role: CoachMessage.Role
    var messages: [CoachMessage]

    /// A longer pause from the same sender starts a new group, so a group's
    /// time never stands for messages sent much earlier.
    static let maxGap: TimeInterval = 10 * 60

    var id: UUID { messages[0].id }
    /// The whole group, label included, for `scrollTo` (its first message
    /// keeps its own id).
    var scrollID: String { "group-\(id.uuidString)" }

    /// Never empty: a group starts with a message. A new group starts at a
    /// change of sender, after more than `maxGap`, or on a new day.
    static func groups(_ messages: [CoachMessage], calendar: Calendar = .current) -> [CoachMessageGroup] {
        var groups: [CoachMessageGroup] = []
        for message in messages {
            if let last = groups.last?.messages.last, last.role == message.role,
               message.createdAt.timeIntervalSince(last.createdAt) <= maxGap,
               calendar.isDate(message.createdAt, inSameDayAs: last.createdAt) {
                groups[groups.count - 1].messages.append(message)
            } else {
                groups.append(CoachMessageGroup(role: message.role, messages: [message]))
            }
        }
        return groups
    }
}

/// Three dots while Coach is answering; still with Reduce Motion.
struct CoachTypingIndicator: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: VESSSpacing.xxs + 2) {
            ForEach(0..<3, id: \.self) { index in
                Circle()
                    .fill(VESSColor.tertiaryText)
                    .frame(width: 7, height: 7)
                    .phaseAnimator(reduceMotion ? [1.0] : [0.3, 1.0]) { dot, opacity in
                        dot.opacity(opacity)
                    } animation: { _ in .easeInOut(duration: 0.5).delay(Double(index) * 0.15) }
            }
        }
        .frame(minHeight: VESSHitTarget.minimum / 2)
        .accessibilityElement()
        .accessibilityLabel("Coach is answering")
    }
}

/// Three questions for today: "What can I cook tonight?" first while
/// dinner isn't logged after 15:00, then questions about the metrics that
/// have data today, rotating each time Coach opens and after each answer.
enum CoachPrompts {
    /// A metric with data today and its question.
    nonisolated struct Candidate: Equatable, Sendable {
        let metric: CoachChartRequest.Metric
        let question: String
    }

    @MainActor
    static func today(store: LocalStore, health: HealthSnapshot?, now: Date, calendar: Calendar, rotation: Int) -> [String] {
        let hour = calendar.component(.hour, from: now)
        let entries = store.foodEntries(on: now, calendar: calendar)
        let drinks = store.hydrationLogs(on: now, calendar: calendar)
        let food = entries.map(\.nutrition).total
        var has: Set<CoachChartRequest.Metric> = []
        if !entries.isEmpty { has.formUnion([.energy, .protein, .carbs]) }
        if food.fiberGrams != nil { has.insert(.fiber) }
        if !drinks.isEmpty { has.insert(.water) }
        if CaffeineModel.total(drinks, on: now, calendar: calendar) >= 1 { has.insert(.caffeine) }
        if !store.habits.isEmpty { has.insert(.habits) }
        if !store.supplements.isEmpty { has.insert(.supplements) }
        if let health {
            if health.steps > 0 { has.insert(.steps) }
            if (health.activeEnergyKilocalories ?? 0) > 0 { has.insert(.activeEnergy) }
            let nights = SleepRules.nights(health.sleep, calendar: calendar)
            if SleepRules.lastNight(nights, now: now, calendar: calendar) != nil { has.insert(.sleep) }
            if HeartRules.value(on: now, health.restingHeartRate, calendar: calendar) != nil { has.insert(.restingHeartRate) }
            if HeartRules.value(on: now, StressRules.overnightHRV(health.heartRateVariability, calendar: calendar), calendar: calendar) != nil {
                has.formUnion([.hrv, .stress])
            }
            if health.latestWeight.map({ calendar.isDate($0.measuredAt, inSameDayAs: now) }) == true { has.insert(.weight) }
        }
        if (store.workouts + (health?.workouts ?? [])).contains(where: { $0.completedAt.map { calendar.isDate($0, inSameDayAs: now) } == true }) {
            has.insert(.workouts)
        }
        let first = hour >= 15 && entries.entries(for: .dinner).isEmpty ? [String(localized: "What can I cook tonight?")] : []
        return pick(first: first, candidates: candidates.filter { has.contains($0.metric) }, rotation: rotation)
    }

    /// `first`, then candidates from `rotation` on (wrapping), three in all;
    /// general questions fill in when there are fewer.
    nonisolated static func pick(first: [String], candidates: [Candidate], rotation: Int, count: Int = 3) -> [String] {
        var prompts = first
        if !candidates.isEmpty {
            let start = ((rotation % candidates.count) + candidates.count) % candidates.count
            for offset in 0..<candidates.count where prompts.count < count {
                let question = candidates[(start + offset) % candidates.count].question
                if !prompts.contains(question) { prompts.append(question) }
            }
        }
        for fallback in [String(localized: "How's my protein this week?"), String(localized: "What can I cook tonight?"), String(localized: "How's my water today?")]
        where prompts.count < count && !prompts.contains(fallback) {
            prompts.append(fallback)
        }
        return Array(prompts.prefix(count))
    }

    /// One question per metric, in the order they rotate.
    nonisolated static var candidates: [Candidate] {
        [
            .init(metric: .sleep, question: String(localized: "How did I sleep?")),
            .init(metric: .protein, question: String(localized: "How's my protein this week?")),
            .init(metric: .steps, question: String(localized: "How many steps did I do this week?")),
            .init(metric: .water, question: String(localized: "How's my water today?")),
            .init(metric: .caffeine, question: String(localized: "How much caffeine have I had today?")),
            .init(metric: .restingHeartRate, question: String(localized: "How's my resting heart rate?")),
            .init(metric: .energy, question: String(localized: "How's my energy this week?")),
            .init(metric: .stress, question: String(localized: "How was my stress today?")),
            .init(metric: .habits, question: String(localized: "How are my habits going?")),
            .init(metric: .fiber, question: String(localized: "Am I getting enough fibre?")),
            .init(metric: .activeEnergy, question: String(localized: "How active was I this week?")),
            .init(metric: .hrv, question: String(localized: "What does my HRV say?")),
            .init(metric: .carbs, question: String(localized: "How are my carbs today?")),
            .init(metric: .workouts, question: String(localized: "How were my workouts this week?")),
            .init(metric: .weight, question: String(localized: "How's my weight trending?")),
            .init(metric: .supplements, question: String(localized: "Did I take my supplements?")),
        ]
    }
}

/// "∿ COACH" above an answer.
private struct CoachLabel: View {
    var body: some View {
        Label {
            Text("Coach")
        } icon: {
            Image(systemName: "waveform.path.ecg")
        }
        .vessTextStyle(.labelCaps)
        .foregroundStyle(VESSColor.secondaryText)
        .accessibilityHidden(true)
    }
}

enum CoachSettings {
    static let shareCycleKey = "coach.shareCycle"
}

/// What Coach sees, sharing cycle data, and Clear conversation.
struct CoachSettingsSheet: View {
    @Environment(LocalStore.self) private var store
    @Environment(HealthDataStore.self) private var health
    @Environment(\.vessHaptics) private var haptics
    @Environment(\.dismiss) private var dismiss

    @AppStorage(CoachSettings.shareCycleKey) private var shareCycle = false
    @State private var confirmClear = false
    @State private var showError = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: VESSSpacing.xl) {
                    VESSRowGroup {
                        NavigationLink {
                            CoachContextView(shareCycle: shareCycle)
                                .vessSheetPush("What Coach sees", onClose: { dismiss() })
                                .vessRowStyle(.hairline)
                        } label: {
                            VESSListRow(systemImage: "eye", title: Text("What Coach sees"), subtitle: Text("The summary sent with each question"))
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("coach.whatCoachSees")
                        if store.profile?.isCycleTrackingOn == true {
                            ProfileToggleRow(
                                title: Text("Share cycle with Coach"),
                                subtitle: Text("Cycle day and the next estimated window. Off unless you turn it on."),
                                isOn: $shareCycle
                            )
                            .accessibilityIdentifier("coach.shareCycle")
                        }
                    }
                    // Card rows on the sheet's card surface.
                    .vessRowStyle(.cards, onCardSurface: true)

                    Text("Questions go to \(AIProcessor.displayName) through UMEVA's server. UMEVA doesn't store them. \(AIProcessor.company) processes them under its API terms. The conversation is kept only on this iPhone.")
                        .vessTextStyle(.caption)
                        .foregroundStyle(VESSColor.tertiaryText)
                        .fixedSize(horizontal: false, vertical: true)

                    Button("Clear conversation", role: .destructive) { confirmClear = true }
                        .buttonStyle(.vessSecondary)
                        .foregroundStyle(VESSColor.criticalText)
                        .disabled(store.coachMessages.isEmpty)
                        .accessibilityIdentifier("coach.clear")
                        .confirmationDialog("Clear the conversation?", isPresented: $confirmClear, titleVisibility: .visible) {
                            Button("Clear conversation", role: .destructive, action: clear)
                        } message: {
                            Text("Every message is removed from this iPhone.")
                        }
                }
                .padding(VESSSpacing.screenInset)
            }
            .background(VESSColor.card)
            .vessSheetHeader("Coach", leading: .close { dismiss() })
            .vessErrorAlert(isPresented: $showError)
        }
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(VESSRadius.sheet)
    }

    private func clear() {
        do {
            try store.deleteCoachMessages()
            haptics.play(.warning)
        } catch {
            showError = true
        }
    }
}

/// Exactly the JSON sent with the next question, indented.
struct CoachContextView: View {
    let shareCycle: Bool

    @Environment(LocalStore.self) private var store
    @Environment(HealthDataStore.self) private var health

    var body: some View {
        let context = CoachContextAssembler.context(store: store, health: health.state.snapshot, shareCycle: shareCycle, now: AppClock.now, calendar: .current)
        ScrollView {
            VStack(alignment: .leading, spacing: VESSSpacing.lg) {
                Text("This summary goes with each question, and nothing else from your log. Numbers are rounded; there are no IDs.")
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                Text(verbatim: context.map(CoachContextBuilder.readableJSON) ?? "{}")
                    .font(.system(.footnote, design: .monospaced))
                    .foregroundStyle(VESSColor.text)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(VESSSpacing.md)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(VESSColor.fill, in: RoundedRectangle(cornerRadius: VESSRadius.control, style: .continuous))
                    .accessibilityIdentifier("coach.contextJSON")
            }
            .padding(VESSSpacing.screenInset)
        }
        .background(VESSColor.card)
        .vessDetailTitle("What Coach sees")
    }
}

/// Coach and photos ask for an account in place; closes once signed in.
struct AISignInSheet: View {
    var title: LocalizedStringResource = "An account for AI features."
    var text: LocalizedStringResource = "Only for Coach, photo estimates and AI Chef. Your log stays on this iPhone."
    @Environment(AccountStore.self) private var account
    @Environment(\.dismiss) private var dismiss
    @State private var contentHeight: CGFloat = 0

    var body: some View {
        // A floating sheet: large leading title, one line, ✕, the form. The
        // stack only hosts the keyboard's Done button; its bar is hidden.
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: VESSSpacing.xl) {
                    // A visible way out besides the swipe: this sheet also
                    // opens before a purchase and in onboarding.
                    HStack(alignment: .top, spacing: VESSSpacing.sm) {
                        VESSFloatingSheetHeader(title: title, message: text)
                        VESSSheetCloseButton { dismiss() }
                            .accessibilityIdentifier("signIn.close")
                    }
                    AccountSignInForm()
                }
                .padding(.horizontal, VESSSpacing.screenInset)
                .padding(.top, VESSSpacing.xxl)
                .padding(.bottom, VESSSpacing.md)
                .vessMeasuresFloatingSheet($contentHeight)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .vessFloatingSheetBackground()
            .toolbar(.hidden, for: .navigationBar)
            .vessKeyboardDoneButton()
            .onChange(of: account.isSignedIn) { _, signedIn in if signedIn { dismiss() } }
        }
        .vessFloatingSheet("signin", contentHeight: contentHeight)
    }
}

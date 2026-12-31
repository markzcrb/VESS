import SwiftUI
import UIKit

/// Pantry › Scan receipt after the camera (`vessReceiptScan`): sends the
/// photo once (after AI consent, as for photo estimates; it uses one of
/// them), then the food items found to check. Nothing goes into the pantry
/// until "Add N items". The sheet takes the photo out of its hand-over
/// when it sends it, so neither the flow nor the sheet keeps the bytes
/// while the review is open; the request lets go of them once it's done.
/// Opened without a photo when no estimates are left today.
struct ReceiptScanSheet: View {
    /// What the sheet opens with.
    enum Start {
        /// Taken or picked: sent straight away.
        case photo(ReceiptPhoto)
        /// The picked photo couldn't be read.
        case unreadablePhoto
        /// No estimates left today: the reset time and UMEVA+.
        case outOfEstimates
    }

    let start: Start

    @Environment(AccountStore.self) private var account
    @Environment(AIConsentStore.self) private var consent
    @Environment(PlanStore.self) private var planStore
    @Environment(LocalStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.vessHaptics) private var haptics

    /// Shared with photo and menu estimates: receipts use the same daily limit.
    @AppStorage("photo.remaining") private var remaining = -1
    @AppStorage("photo.remainingDay") private var remainingDay = ""

    private enum Phase: Equatable {
        case outOfEstimates
        case reading
        case review
        case empty
        case failed(BackendError)
    }

    @State private var phase: Phase
    @State private var drafts: [ReceiptItemDraft] = []
    @State private var pendingPhoto: Data?
    @State private var showCamera = false
    /// What the camera gave back, used once the camera has gone.
    @State private var retaken: Start?
    @State private var showConsent = false
    @State private var showSignIn = false
    @State private var showPlus = false
    @State private var showError = false
    /// Set by the first Add, so a quick second tap can't add twice.
    @State private var isSaved = false
    /// The request in flight; cancelled when the sheet goes away.
    @State private var sendTask: Task<Void, Never>?

    init(start: Start) {
        self.start = start
        switch start {
        case .photo: _phase = State(initialValue: .reading)
        case .unreadablePhoto: _phase = State(initialValue: .failed(.badRequest("bad_image")))
        case .outOfEstimates: _phase = State(initialValue: .outOfEstimates)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: VESSSpacing.xl) {
                    HStack {
                        Text("Scan receipt")
                            .vessTextStyle(.titleL)
                            .foregroundStyle(VESSColor.text)
                            .accessibilityAddTraits(.isHeader)
                        Spacer()
                        VESSSheetCloseButton { dismiss() }
                    }
                    content
                }
                .padding(.horizontal, VESSSpacing.screenInset)
                .padding(.top, VESSSpacing.md)
                .padding(.bottom, VESSSpacing.xl)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(VESSColor.card)
            .vessBottomAction {
                if phase == .review {
                    Button("Add \(includedItems.count) items", action: add)
                        .buttonStyle(.vessPrimary)
                        .disabled(includedItems.isEmpty || isSaved)
                        .accessibilityIdentifier("receipt.add")
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .vessKeyboardDoneButton()
        }
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(VESSRadius.sheet)
        .sheet(isPresented: $showSignIn) { AISignInSheet() }
        // After UMEVA+ (or just closing it) the cached count may be stale:
        // drop it and ask the server again, so "out of estimates" clears.
        .fullScreenCover(isPresented: $showPlus, onDismiss: {
            remaining = -1
            Task { await loadRemaining() }
        }) { VESSPlusView() }
        // Try another photo: the camera again, over the sheet.
        // The photo is used once the camera has gone, so the consent (if
        // it's still needed) can show.
        .fullScreenCover(isPresented: $showCamera, onDismiss: {
            let result = retaken
            retaken = nil
            switch result {
            case .photo(let photo): if let data = photo.take() { use(data) }
            // Not silent: the generic "Something went wrong" message.
            case .unreadablePhoto: phase = .failed(.badRequest("bad_image"))
            case .outOfEstimates, nil: break
            }
        }) {
            ReceiptCameraView(quota: ReceiptQuota.line(remainingToday)) { data in
                retaken = data.map { .photo(ReceiptPhoto($0)) } ?? .unreadablePhoto
                showCamera = false
            }
        }
        .vessAIConsent(.photo, isPresented: $showConsent) {
            if let pendingPhoto { send(pendingPhoto) }
        }
        .onChange(of: showConsent) { _, isShown in
            // "Don't allow": nothing is sent, and the photo is dropped.
            if !isShown, !consent.isGranted(.photo) { pendingPhoto = nil }
        }
        .task {
            // Taken out once: the sheet can appear again after the camera
            // covered it for another photo, and nothing is sent twice.
            if case .photo(let photo) = start, let data = photo.take() { use(data) }
        }
        .onDisappear { sendTask?.cancel() }
        .vessErrorAlert(isPresented: $showError, retry: add)
        .task { await loadRemaining() }
        // A purchase sync that lands after UMEVA+ closed clears the cached
        // count; ask again with the new limit.
        .onChange(of: planStore.knownLimit(.photo)) { Task { await loadRemaining() } }
    }

    @ViewBuilder
    private var content: some View {
        if !account.isSignedIn {
            signedOut
        } else {
            switch phase {
            case .outOfEstimates:
                if isOutOfEstimates {
                    outOfEstimates
                } else {
                    // UMEVA+ (or a new day) brought estimates back.
                    Button("Take photo", action: openCamera)
                        .buttonStyle(.vessPrimary)
                        .accessibilityIdentifier("receipt.camera")
                }
            case .reading: reading
            case .review: review
            case .empty: emptyResult
            case .failed(let error): failed(error)
            }
        }
    }

    // MARK: States

    private var signedOut: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.lg) {
            Text("Scanning a receipt needs an account. Your pantry stays on this iPhone.")
                .vessTextStyle(.bodyM)
                .foregroundStyle(VESSColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            Button("Sign in") { showSignIn = true }
                .buttonStyle(.vessPrimary)
                .accessibilityIdentifier("receipt.signIn")
        }
    }

    /// As the photo viewfinder when the limit is reached: the reset time,
    /// and on the free plan the way to more.
    private var outOfEstimates: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.md) {
            Text("No estimates left today · \(AIQuotaText.resetsShort(after: AppClock.now))")
                .vessTextStyle(.bodyM)
                .foregroundStyle(VESSColor.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("receipt.outOfEstimates")
            if AILimitText.offersPlus(planStore) {
                Button("Get more with UMEVA+") { showPlus = true }
                    .buttonStyle(.vessPrimary)
                    .accessibilityIdentifier("receipt.outOfEstimates.getPlus")
            }
        }
    }

    private var reading: some View {
        HStack(spacing: VESSSpacing.sm) {
            ProgressView()
            Text("Reading the receipt…")
                .vessTextStyle(.bodyM)
                .foregroundStyle(VESSColor.secondaryText)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("receipt.reading")
    }

    private var review: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.md) {
            Text("Check the items. Only the ones ticked are added.")
                .vessTextStyle(.bodyM)
                .foregroundStyle(VESSColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: VESSRowCard.gap) {
                ForEach($drafts) { $draft in
                    ReceiptDraftRow(draft: $draft, index: drafts.firstIndex { $0.id == draft.id } ?? 0) {
                        drafts.removeAll { $0.id == draft.id }
                        if drafts.isEmpty { phase = .empty }
                    }
                }
            }
            .vessInputGlassContainer()
        }
        .vessRowStyle(.cards, onCardSurface: true)
    }

    private var emptyResult: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.lg) {
            Text("No food items found on this receipt.")
                .vessTextStyle(.bodyM)
                .foregroundStyle(VESSColor.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("receipt.empty")
            Button("Try another photo", action: retake)
                .buttonStyle(.vessPrimary)
        }
    }

    private func failed(_ error: BackendError) -> some View {
        VStack(alignment: .leading, spacing: VESSSpacing.lg) {
            Text(error == .dailyLimit ? AILimitText.reached(.photo, plan: planStore, now: AppClock.now) : String(localized: error.message))
                .vessTextStyle(.bodyM)
                .foregroundStyle(VESSColor.warningText)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("receipt.failure")
            if error == .notSignedIn {
                Button("Sign in") { showSignIn = true }
                    .buttonStyle(.vessPrimary)
            } else if error == .dailyLimit {
                if AILimitText.offersPlus(planStore) {
                    Button("Get more with UMEVA+") { showPlus = true }
                        .buttonStyle(.vessPrimary)
                }
            } else if error != .notConfigured {
                // The photo is already gone; a new one is taken for a retry.
                Button("Try another photo", action: retake)
                    .buttonStyle(.vessPrimary)
                    .aiRetryCooldown(error)
                    .accessibilityIdentifier("receipt.retry")
            }
        }
    }

    // MARK: Quota

    private var remainingToday: Int? { ReceiptQuota.remainingToday(remaining, day: remainingDay) }

    private var isOutOfEstimates: Bool { remainingToday == 0 }

    private func setRemaining(_ value: Int) {
        remaining = value
        remainingDay = CoachView.serverDay(AppClock.now)
    }

    private func loadRemaining() async {
        guard account.isSignedIn, remainingToday == nil else { return }
        if let left = await ReceiptQuota.load(account: account, planStore: planStore) { setRemaining(left) }
    }

    // MARK: Actions

    /// Another photo: the camera, unless today's estimates ran out meanwhile.
    private func retake() {
        if isOutOfEstimates { phase = .outOfEstimates } else { openCamera() }
    }

    private func openCamera() {
        retaken = nil
        showCamera = true
    }

    /// Asks for consent once; then sends.
    private func use(_ data: Data) {
        guard consent.isGranted(.photo) else {
            pendingPhoto = data
            showConsent = true
            return
        }
        send(data)
    }

    private func send(_ photo: Data) {
        pendingPhoto = nil
        phase = .reading
        sendTask?.cancel()
        sendTask = Task {
            do {
                let response = try await ReceiptScanClient.scan(photo, account: account)
                guard !Task.isCancelled else { return }
                if let left = response.remaining { setRemaining(left) }
                drafts = ReceiptScanRules.rows(from: response)
                phase = drafts.isEmpty ? .empty : .review
            } catch {
                guard !Task.isCancelled else { return }
                let backend = BackendError.from(error)
                if backend == .dailyLimit { setRemaining(0) }
                phase = .failed(backend)
            }
            // `photo` goes out of scope here: nothing is kept.
        }
    }

    private var includedItems: [InventoryItem] {
        let now = AppClock.now
        return drafts.compactMap { $0.inventoryItem(now: now) }
    }

    private func add() {
        let items = includedItems
        guard !isSaved, !items.isEmpty else { return }
        isSaved = true
        do {
            for item in items { try store.save(item) }
            haptics.play(.success)
            dismiss()
        } catch {
            isSaved = false
            showError = true
        }
    }
}

/// The photo estimates' daily count, shared by the flow, its camera and
/// the sheet (receipts use the same limit as meal and menu photos).
enum ReceiptQuota {
    /// The cached count when it's today's (server day), else `nil`.
    static func remainingToday(_ remaining: Int, day: String) -> Int? {
        remaining >= 0 && day == CoachView.serverDay(AppClock.now) ? remaining : nil
    }

    /// "Uses 1 photo estimate · 9 left today · resets 1:00".
    static func line(_ remainingToday: Int?) -> String {
        let left = remainingToday.map { String(localized: "\($0) left today") }
        let parts = [String(localized: "Uses 1 photo estimate")] + [left].compactMap { $0 } + [AIQuotaText.resetsShort(after: AppClock.now)]
        return parts.joined(separator: " · ")
    }

    /// Asks the server; `nil` when it can't say, or the plan changed
    /// meanwhile (a reload on the plan's change has the right count).
    static func load(account: AccountStore, planStore: PlanStore) async -> Int? {
        let limit = await planStore.limit(.photo)
        guard let left = try? await account.remainingToday(kind: "photo", limit: limit) else { return nil }
        guard planStore.knownLimit(.photo) == limit else { return nil }
        return left
    }
}

extension View {
    /// Pantry › Scan receipt (Wave 8): the checks first, then the camera
    /// straight away. Signed out: sign in. Out of estimates today: the
    /// sheet with the reset time and UMEVA+, no camera. No photo consent
    /// yet: the consent. Then the full-screen camera; its photo opens the
    /// sheet, which sends it and shows the review. `isChecking` is on while
    /// the checks wait for the server; taps meanwhile are ignored.
    func vessReceiptScan(isPresented: Binding<Bool>, isChecking: Binding<Bool>) -> some View {
        modifier(ReceiptScanFlow(isPresented: isPresented, isChecking: isChecking))
    }
}

private struct ReceiptScanFlow: ViewModifier {
    @Binding var isPresented: Bool
    @Binding var isChecking: Bool

    @Environment(AccountStore.self) private var account
    @Environment(AIConsentStore.self) private var consent
    @Environment(PlanStore.self) private var planStore

    @AppStorage("photo.remaining") private var remaining = -1
    @AppStorage("photo.remainingDay") private var remainingDay = ""

    /// The sheet, with what it opens with.
    private struct Request: Identifiable {
        let id = UUID()
        let start: ReceiptScanSheet.Start
    }

    @State private var showSignIn = false
    @State private var showConsent = false
    @State private var showCamera = false
    @State private var request: Request?
    /// What the camera gave back, for the sheet once the camera has gone.
    @State private var taken: ReceiptScanSheet.Start?

    /// How long the tap waits for an unknown count before opening the
    /// camera anyway (the server still says no when none are left).
    private static let quotaWait: Duration = .seconds(2)

    private var remainingToday: Int? { ReceiptQuota.remainingToday(remaining, day: remainingDay) }

    func body(content: Content) -> some View {
        content
            .onChange(of: isPresented) { _, shown in
                guard shown else { return }
                isPresented = false
                Task { await begin() }
            }
            // Signed in: on to the next check. Closed without: nothing.
            .sheet(isPresented: $showSignIn, onDismiss: {
                if account.isSignedIn { Task { await begin() } }
            }) { AISignInSheet() }
            // Allowed: the camera, once the consent has gone. "Don't allow": nothing.
            .vessAIConsent(.photo, isPresented: $showConsent, onDismiss: {
                if consent.isGranted(.photo) { openCamera() }
            }, onAllow: {})
            .fullScreenCover(isPresented: $showCamera, onDismiss: {
                if let taken { request = Request(start: taken) }
                taken = nil
            }) {
                ReceiptCameraView(quota: ReceiptQuota.line(remainingToday)) { data in
                    taken = data.map { .photo(ReceiptPhoto($0)) } ?? .unreadablePhoto
                    showCamera = false
                }
                // The count, if it wasn't in before the camera opened.
                .task { await loadRemaining() }
            }
            .sheet(item: $request) { ReceiptScanSheet(start: $0.start) }
    }

    /// The checks in order: account, today's estimates, consent.
    private func begin() async {
        guard !isChecking else { return }
        isChecking = true
        defer { isChecking = false }
        guard account.isSignedIn else { showSignIn = true; return }
        if remainingToday == nil { await loadRemaining(within: Self.quotaWait) }
        if remainingToday == 0 {
            request = Request(start: .outOfEstimates)
            return
        }
        guard consent.isGranted(.photo) else { showConsent = true; return }
        openCamera()
    }

    private func openCamera() {
        #if DEBUG
        // `-captureReceiptReview` (with `-aiMock -aiConsentGranted`): a
        // blank stand-in photo instead of the camera, so the mock's
        // receipt shows in review. DEBUG only.
        if ProcessInfo.processInfo.arguments.contains("-captureReceiptReview") {
            let image = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8)).image { context in
                UIColor.white.setFill()
                context.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
            }
            if let data = image.jpegData(compressionQuality: 0.8) { request = Request(start: .photo(ReceiptPhoto(data))) }
            return
        }
        #endif
        taken = nil
        showCamera = true
    }

    /// Waits for the count at most `limit`: whichever comes first, the
    /// answer or the time. A slower answer still lands later (the camera's
    /// line shows it).
    private func loadRemaining(within limit: Duration) async {
        let gate = ResumeOnce()
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            gate.continuation = continuation
            Task {
                await loadRemaining()
                gate.resume()
            }
            Task {
                try? await Task.sleep(for: limit)
                gate.resume()
            }
        }
    }

    private func loadRemaining() async {
        guard account.isSignedIn, remainingToday == nil else { return }
        guard let left = await ReceiptQuota.load(account: account, planStore: planStore) else { return }
        remaining = left
        remainingDay = CoachView.serverDay(AppClock.now)
    }
}

/// A receipt photo on its way to the sheet: taken out once, then empty,
/// so whoever still holds the hand-over doesn't hold the bytes.
final class ReceiptPhoto {
    private var data: Data?

    init(_ data: Data) { self.data = data }

    func take() -> Data? {
        defer { data = nil }
        return data
    }
}

/// Resumes a continuation the first time it's asked; later calls do nothing.
/// In the count's race the losing task runs on to its end (a late count
/// is still stored) and its `resume()` is a no-op.
private final class ResumeOnce {
    var continuation: CheckedContinuation<Void, Never>?

    func resume() {
        continuation?.resume()
        continuation = nil
    }
}

/// One found item: include it, edit the name, amount and place, or remove
/// it. Two lines (wave 6): the tick, name and trash; then the quantity,
/// unit and place. At accessibility sizes everything stacks: the tick and
/// trash on one line, then the name, quantity, unit and place each at full
/// width, the menus' titles wrapping instead of truncating.
private struct ReceiptDraftRow: View {
    @Binding var draft: ReceiptItemDraft
    let index: Int
    let onDelete: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var includeLabel: Text {
        let name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? Text("Include item") : Text("Include \(name)")
    }

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: VESSSpacing.xs) {
                    HStack {
                        includeButton
                        Spacer(minLength: 0)
                        deleteButton
                    }
                    nameField
                    quantityField
                    PantryUnitMenu(unit: $draft.unit, height: VESSInput.compactHeight, fillsWidth: true)
                    StorageLocationMenu(location: $draft.location, height: VESSInput.compactHeight, fillsWidth: true)
                }
            } else {
                VStack(alignment: .leading, spacing: VESSSpacing.xs) {
                    HStack(alignment: .center, spacing: VESSSpacing.xxs) {
                        includeButton
                        nameField
                        deleteButton
                    }
                    HStack(spacing: VESSSpacing.xs) {
                        quantityField
                        PantryUnitMenu(unit: $draft.unit, height: VESSInput.compactHeight, equalWidth: true)
                            .fixedSize()
                        StorageLocationMenu(location: $draft.location, height: VESSInput.compactHeight)
                            .fixedSize()
                    }
                }
            }
        }
        .padding(VESSSpacing.xs)
        .vessRowCardBackground()
        .opacity(draft.isIncluded ? 1 : 0.6)
    }

    private var includeButton: some View {
        Button {
            draft.isIncluded.toggle()
        } label: {
            Image(systemName: draft.isIncluded ? "checkmark.circle" : "circle")
                .font(.title3)
                .foregroundStyle(draft.isIncluded ? VESSColor.text : VESSColor.tertiaryText)
                .frame(minWidth: VESSHitTarget.minimum, minHeight: VESSHitTarget.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(includeLabel)
        .accessibilityValue(Text(draft.isIncluded ? "Included" : "Not included"))
        .accessibilityAddTraits(draft.isIncluded ? .isSelected : [])
        .accessibilityIdentifier("receipt.include.\(index)")
    }

    private var nameField: some View {
        VESSTextField("Item", text: $draft.name, titleInside: true, compact: true)
            .textInputAutocapitalization(.sentences)
    }

    private var deleteButton: some View {
        Button(role: .destructive, action: onDelete) {
            Image(systemName: "trash")
                .foregroundStyle(VESSColor.secondaryText)
                .frame(minWidth: VESSHitTarget.minimum, minHeight: VESSHitTarget.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Remove \(draft.name)"))
    }

    private var quantityField: some View {
        VESSTextField("Quantity", text: $draft.quantityText, titleInside: true, compact: true)
            .keyboardType(.decimalPad)
    }
}

import PhotosUI
import SwiftUI
import UIKit

/// Pantry › Scan receipt: take or pick a photo of a grocery receipt, send it
/// once (after AI consent, as for photo estimates; it uses one of them), then
/// check the food items found. Nothing goes into the pantry until "Add N
/// items". The photo is dropped once the answer is in.
struct ReceiptScanSheet: View {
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
        case choose
        case reading
        case review
        case empty
        case failed(BackendError)
    }

    @State private var phase: Phase = .choose
    @State private var drafts: [ReceiptItemDraft] = []
    @State private var pickerItem: PhotosPickerItem?
    @State private var pendingPhoto: Data?
    @State private var showCamera = false
    @State private var showConsent = false
    @State private var showSignIn = false
    @State private var showPlus = false
    @State private var showError = false
    /// Set by the first Add, so a quick second tap can't add twice.
    @State private var isSaved = false
    /// The request in flight; cancelled when the sheet goes away.
    @State private var sendTask: Task<Void, Never>?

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
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { data in
                showCamera = false
                if let data { use(data) }
            }
            .ignoresSafeArea()
        }
        .vessAIConsent(.photo, isPresented: $showConsent) {
            if let pendingPhoto { send(pendingPhoto) }
        }
        .onChange(of: showConsent) { _, isShown in
            // "Don't allow": nothing is sent, and the photo is dropped.
            if !isShown, !consent.isGranted(.photo) { pendingPhoto = nil }
        }
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    use(data)
                } else {
                    // Not silent: the generic "Something went wrong" message.
                    phase = .failed(.badRequest("bad_image"))
                }
                pickerItem = nil
            }
        }
        .onDisappear { sendTask?.cancel() }
        .vessErrorAlert(isPresented: $showError, retry: add)
        .task { await loadRemaining() }
        // A purchase sync that lands after UMEVA+ closed clears the cached
        // count; ask again with the new limit.
        .onChange(of: planStore.knownLimit(.photo)) { Task { await loadRemaining() } }
        #if DEBUG
        .task { await Self.captureReview(send: send) }
        #endif
    }

    @ViewBuilder
    private var content: some View {
        if !account.isSignedIn {
            signedOut
        } else {
            switch phase {
            case .choose: choose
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

    private var choose: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.lg) {
            Text("Take a photo of a grocery receipt. Food and drink items come back for you to check; prices and payment details are left out.")
                .vessTextStyle(.bodyM)
                .foregroundStyle(VESSColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            Text("Cover or crop out card numbers and loyalty codes first; only the product lines are needed.")
                .vessTextStyle(.bodyS)
                .foregroundStyle(VESSColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("receipt.cropTip")
            if isOutOfEstimates {
                outOfEstimates
            } else {
                Text(quotaLine)
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
                    .accessibilityIdentifier("receipt.quota")
                VStack(spacing: VESSSpacing.sm) {
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        Button("Take photo") { showCamera = true }
                            .buttonStyle(.vessPrimary)
                            .accessibilityIdentifier("receipt.camera")
                    }
                    PhotosPicker(selection: $pickerItem, matching: .images, photoLibrary: .shared()) {
                        Text("Choose photo")
                    }
                    .buttonStyle(.vessSecondary)
                    .accessibilityIdentifier("receipt.library")
                }
            }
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
            Button("Try another photo") { phase = .choose }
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
                Button("Try another photo") { phase = .choose }
                    .buttonStyle(.vessPrimary)
                    .aiRetryCooldown(error)
                    .accessibilityIdentifier("receipt.retry")
            }
        }
    }

    // MARK: Quota

    private var remainingToday: Int? {
        remaining >= 0 && remainingDay == CoachView.serverDay(AppClock.now) ? remaining : nil
    }

    private var isOutOfEstimates: Bool { remainingToday == 0 }

    /// "Uses 1 photo estimate · 9 left today · resets 1:00".
    private var quotaLine: String {
        let left = remainingToday.map { String(localized: "\($0) left today") }
        let parts = [String(localized: "Uses 1 photo estimate")] + [left].compactMap { $0 } + [AIQuotaText.resetsShort(after: AppClock.now)]
        return parts.joined(separator: " · ")
    }

    private func setRemaining(_ value: Int) {
        remaining = value
        remainingDay = CoachView.serverDay(AppClock.now)
    }

    private func loadRemaining() async {
        guard account.isSignedIn, remainingToday == nil else { return }
        let limit = await planStore.limit(.photo)
        guard let left = try? await account.remainingToday(kind: "photo", limit: limit) else { return }
        // The plan changed while this was asked: the onChange reload has the right count.
        guard planStore.knownLimit(.photo) == limit else { return }
        setRemaining(left)
    }

    // MARK: Actions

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

    #if DEBUG
    /// `-captureReceiptReview` (with `-aiMock -aiConsentGranted`): sends a
    /// blank stand-in photo so the mock's receipt shows in review. DEBUG only.
    private static func captureReview(send: (Data) -> Void) async {
        guard ProcessInfo.processInfo.arguments.contains("-captureReceiptReview") else { return }
        let image = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8)).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        }
        if let data = image.jpegData(compressionQuality: 0.8) { send(data) }
    }
    #endif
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

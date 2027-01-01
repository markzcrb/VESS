import SwiftUI

/// C01: what's at home. Items to use in the next few days first, then the
/// rest by where it's kept. C04 when empty.
struct PantryView: View {
    @Environment(LocalStore.self) private var store
    @Environment(FoodLogUndo.self) private var undo
    @Environment(\.vessHaptics) private var haptics

    @State private var addRequest: AddPantryRequest?
    /// The item opened from its row (C02).
    @State private var openedItem: UUID?
    @State private var showError = false
    @State private var showScanner = false
    @State private var scanned: Food?
    @State private var confirmsRemoveAll = false
    @State private var showReceipt = false
    /// Scan receipt's checks are waiting for the server.
    @State private var isCheckingReceipt = false

    private let calendar = Calendar.current

    var body: some View {
        let now = AppClock.now
        let overview = PantryOverview(items: store.inventory, now: now, calendar: calendar)

        ScrollView {
            Group {
                if overview.totalCount == 0 {
                    emptyState
                } else {
                    content(overview, now: now)
                        .vessSwipeListTransition()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, VESSSpacing.screenInset)
            .padding(.top, VESSSpacing.xs)
            .padding(.bottom, VESSSpacing.huge)
        }
        .vessSwipeActionsGroup()
        .vessScreenBackground()
        .vessDetailTitle("Pantry")
        .vessHidesTabBar()
        .navigationDestination(item: $openedItem) { PantryItemView(itemID: $0) }
        .vessErrorAlert(isPresented: $showError)
        .vessConfirmSheet(
            isPresented: $confirmsRemoveAll,
            systemImage: "trash",
            title: "Remove all \(overview.totalCount) items from your pantry?",
            message: "You can undo this right after.",
            confirmTitle: "Remove all",
            cancelTitle: "Keep items",
            role: .destructive,
            confirmIdentifier: "pantry.removeAll.confirm",
            action: removeAll
        )
        #if DEBUG
        // `-capturePantry bottom|confirm|undo`: the end of the list with
        // Remove all, its confirmation, or its Undo (after the splash, as
        // the toast lasts 4 s), for captures. `-captureReceiptReview`
        // opens Scan receipt's review with the mock's items;
        // `-captureReceiptCamera mock|denied` its camera.
        .defaultScrollAnchor(Self.captureMode == "bottom" ? .bottom : nil)
        .task {
            if ProcessInfo.processInfo.arguments.contains("-captureReceiptReview") || ReceiptCameraView.captureMode != nil {
                try? await Task.sleep(for: .seconds(5))
                showReceipt = true
                return
            }
            switch Self.captureMode {
            case "confirm": confirmsRemoveAll = true
            case "undo":
                try? await Task.sleep(for: .seconds(9))
                removeAll()
            default: break
            }
        }
        #endif
        .sheet(item: $addRequest) { request in
            AddPantryItemSheet(product: request.product)
        }
        .vessReceiptScan(isPresented: $showReceipt, isChecking: $isCheckingReceipt)
        .fullScreenCover(isPresented: $showScanner, onDismiss: {
            // A scanned product opens Add with its name filled in.
            if let scanned { addRequest = AddPantryRequest(product: scanned) }
            scanned = nil
        }) {
            BarcodeScannerView(
                day: now,
                meal: .constant(.dinner),
                onLogged: { showScanner = false },
                onTypeNumber: { showScanner = false; addRequest = AddPantryRequest() },
                onAddManually: { _ in showScanner = false; addRequest = AddPantryRequest() },
                onProduct: { scanned = $0 }
            )
        }
    }

    // MARK: Sections

    private func content(_ overview: PantryOverview, now: Date) -> some View {
        VStack(alignment: .leading, spacing: VESSSpacing.section) {
            VStack(alignment: .leading, spacing: VESSSpacing.md) {
                Text("^[\(overview.totalCount) item](inflect: true) at home")
                    .vessTextStyle(.editorialL)
                    .foregroundStyle(VESSColor.text)
                    .accessibilityAddTraits(.isHeader)
                Text(overview.useSoon.isEmpty
                     ? "Nothing needs using in the next few days."
                     : "\(overview.useSoon.count) to use in the next few days.")
                    .vessTextStyle(.bodyM)
                    .foregroundStyle(VESSColor.secondaryText)
                    .vessOnBand()
                VStack(spacing: VESSSpacing.sm) {
                    addButtons(primary: false)
                }
                .padding(.top, VESSSpacing.xs)
            }

            // Each item its own card under a sentence-case header
            // (`settings-rows.png`); sections `headerAbove` apart.
            VStack(alignment: .leading, spacing: VESSRowCard.headerAbove) {
                if !overview.useSoon.isEmpty {
                    section(title: "Use soon", items: overview.useSoon, showsLocation: true, now: now)
                }

                ForEach(overview.groups, id: \.location) { group in
                    section(title: group.location.title, items: group.items, showsLocation: false, now: now)
                }
            }
            .vessRowStyle(.cards)

            // Away from Add item and Scan barcode, at the end of the list;
            // styled as Edit entry's "Delete entry".
            Button(role: .destructive) { confirmsRemoveAll = true } label: {
                Text("Remove all")
                    .font(.body)
                    .foregroundStyle(VESSColor.criticalText)
                    .frame(maxWidth: .infinity, minHeight: VESSHitTarget.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("pantry.removeAll")
        }
    }

    private func section(title: LocalizedStringResource, items: [InventoryItem], showsLocation: Bool, now: Date) -> some View {
        VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
            VESSSectionHeader(title: title)
            VESSRowGroup {
                ForEach(items) { item in
                    VESSSwipeActions(onTap: { openedItem = item.id }, actions: [.delete { delete(item) }]) {
                        VESSListRow(
                            title: Text(item.name),
                            subtitle: showsLocation ? item.placeAndQuantity : Text(item.quantityText),
                            value: pantryExpiryText(for: item, now: now, calendar: calendar)
                        )
                    }
                    .accessibilityIdentifier("pantry.\(item.name)")
                }
            }
        }
    }

    /// What C02's Delete does (not counted as used or thrown away), without
    /// its confirmation: Undo (4 s) puts the item back as it was.
    private func delete(_ item: InventoryItem) {
        do {
            try store.deleteInventoryItem(id: item.id)
            haptics.play(.warning)
            undo.showDeleted(Text("Deleted \(item.name)")) { store in
                try store.restore(item)
            }
        } catch {
            showError = true
        }
    }

    /// Remove all, after its confirmation: Undo (4 s) puts every item back
    /// as it was.
    private func removeAll() {
        do {
            let removed = try store.deleteAllInventory()
            guard !removed.isEmpty else { return }
            haptics.play(.warning)
            undo.showDeleted(Text("Removed \(removed.count) items")) { store in
                try store.restore(removed)
            }
        } catch {
            showError = true
        }
    }

    #if DEBUG
    private static var captureMode: String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-capturePantry"), index + 1 < arguments.count else { return nil }
        return arguments[index + 1]
    }
    #endif

    /// C04.
    private var emptyState: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.lg) {
            Text("Your pantry is empty")
                .vessTextStyle(.editorialL)
                .foregroundStyle(VESSColor.text)
                .accessibilityAddTraits(.isHeader)
            Text("Add what you have at home, or check off groceries and tap Done shopping to move them here.")
                .vessTextStyle(.bodyM)
                .foregroundStyle(VESSColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: VESSSpacing.sm) {
                addButtons(primary: true)
            }
            .padding(.top, VESSSpacing.xs)
        }
        .padding(.top, VESSSpacing.huge * 2)
    }

    /// The two scans as tiles (`pantry-top-tiles.png`), Add item under them.
    @ViewBuilder
    private func addButtons(primary: Bool) -> some View {
        VESSActionTileGroup {
            VESSActionTile(title: Text("Scan barcode"), subtitle: Text("One item at a time"), systemImage: "barcode.viewfinder") {
                showScanner = true
            }
            .accessibilityIdentifier("pantry.scan")
            VESSActionTile(title: Text("Scan receipt"), subtitle: Text("Several items from one photo"), systemImage: "doc.viewfinder.fill", isBusy: isCheckingReceipt) {
                showReceipt = true
            }
            .accessibilityIdentifier("pantry.scanReceipt")
        }
        Button("Add item") { addRequest = AddPantryRequest() }
            .buttonStyle(primary ? .vessPrimary : .vessSecondary)
            .accessibilityIdentifier("pantry.add")
    }
}

/// Opens Add to pantry, optionally with a scanned product.
private struct AddPantryRequest: Identifiable {
    let id = UUID()
    var product: Food?
}

#if DEBUG
#Preview("Pantry") {
    NavigationStack { PantryView() }
        .previewEnvironment(LocalStore.preview())
}

#Preview("Empty") {
    NavigationStack { PantryView() }
        .previewEnvironment(LocalStore.preview(.profileOnly))
}
#endif

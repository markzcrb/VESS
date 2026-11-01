import SwiftUI

/// C01: the result peek over the live camera in Barcode mode. The product,
/// its score and verdict, the most important "For you" conflict, then
/// Details (C02) and Log it. Nothing is logged until Log it.
struct ProductCheckPeek: View {
    let result: ProductCheckResult
    let onDetails: () -> Void
    let onLogIt: () -> Void
    let onClose: () -> Void

    private let ringDiameter: CGFloat = 84

    var body: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.lg) {
            header
            if let unavailable = result.lookup.unavailable {
                ProductCheckSavedNote(error: unavailable, savedAt: result.lookup.savedAt)
            }
            scoreRow
            HStack(spacing: VESSSpacing.sm) {
                Button("Details", action: onDetails)
                    .buttonStyle(.vessSecondary)
                    .accessibilityIdentifier("productCheck.details")
                Button("Log it", action: onLogIt)
                    .buttonStyle(.vessPrimary)
                    .disabled(!result.product.food.nutrition.canBeLogged)
                    .accessibilityIdentifier("productCheck.logIt")
            }
        }
        .padding(.horizontal, VESSSpacing.screenInset)
        .padding(.top, VESSSpacing.xl)
        .padding(.bottom, VESSSpacing.md)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: VESSSpacing.sm) {
            ProductPhoto(url: result.product.imageURL)
            VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                Text(verbatim: result.product.food.name)
                    .vessTextStyle(.titleL)
                    .foregroundStyle(VESSColor.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text(verbatim: result.subtitle)
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VESSIconButton(systemImage: "xmark", label: "Close", action: onClose)
                .accessibilityIdentifier("productCheck.close")
        }
    }

    private var scoreRow: some View {
        HStack(spacing: VESSSpacing.md) {
            ProductScoreRing(result: result, diameter: ringDiameter)
            VStack(alignment: .leading, spacing: VESSSpacing.xs) {
                Text(verbatim: result.score.verdict)
                    .vessTextStyle(.bodyMStrong)
                    .foregroundStyle(VESSColor.text)
                    .fixedSize(horizontal: false, vertical: true)
                if let pill = result.fit.pillText {
                    ProductConflictPill(text: pill)
                        // A conflict is read first.
                        .accessibilitySortPriority(1)
                        .accessibilityIdentifier("productCheck.conflict")
                }
            }
            .accessibilityElement(children: .contain)
        }
    }
}

/// The saved check, shown offline: the existing offline message and when
/// the check was saved.
struct ProductCheckSavedNote: View {
    let error: FoodProviderError
    let savedAt: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
            // The offline message is for products not saved yet; this one is.
            Text(error == .offline ? "You're offline." : BarcodeLookupView.message(for: error))
            if let savedAt {
                Text("Showing the check saved \(savedAt.formatted(date: .abbreviated, time: .omitted)).")
            }
        }
        .vessTextStyle(.bodyS)
        .foregroundStyle(VESSColor.secondaryText)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}

/// The peek as a sheet over the camera, sized to its content, with
/// Details and Log it on top of it. `isCovered` tells the camera to stop
/// reading codes while one of those is open.
struct ProductCheckPeekSheet: View {
    let result: ProductCheckResult
    let day: Date
    @Binding var meal: MealType
    @Binding var isCovered: Bool
    let onLogged: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var height: CGFloat = 320
    @State private var showDetails = false
    @State private var showLog = false

    var body: some View {
        ProductCheckPeek(
            result: result,
            onDetails: { showDetails = true },
            onLogIt: { showLog = true },
            onClose: { dismiss() }
        )
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .frame(maxHeight: .infinity, alignment: .top)
        .background(VESSColor.card)
        .presentationDetents(dynamicTypeSize.isAccessibilitySize ? [.large] : [.height(height)])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(VESSRadius.sheet)
        .presentationBackground(VESSColor.card)
        // The camera stays live behind it: a new scan replaces the sheet.
        .presentationBackgroundInteraction(.enabled)
        .sheet(isPresented: $showDetails) {
            ProductCheckView(result: result, day: day, meal: $meal, onLogged: onLogged)
        }
        .sheet(isPresented: $showLog) {
            NavigationStack {
                FoodDetailView(food: result.product.food, day: day, meal: $meal, onLogged: onLogged, showsProductCheck: false)
            }
        }
        .onChange(of: showDetails || showLog, initial: true) { _, covered in isCovered = covered }
        .onDisappear { isCovered = false }
    }
}

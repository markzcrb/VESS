import AVFoundation
import SwiftUI
import Vision
import VisionKit

/// F01–F02: scan a product barcode with the camera. It scans on its own;
/// a found product opens the product check's peek (C01) over the camera,
/// and a new scan replaces it. Typing the number is always one tap away,
/// including when the camera is off or unsupported.
struct BarcodeScannerView: View {
    @Environment(FoodLookupService.self) private var lookup
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(LocalStore.self) private var store
    @Environment(\.vessHaptics) private var haptics

    let day: Date
    @Binding var meal: MealType
    /// Food was logged: close the whole Add flow.
    let onLogged: () -> Void
    let onTypeNumber: () -> Void
    /// Not found: add it yourself. Receives the scanned code.
    let onAddManually: (String) -> Void
    /// When set (Pantry), a found product is handed back and the scanner
    /// closes, instead of opening the product check for logging.
    var onProduct: ((Food) -> Void)?
    /// Not found: back to the food search to look it up by name. `nil`
    /// where there's no search to go back to.
    var onSearchByName: (() -> Void)?

    private enum Phase: Equatable {
        case starting
        case scanning
        case reading(String)
        case notFound(String)
        case failed(String, FoodProviderError)
        case cameraDenied
        case unsupported
    }

    @State private var phase: Phase = .starting
    /// The product check over the camera (C01).
    @State private var checked: ProductCheckResult?
    /// Details or Log it is open over the peek: no codes are read.
    @State private var isCheckCovered = false
    /// The torch and scanner restarts; torch state comes from the hardware.
    @State private var controller = ScannerController()

    var body: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xl) {
            topBar
            Text(title)
                .vessTextStyle(.editorialL)
                .foregroundStyle(VESSColor.text)
                .accessibilityAddTraits(.isHeader)
                .contentTransition(.opacity)
            if case .notFound(let code) = phase {
                notFoundCard(code)
            } else {
                preview
            }
            status
            Spacer(minLength: 0)
        }
        .padding(.horizontal, VESSSpacing.screenInset)
        .padding(.top, VESSSpacing.xs)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .vessScreenBackground()
        .animation(reduceMotion ? nil : VESSMotion.selection, value: phase)
        // Pantry: success on a read. The product check plays its own.
        .vessHaptic(.success, trigger: phase) { _, new in
            if case .reading = new { onProduct != nil } else { false }
        }
        .task { await start() }
        .sheet(item: $checked) { result in
            ProductCheckPeekSheet(result: result, day: day, meal: $meal, isCovered: $isCheckCovered, onLogged: onLogged)
        }
        .onDisappear { controller.setTorch(false) }
    }

    // MARK: Sections

    private var topBar: some View {
        HStack {
            VESSSheetCloseButton { dismiss() }
                .accessibilityIdentifier("scanner.close")
            Spacer()
            if (phase == .scanning || isReading) && controller.hasTorch {
                VESSIconButton(
                    systemImage: controller.isTorchOn ? "bolt.fill" : "bolt",
                    label: controller.isTorchOn ? "Turn light off" : "Turn light on",
                    isFilled: controller.isTorchOn
                ) {
                    controller.setTorch(!controller.isTorchOn)
                }
                // Off while the system holds the torch back (for example heat).
                .disabled(!controller.isTorchAvailable && !controller.isTorchOn)
                .accessibilityIdentifier("scanner.torch")
            }
        }
    }

    private var title: LocalizedStringResource {
        switch phase {
        case .starting, .scanning: "Point at a barcode"
        case .reading: "Barcode detected"
        case .notFound: "No product found"
        case .failed: "Couldn't look it up"
        case .cameraDenied: "The camera is off for UMEVA"
        case .unsupported: "Scanning isn't available here"
        }
    }

    /// Not found: a calm card instead of the empty camera frame.
    private func notFoundCard(_ code: String) -> some View {
        VStack(spacing: VESSSpacing.sm) {
            Image(systemName: "barcode")
                .font(.largeTitle)
                .foregroundStyle(VESSColor.decorative)
                .accessibilityHidden(true)
            Text(verbatim: Self.grouped(code))
                .vessTextStyle(.numberRow)
                .monospacedDigit()
                .foregroundStyle(VESSColor.text)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .accessibilityIdentifier("scanner.code")
            Text("Not in Open Food Facts yet.")
                .vessTextStyle(.bodyM)
                .foregroundStyle(VESSColor.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, VESSSpacing.xxl)
        .padding(.horizontal, VESSSpacing.lg)
        .frame(maxWidth: .infinity)
        .background(VESSColor.card, in: RoundedRectangle(cornerRadius: VESSRadius.large, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: VESSRadius.large, style: .continuous).strokeBorder(VESSColor.divider, lineWidth: 1))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("scanner.notFound")
    }

    /// The camera inside a rounded card, with the guide frame on top.
    private var preview: some View {
        ZStack {
            RoundedRectangle(cornerRadius: VESSRadius.large, style: .continuous)
                .fill(VESSColor.card)
            if showsCamera {
                BarcodeDataScanner(controller: controller) { code in detected(code) }
                    .clipShape(RoundedRectangle(cornerRadius: VESSRadius.large, style: .continuous))
                    .accessibilityHidden(true)
            } else if phase == .cameraDenied || phase == .unsupported {
                Image(systemName: "camera")
                    .font(.largeTitle)
                    .foregroundStyle(VESSColor.decorative)
                    .accessibilityHidden(true)
            }
            if phase == .scanning || phase == .starting || isReading {
                RoundedRectangle(cornerRadius: VESSRadius.thumbnail, style: .continuous)
                    .strokeBorder(VESSColor.text, lineWidth: 1.5)
                    .padding(.horizontal, VESSSpacing.huge + VESSSpacing.sm)
                    .padding(.vertical, VESSSpacing.huge * 2)
                    .accessibilityHidden(true)
            }
        }
        .aspectRatio(0.98, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Camera preview")
    }

    @ViewBuilder
    private var status: some View {
        switch phase {
        case .starting, .scanning:
            VStack(alignment: .leading, spacing: VESSSpacing.xl) {
                Text("Hold steady. It scans on its own.")
                    .vessTextStyle(.bodyM)
                    .foregroundStyle(VESSColor.text)
                typeNumberButton
            }
        case .reading(let code):
            VStack(alignment: .leading, spacing: VESSSpacing.lg) {
                HStack(spacing: VESSSpacing.sm) {
                    Text("Reading barcode")
                        .vessTextStyle(.bodyMStrong)
                        .foregroundStyle(VESSColor.text)
                    ProgressView()
                }
                Text(verbatim: Self.grouped(code))
                    .vessTextStyle(.bodyM)
                    .monospacedDigit()
                    .foregroundStyle(VESSColor.secondaryText)
                    .accessibilityIdentifier("scanner.code")
            }
        case .notFound(let code):
            VStack(spacing: VESSSpacing.sm) {
                Button("Add manually") { onAddManually(code) }
                    .buttonStyle(.vessPrimary)
                    .accessibilityIdentifier("scanner.addManually")
                Button("Scan again") { phase = .scanning }
                    .buttonStyle(.vessSecondary)
                    .accessibilityIdentifier("scanner.scanAgain")
                if let onSearchByName {
                    Button("Search by name", action: onSearchByName)
                        .buttonStyle(.vessQuiet)
                        .accessibilityIdentifier("scanner.searchByName")
                }
            }
        case .failed(_, let error):
            message(
                Text(BarcodeLookupView.message(for: error)),
                primary: ("Scan again", { phase = .scanning }),
                secondary: ("Type barcode number", onTypeNumber)
            )
        case .cameraDenied:
            message(
                Text("To scan, allow camera access in Settings. You can also type the number under the barcode."),
                primary: ("Open Settings", openSettings),
                secondary: ("Type barcode number", onTypeNumber)
            )
        case .unsupported:
            message(
                Text("This device can't scan barcodes. Type the number under the barcode instead."),
                primary: ("Type barcode number", onTypeNumber),
                secondary: nil
            )
        }
    }

    private var typeNumberButton: some View {
        Button("Type barcode number", action: onTypeNumber)
            .buttonStyle(.vessSecondary)
            .accessibilityIdentifier("scanner.typeNumber")
    }

    private func message(
        _ text: Text,
        primary: (LocalizedStringResource, () -> Void),
        secondary: (LocalizedStringResource, () -> Void)?
    ) -> some View {
        VStack(alignment: .leading, spacing: VESSSpacing.md) {
            text
                .vessTextStyle(.bodyM)
                .foregroundStyle(VESSColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: primary.1) { Text(primary.0) }
                .buttonStyle(.vessPrimary)
            if let secondary {
                Button(action: secondary.1) { Text(secondary.0) }
                    .buttonStyle(.vessSecondary)
            }
        }
    }

    // MARK: Scanning

    private var isReading: Bool {
        if case .reading = phase { true } else { false }
    }

    private var showsCamera: Bool {
        guard DataScannerViewController.isSupported, DataScannerViewController.isAvailable else { return false }
        return phase == .scanning || isReading
    }

    private func start() async {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-demoBarcode") || arguments.contains("-demoBarcodeNotFound") {
            await runDemoScan()
            return
        }
        #endif
        guard DataScannerViewController.isSupported else {
            phase = .unsupported
            return
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            phase = .scanning
        case .notDetermined:
            phase = await AVCaptureDevice.requestAccess(for: .video) ? .scanning : .cameraDenied
        default:
            phase = .cameraDenied
        }
    }

    private func detected(_ code: String) {
        #if DEBUG
        print("Barcode raw read: \(code)")
        #endif
        // A misread (wrong check digit) is dropped; scanning goes on.
        guard BarcodeVariants.isValidRead(code) else { return }
        // The product already in the peek is read again and again: skip it.
        guard phase == .scanning, !isCheckCovered, code != checked?.barcode else { return }
        phase = .reading(code)
        Task {
            guard onProduct == nil else { return await lookUpForPantry(code) }
            switch await lookup.productCheck(barcode: code) {
            case .success(let check):
                let result = ProductCheckResult(check, barcode: code, profile: store.profile)
                // Success when found; a warning when it meets an allergy.
                haptics.play(result.fit.hasAllergyMatch ? .warning : .success)
                phase = .scanning
                checked = result
            case .failure(.notFound):
                checked = nil
                phase = .notFound(code)
            case .failure(let error):
                checked = nil
                phase = .failed(code, error)
            }
        }
    }

    private func lookUpForPantry(_ code: String) async {
        switch await lookup.lookUp(barcode: code) {
        case .success(let food):
            handle(food)
        case .failure(.notFound):
            phase = .notFound(code)
        case .failure(let error):
            phase = .failed(code, error)
        }
    }

    #if DEBUG
    /// `-demoBarcode`: the simulator has no camera, so captures of F01–F03
    /// step through a fixed scan of the DEBUG demo product.
    /// `-demoBarcodeNotFound` ends in "No product found" (F05) instead.
    private func runDemoScan() async {
        phase = .scanning
        try? await Task.sleep(for: .seconds(3))
        if ProcessInfo.processInfo.arguments.contains("-demoBarcodeNotFound") {
            let code = "4000000000006"
            phase = .reading(code)
            try? await Task.sleep(for: .seconds(2))
            phase = .notFound(code)
            return
        }
        if onProduct == nil {
            // Logging: the product check's demo, through the real flow.
            if let code = MockData.sampleCheckBarcode { detected(code) }
            return
        }
        guard let code = MockData.barcodeDemo.barcode else { return }
        phase = .reading(code)
        try? await Task.sleep(for: .seconds(3))
        handle(MockData.barcodeDemo)
    }
    #endif

    /// Pantry: the product goes back and the scanner closes.
    private func handle(_ food: Food) {
        onProduct?(food)
        dismiss()
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
    }

    /// EAN-13 as printed: "5 760466 112233". Other lengths stay as they are.
    static func grouped(_ code: String) -> String {
        guard code.count == 13, code.allSatisfy(\.isNumber) else { return code }
        let digits = Array(code)
        return "\(digits[0]) \(String(digits[1...6])) \(String(digits[7...12]))"
    }
}

/// VisionKit's live scanner, limited to product barcodes. `ScannerController`
/// starts it, restarts it when it stops, and owns the torch.
struct BarcodeDataScanner: UIViewControllerRepresentable {
    let controller: ScannerController
    let onCode: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.ean13, .ean8, .upce, .code128])],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false,
            isPinchToZoomEnabled: false,
            isGuidanceEnabled: false,
            isHighlightingEnabled: false
        )
        scanner.delegate = context.coordinator
        controller.attach(scanner)
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        context.coordinator.onCode = onCode
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        coordinator.controller.detach()
    }

    func makeCoordinator() -> Coordinator { Coordinator(controller: controller, onCode: onCode) }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let controller: ScannerController
        var onCode: (String) -> Void

        init(controller: ScannerController, onCode: @escaping (String) -> Void) {
            self.controller = controller
            self.onCode = onCode
        }

        func dataScanner(_ dataScanner: DataScannerViewController, becameUnavailableWithError error: DataScannerViewController.ScanningUnavailable) {
            controller.scannerBecameUnavailable(error)
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            for item in addedItems {
                if case .barcode(let barcode) = item, let code = barcode.payloadStringValue {
                    onCode(code)
                    return
                }
            }
        }
    }
}

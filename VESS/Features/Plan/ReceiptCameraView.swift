import AVFoundation
import PhotosUI
import SwiftUI

/// Pantry › Scan receipt's camera (Wave 8): full screen, in the barcode
/// scanner's language: ✕ top left, a title, the live camera in a rounded
/// card with a tall receipt-shaped guide, the short tip and the day's
/// estimates, then the photo library, the shutter and an empty slot that
/// keeps the shutter centred. Uses the app's one camera
/// (`PhotoCameraController`). A taken or picked photo goes to `onPhoto`
/// (`nil`: it couldn't be read) and nothing else keeps it.
struct ReceiptCameraView: View {
    /// "Uses 1 photo estimate · 9 left today · resets 1:00".
    let quota: String
    let onPhoto: (Data?) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.vessHaptics) private var haptics

    @State private var camera = PhotoCameraController.shared
    @State private var pickerItem: PhotosPickerItem?
    /// On from the shutter's tap or a pick's start until the photo is
    /// handed over, so a second tap or pick can't send twice.
    @State private var isTaking = false
    /// The shutter's capture or a pick's load in flight; cancelled when
    /// the camera closes, so a photo finished after ✕ is dropped.
    @State private var takeTask: Task<Void, Never>?
    /// Below accessibility sizes: the page fits on one screen with the
    /// preview at its least height; otherwise it scrolls. Measured by a
    /// hidden copy without the camera, so the live preview is drawn once.
    @State private var fitsOneScreen = true

    /// The preview's height at accessibility sizes, where the page scrolls.
    private static let accessibilityPreviewHeight: CGFloat = 360
    /// Width over height of the guide: a long till receipt.
    private static let guideAspectRatio: CGFloat = 0.5

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                scrolling(previewHeight: Self.accessibilityPreviewHeight)
            } else {
                // One screen while the preview keeps its least height;
                // otherwise (large text on an SE) the page scrolls.
                Group {
                    if fitsOneScreen {
                        page(previewHeight: nil)
                    } else {
                        scrolling(previewHeight: VESSSize.cameraPreviewMinimum)
                    }
                }
                .background {
                    // Measures only: no camera inside, never drawn.
                    ViewThatFits(in: .vertical) {
                        page(previewHeight: nil, isMeasuring: true)
                            .onAppear { fitsOneScreen = true }
                        Color.clear
                            .onAppear { fitsOneScreen = false }
                    }
                    .hidden()
                    .accessibilityHidden(true)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .vessScreenBackground()
        .statusBarHidden()
        .onAppear { camera.switchMode("receipt", barcode: false) }
        .task(id: scenePhase == .active) {
            #if DEBUG
            if Self.captureMode != nil { return }
            #endif
            if scenePhase == .active { await camera.acquire() } else { camera.release() }
        }
        .onDisappear {
            takeTask?.cancel()
            camera.release()
        }
        .onChange(of: pickerItem) { _, item in
            guard let item, !isTaking else { return }
            isTaking = true
            takeTask = Task {
                let data = try? await item.loadTransferable(type: Data.self)
                pickerItem = nil
                guard !Task.isCancelled else { return }
                // Unreadable: the flag goes off, and `nil` goes back; the
                // caller closes the camera and shows the generic error.
                if data == nil { isTaking = false }
                finish(data)
            }
        }
    }

    /// The page scrolls; the shutter row stays in reach at the bottom.
    private func scrolling(previewHeight: CGFloat) -> some View {
        ScrollView { page(previewHeight: previewHeight) }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if hasCamera {
                    controls
                        .padding(.horizontal, VESSSpacing.screenInset)
                        .padding(.vertical, VESSSpacing.xs)
                        .background(VESSColor.background)
                }
            }
    }

    /// `previewHeight`: fixed, in a scrolling page; `nil`: the preview takes
    /// what's left of the screen, never less than its minimum.
    private func page(previewHeight: CGFloat?, isMeasuring: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: VESSSpacing.lg) {
            VESSSheetCloseButton { dismiss() }
                .accessibilityIdentifier("receiptCamera.close")
            Text(title)
                .vessTextStyle(.editorialL)
                .foregroundStyle(VESSColor.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            // At accessibility sizes the empty frame of a missing camera
            // would only push the way out below the fold.
            if hasCamera || previewHeight == nil {
                preview(isMeasuring: isMeasuring)
                    // The ideal height is the minimum, so ViewThatFits measures
                    // the page by it (the camera's own view has no size of its own).
                    .frame(
                        maxWidth: .infinity,
                        minHeight: previewHeight ?? VESSSize.cameraPreviewMinimum,
                        idealHeight: previewHeight ?? VESSSize.cameraPreviewMinimum,
                        maxHeight: previewHeight ?? .infinity
                    )
            }
            // No camera: the way out comes before the tip.
            if !hasCamera { noCamera }
            notes
            if hasCamera, previewHeight == nil { controls }
        }
        .padding(.horizontal, VESSSpacing.screenInset)
        .padding(.top, VESSSpacing.md)
        .padding(.bottom, VESSSpacing.md)
    }

    private var title: LocalizedStringResource {
        switch state {
        case .denied: "The camera is off for UMEVA"
        case .unavailable: "Scanning isn't available here"
        case .running, .idle, .interrupted: "Fit the whole receipt in the frame"
        }
    }

    // MARK: Camera

    private var state: PhotoCameraController.State {
        #if DEBUG
        switch Self.captureMode {
        case "mock": return .running
        case "denied", "restricted": return .denied
        default: break
        }
        #endif
        return camera.state
    }

    private var isLive: Bool { state == .running || state == .idle }

    /// Off by a restriction (Screen Time, a profile): Settings can't help.
    private var isRestricted: Bool {
        #if DEBUG
        if Self.captureMode == "restricted" { return true }
        #endif
        return state == .denied && AVCaptureDevice.authorizationStatus(for: .video) == .restricted
    }

    /// There is a camera (it may be busy): the shutter row, not the way out.
    private var hasCamera: Bool { isLive || state == .interrupted }

    /// The camera inside a rounded card, the guide on top.
    /// `isMeasuring`: the same frame with no camera or feed in it.
    private func preview(isMeasuring: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: VESSRadius.large, style: .continuous)
        return ZStack {
            shape.fill(VESSColor.card)
            switch state {
            case .running, .idle:
                // Black until the first frame, then the preview fades in.
                Color.black
                if !isMeasuring {
                    #if DEBUG
                    if Self.captureMode == "mock" { MockReceiptFeed() }
                    #endif
                    CameraPreview(camera: camera)
                        .opacity(camera.hasFrame ? 1 : 0)
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: camera.hasFrame)
                }
                guide
            case .interrupted:
                Color.black
                Text("The camera is in use by another app or a call. It comes back when that ends.")
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, VESSSpacing.lg)
                    .environment(\.colorScheme, .dark)
            case .unavailable, .denied:
                Image(systemName: "camera")
                    .font(.largeTitle)
                    .foregroundStyle(VESSColor.decorative)
                    .accessibilityHidden(true)
            }
        }
        .clipShape(shape)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(previewLabel)
        // No camera: the empty frame says nothing the title doesn't.
        .accessibilityHidden(!hasCamera)
    }

    private var previewLabel: Text {
        state == .interrupted
            ? Text("The camera is in use by another app or a call. It comes back when that ends.")
            : Text("Camera preview")
    }

    /// A tall receipt shape in the middle of the frame, in light ink over
    /// the feed in either appearance. Still: nothing moves.
    private var guide: some View {
        RoundedRectangle(cornerRadius: VESSRadius.thumbnail, style: .continuous)
            .strokeBorder(VESSColor.text, lineWidth: 1.5)
            .aspectRatio(Self.guideAspectRatio, contentMode: .fit)
            .padding(VESSSpacing.xl)
            .environment(\.colorScheme, .dark)
            .accessibilityHidden(true)
    }

    // MARK: Notes and controls

    private var notes: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xs) {
            Text("Cover or crop out card numbers and loyalty codes first; only the product lines are needed.")
                .vessTextStyle(.bodyS)
                .foregroundStyle(VESSColor.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("receipt.cropTip")
            Text(quota)
                .vessTextStyle(.bodyS)
                .foregroundStyle(VESSColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("receipt.quota")
        }
    }

    private var canShoot: Bool { state == .running && !isTaking }

    private var controls: some View {
        HStack {
            PhotosPicker(selection: $pickerItem, matching: .images, photoLibrary: .shared()) {
                VESSCameraSideButton(title: "Choose photo", systemImage: "photo.on.rectangle")
            }
            .disabled(isTaking)
            .accessibilityLabel("Choose photo")
            .accessibilityIdentifier("receipt.library")
            Spacer()
            Button(action: shoot) { VESSCameraShutter() }
                .buttonStyle(.plain)
                .disabled(!canShoot)
                .opacity(canShoot ? 1 : 0.4)
                .accessibilityLabel("Take photo")
                .accessibilityIdentifier("receipt.shutter")
            Spacer()
            // Keeps the shutter centred.
            Color.clear.frame(width: VESSSize.addButton, height: VESSSize.addButton)
                .accessibilityHidden(true)
        }
        // The shutter's ring draws outside its circle: room for it.
        .padding(.vertical, VESSSpacing.xs)
        // The symbols stop growing so they stay inside their circles.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    /// Camera access off (denied or restricted), or no camera (the
    /// Simulator): why, Settings where it helps, and the library.
    private var noCamera: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.md) {
            Group {
                if isRestricted {
                    Text("The camera is restricted on this iPhone. You can choose a photo instead.")
                } else if state == .denied {
                    Text("UMEVA needs the camera to read a receipt. You can turn it on in Settings, or choose a photo instead.")
                } else {
                    Text("The camera isn't available here. Pick a photo instead.")
                }
            }
                .vessTextStyle(.bodyM)
                .foregroundStyle(VESSColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                // Right under the title (higher still at accessibility sizes), on the band.
                .vessOnBand()
                .accessibilityIdentifier("receiptCamera.noAccess")
            if state == .denied, !isRestricted {
                Button("Open Settings", action: openSettings)
                    .buttonStyle(.vessPrimary)
                    .accessibilityIdentifier("receiptCamera.openSettings")
            }
            PhotosPicker(selection: $pickerItem, matching: .images, photoLibrary: .shared()) {
                Text("Choose photo")
            }
            .buttonStyle(state == .denied && !isRestricted ? .vessSecondary : .vessPrimary)
            .disabled(isTaking)
            .accessibilityIdentifier("receipt.library")
        }
    }

    // MARK: Actions

    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
    }

    private func shoot() {
        guard canShoot else { return }
        isTaking = true
        haptics.play(.selection)
        #if DEBUG
        if Self.captureMode == "mock" { return finish(Self.mockPhoto()) }
        #endif
        takeTask = Task {
            let data = await camera.capture()
            guard !Task.isCancelled else { return }
            finish(data)
        }
    }

    /// The camera stops and the photo goes back; the caller closes this.
    private func finish(_ data: Data?) {
        camera.release()
        onPhoto(data)
    }
}

#if DEBUG
extension ReceiptCameraView {
    /// `-captureReceiptCamera mock|denied|restricted` (Pantry opens Scan receipt; with
    /// `-aiMock -aiConsentGranted` it goes straight to the camera): the
    /// Simulator has no camera, so `mock` shows a stand-in feed and its
    /// shutter sends a blank photo; `denied` shows camera access off and
    /// `restricted` the restricted state.
    /// DEBUG only.
    static var captureMode: String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-captureReceiptCamera"), index + 1 < arguments.count else { return nil }
        return arguments[index + 1]
    }

    static func mockPhoto() -> Data? {
        UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8)).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        }
        .jpegData(compressionQuality: 0.8)
    }
}

/// A stand-in camera feed for captures: a paper slip with printed lines
/// on a dim counter. DEBUG only.
private struct MockReceiptFeed: View {
    var body: some View {
        ZStack {
            Color.white.opacity(0.12)
            VStack(alignment: .leading, spacing: VESSSpacing.sm) {
                ForEach(0..<10, id: \.self) { line in
                    Capsule()
                        .fill(Color.black.opacity(0.35))
                        .frame(width: line % 3 == 0 ? 70 : 120, height: 5)
                }
            }
            .padding(VESSSpacing.lg)
            .frame(maxWidth: 170, maxHeight: 330, alignment: .topLeading)
            .background(Color.white.opacity(0.88))
            .rotationEffect(.degrees(-3))
        }
        .accessibilityHidden(true)
    }
}

#Preview("Receipt camera") {
    ReceiptCameraView(quota: "Uses 1 photo estimate · 9 left today · resets 1:00") { _ in }
        .preferredColorScheme(.dark)
}
#endif

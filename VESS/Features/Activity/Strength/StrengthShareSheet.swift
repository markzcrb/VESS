import Photos
import SwiftUI
import UniformTypeIdentifiers

/// Share workout (Figma R08): With background or Transparent over the card,
/// centred, and the system share sheet and Save image docked at the bottom
/// (Photos, add-only). The image is made
/// on the iPhone and only leaves it if the user shares it; nothing is
/// uploaded. The exported card is always dark; the sheet follows the
/// Appearance setting.
struct StrengthShareSheet: View {
    let content: ShareCardContent

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.vessHaptics) private var haptics
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var isTransparent = false
    @State private var image: WorkoutShareImage?
    @State private var saveMessage: Text?
    @State private var showDenied = false
    @State private var isSaving = false
    /// The options' and the caption's heights, to fit the card between them.
    @State private var optionsHeight: CGFloat = 0
    @State private var captionHeight: CGFloat = 0

    /// The preview shrinks at most this far to fit; below that it scrolls.
    private static let minimumPreviewScale: CGFloat = 0.75

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                ScrollView {
                    VStack(spacing: VESSSpacing.lg) {
                        options
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { optionsHeight = $0 }
                        // The card and its caption, centred in the room left.
                        VStack(spacing: VESSSpacing.lg) {
                            let scale = previewScale(fitting: proxy.size.height)
                            preview
                                .scaleEffect(scale)
                                .frame(height: previewHeight * scale)
                                // Hidden until the options and caption are measured,
                                // so the card doesn't show one frame at the wrong scale.
                                .opacity(optionsHeight > 0 && captionHeight > 0 ? 1 : 0)
                            Text("Transparent leaves out the background, so you can place the stats and logo on your own photo.")
                                .vessTextStyle(.caption)
                                .foregroundStyle(VESSColor.secondaryText)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { captionHeight = $0 }
                        }
                        .frame(maxHeight: .infinity)
                    }
                    .padding(.horizontal, VESSSpacing.screenInset)
                    .padding(.vertical, VESSSpacing.xs)
                    // At least the room between the header and the actions,
                    // so the card sits centred in it; taller content scrolls.
                    .frame(minHeight: proxy.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            .background(VESSColor.card)
            .vessBottomAction { actions }
            .vessSheetHeader("Share workout", leading: .close { dismiss() })
        }
        .task(id: isTransparent) {
            saveMessage = nil
            image = WorkoutShareImage.render(content, transparent: isTransparent)
        }
        .alert("UMEVA can't save to Photos", isPresented: $showDenied) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            Button("OK", role: .cancel) {}
        } message: {
            Text("To save workout images, allow UMEVA to add photos in Settings › Apps › UMEVA › Photos.")
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(VESSRadius.sheet)
    }

    /// The preview's height at full size: the card, and the backdrop's
    /// inset around it when transparent.
    private var previewHeight: CGFloat {
        StrengthShareCard.size.height + (isTransparent ? 2 * VESSSpacing.xs : 0)
    }

    /// Shrinks the preview so the options, card and caption fit the room
    /// between the header and the actions, never below `minimumPreviewScale`.
    private func previewScale(fitting height: CGFloat) -> CGFloat {
        let room = height - optionsHeight - captionHeight - 2 * VESSSpacing.lg - 2 * VESSSpacing.xs
        return min(1, max(Self.minimumPreviewScale, room / previewHeight))
    }

    /// With background or Transparent: a segmented control; at
    /// accessibility sizes one option per row, as the segments' labels
    /// stop growing there.
    @ViewBuilder
    private var options: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: 0) {
                VESSOptionRow(title: "With background", isSelected: !isTransparent) { isTransparent = false }
                    .accessibilityIdentifier("strength.share.background")
                VESSOptionRow(title: "Transparent", isSelected: isTransparent) { isTransparent = true }
                    .accessibilityIdentifier("strength.share.transparent")
            }
        } else {
            VESSSegmented(selection: $isTransparent,
                          options: [(false, "With background"), (true, "Transparent")],
                          identifier: { $0 ? "strength.share.transparent" : "strength.share.background" })
        }
    }

    /// Share and Save image, docked; the save outcome under them.
    private var actions: some View {
        VStack(spacing: VESSSpacing.sm) {
            shareButton
            Button("Save image", action: save)
                .buttonStyle(.vessSecondary)
                .disabled(image == nil || isSaving)
                .accessibilityIdentifier("strength.share.save")
            // Its line is always kept, so the dock (and the card's scale
            // above it) doesn't change when the outcome appears.
            (saveMessage ?? Text(verbatim: " "))
                .vessTextStyle(.bodyS)
                .foregroundStyle(VESSColor.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .opacity(saveMessage == nil ? 0 : 1)
                .accessibilityHidden(saveMessage == nil)
                .accessibilityIdentifier("strength.share.saved")
        }
    }

    /// The card as it will be exported: dark, at a fixed text size. Transparent
    /// sits on a sunken backdrop here only, so its white text stays readable.
    private var preview: some View {
        StrengthShareCard(content: content, isTransparent: isTransparent, cornerRadius: VESSRadius.large)
            .padding(isTransparent ? VESSSpacing.xs : 0)
            .background {
                if isTransparent {
                    RoundedRectangle(cornerRadius: VESSRadius.large, style: .continuous)
                        .fill(VESSColor.sunken)
                }
            }
            // The card's fill matches the sheet's in Dark; the hairline sets it apart (R08). Preview only.
            .overlay(RoundedRectangle(cornerRadius: VESSRadius.large, style: .continuous).strokeBorder(VESSColor.divider))
            .environment(\.colorScheme, .dark)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(StrengthShareCard.spokenLabel(content))
            .accessibilityIdentifier("strength.share.card")
    }

    @ViewBuilder
    private var shareButton: some View {
        if let image {
            ShareLink(item: image, preview: SharePreview(Text("Workout"), image: Image(uiImage: image.uiImage))) {
                Text("Share")
            }
            .buttonStyle(.vessPrimary)
            .accessibilityIdentifier("strength.share.share")
        } else {
            Button("Share") {}
                .buttonStyle(.vessPrimary)
                .disabled(true)
                .accessibilityIdentifier("strength.share.share")
        }
    }

    private func save() {
        guard let image, !isSaving else { return }
        isSaving = true
        Task {
            let outcome = await WorkoutImageSaver.save(image.png)
            isSaving = false
            switch outcome {
            case .saved:
                haptics.play(.success)
                saveMessage = Text("Saved to Photos.")
            case .denied:
                showDenied = true
            case .failed:
                saveMessage = Text("Couldn't save the image. Try again.")
            }
        }
    }
}

/// The R08 card: the wordmark, then "WEDNESDAY · LOWER BODY", the minutes,
/// Volume, Sets and Exercises, and the new best if there is one. Fixed at
/// 270 × 480 pt (9 : 16), so the image is the same on every iPhone.
struct StrengthShareCard: View {
    static let size = CGSize(width: 270, height: 480)

    let content: ShareCardContent
    let isTransparent: Bool
    var cornerRadius: CGFloat = 0

    private var display: StrengthDisplay { StrengthDisplay(unit: content.unit) }
    /// Transparent goes on the user's photo: every line in the main text colour.
    private var secondary: Color { isTransparent ? VESSColor.text : VESSColor.secondaryText }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            UMEVAWordmark(width: 96)
                .foregroundStyle(VESSColor.text)
            Spacer(minLength: VESSSpacing.lg)
            Text("\(Text(content.date, format: .dateTime.weekday(.wide))) · \(content.title)")
                .vessTextStyle(.labelCaps)
                .foregroundStyle(secondary)
                .lineLimit(2)
            HStack(alignment: .firstTextBaseline, spacing: VESSSpacing.xs) {
                Text(verbatim: "\(content.minutes)")
                    .vessTextStyle(.displayL)
                    .foregroundStyle(VESSColor.text)
                Text("min")
                    .vessTextStyle(.bodyM)
                    .foregroundStyle(secondary)
            }
            .padding(.top, VESSSpacing.xs)
            VStack(spacing: VESSSpacing.xs) {
                row(Text("Volume"), Self.volume(content))
                row(Text("Sets"), "\(content.setCount)")
                row(Text("Exercises"), "\(content.exerciseCount)")
            }
            .padding(.top, VESSSpacing.md)
            if !content.exercises.isEmpty {
                exerciseList
                    .padding(.top, VESSSpacing.md)
            }
            if let best = content.newBest {
                VESSTag(text: Self.newBestText(best, display: display), tone: .positive)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.top, VESSSpacing.md)
            }
        }
        .padding(VESSSpacing.lg)
        .frame(width: Self.size.width, height: Self.size.height, alignment: .leading)
        .background {
            if !isTransparent {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).fill(VESSColor.card)
            }
        }
        // The same size in the image whatever the text size setting.
        .dynamicTypeSize(.large)
    }

    /// "3 × Back squat" with the best set on the right, at most
    /// `ShareCardContent.maxExerciseLines` lines; long names truncate.
    private var exerciseList: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
            ForEach(Array(content.listedExercises.enumerated()), id: \.offset) { _, exercise in
                HStack(alignment: .firstTextBaseline, spacing: VESSSpacing.sm) {
                    Text("\(exercise.setCount) × \(exercise.name)",
                         comment: "Workout share card: an exercise's done sets and its name, such as 3 × Bench press.")
                        .vessTextStyle(.bodyS)
                        .foregroundStyle(VESSColor.text)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Spacer(minLength: 0)
                    if let load = exercise.bestSet.flatMap(display.load) {
                        Text(verbatim: load)
                            .vessTextStyle(.bodyS)
                            .monospacedDigit()
                            .foregroundStyle(secondary)
                            .lineLimit(1)
                            .layoutPriority(1)
                    }
                }
            }
            if content.moreExerciseCount > 0 {
                Text("\(content.moreExerciseCount) more exercises",
                     comment: "Workout share card: the exercises not listed, such as 3 more exercises.")
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(secondary)
                    .lineLimit(1)
            }
        }
    }

    private func row(_ title: Text, _ value: String) -> some View {
        HStack {
            title
                .vessTextStyle(.bodyS)
                .foregroundStyle(secondary)
            Spacer(minLength: VESSSpacing.md)
            Text(verbatim: value)
                .vessTextStyle(.numberS)
                .foregroundStyle(VESSColor.text)
        }
    }

    /// "8 420 kg", whole; "—" for bodyweight sets without a body weight.
    static func volume(_ content: ShareCardContent) -> String {
        guard let volume = content.volume else { return "—" }
        return VESSFormat.number(volume, fractionLength: 0...0) + VESSFormat.unitSpace + String(localized: StrengthDisplay(unit: content.unit).unitTitle)
    }

    /// "New best · Back squat 100 kg × 5" (shown in caps).
    static func newBestText(_ best: ShareCardContent.NewBest, display: StrengthDisplay) -> Text {
        let digits = display.unit == .kilograms ? 0...2 : 0...1
        let weight = VESSFormat.number(best.weight, fractionLength: digits) + VESSFormat.unitSpace + String(localized: display.unitTitle)
        return Text("New best · \(best.exerciseName) \(weight) × \(best.reps)")
    }

    /// "Wednesday, Lower body, 52 minutes, volume 8 420 kg, 18 sets, 5 exercises, new best: Back squat 100 kg × 5".
    static func spokenLabel(_ content: ShareCardContent) -> Text {
        var parts = [
            Text(content.date, format: .dateTime.weekday(.wide)),
            Text(verbatim: content.title),
            content.minutes < 1 ? Text("less than a minute") : Text("\(content.minutes) minutes"),
            content.volume == nil ? Text("Volume, bodyweight") : Text("Volume \(volume(content))"),
            Text("\(content.setCount) sets"),
            Text("\(content.exerciseCount) exercises"),
        ]
        if let best = content.newBest {
            parts.append(newBestText(best, display: StrengthDisplay(unit: content.unit)))
        }
        return parts.dropFirst().reduce(parts[0]) { Text("\($0), \($1)") }
    }
}

/// The card as a PNG for the share sheet: transparent keeps its alpha.
struct WorkoutShareImage: Transferable {
    let png: Data
    let uiImage: UIImage

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { $0.png }
            .suggestedFileName("UMEVA workout.png")
    }

    /// At 3×; dark whatever the appearance; clear behind Transparent.
    @MainActor
    static func render(_ content: ShareCardContent, transparent: Bool) -> WorkoutShareImage? {
        let renderer = ImageRenderer(content: StrengthShareCard(content: content, isTransparent: transparent)
            .environment(\.colorScheme, .dark))
        renderer.scale = 3
        renderer.isOpaque = !transparent
        guard let image = renderer.uiImage, let png = image.pngData() else { return nil }
        return WorkoutShareImage(png: png, uiImage: image)
    }
}

/// Save image: Photos with add-only access, asked once by iOS; a denial is
/// reported, not asked again. PNG data, so a transparent card stays transparent.
nonisolated enum WorkoutImageSaver {
    enum Outcome: Sendable {
        case saved, denied, failed
    }

    static func save(_ png: Data) async -> Outcome {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { return .denied }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetCreationRequest.forAsset().addResource(with: .photo, data: png, options: nil)
            }
            return .saved
        } catch {
            return .failed
        }
    }
}

#if DEBUG
extension ShareCardContent {
    /// R08's demo: Wednesday, Lower body, 52 min, 8 420 kg, 18 sets, 7
    /// exercises (so the card shows "3 more exercises"), a new best of
    /// 100 kg × 5 on the back squat.
    static func demo(now: Date, unit: WeightUnit = .kilograms) -> ShareCardContent {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        // The Wednesday of this week, or the last one.
        let back = (calendar.component(.weekday, from: today) - 4 + 7) % 7
        let wednesday = calendar.date(byAdding: .day, value: -back, to: today) ?? today
        let start = wednesday.addingTimeInterval(7 * 3_600)
        let squatSet = SetEntry(index: 2, weightKg: 100, reps: 5, isDone: true)
        func line(_ id: String, _ name: String, sets: Int, best: SetEntry? = nil, isNewBest: Bool = false) -> WorkoutSummary.ExerciseLine {
            .init(exerciseId: id, name: name, setCount: sets, bestSet: best,
                  bestEstimatedOneRepMax: best.flatMap { StrengthRules.estimatedOneRepMax($0, bodyWeightKg: nil) }, isNewBest: isNewBest)
        }
        func best(_ kg: Double, _ reps: Int) -> SetEntry { SetEntry(index: 1, weightKg: kg, reps: reps, isDone: true) }
        let summary = WorkoutSummary(sessionId: UUID(), title: "Lower body", date: start, duration: 52 * 60, totalVolumeKg: 8_420, setCount: 18, totalSetCount: 18, exercises: [
            line("back-squat", "Back squat", sets: 4, best: squatSet, isNewBest: true),
            line("romanian-deadlift", "Romanian deadlift", sets: 3, best: best(80, 8)),
            line("walking-lunge", "Walking lunge", sets: 3, best: best(20, 10)),
            line("leg-press", "Leg press", sets: 2, best: best(160, 10)),
            line("leg-extension", "Leg extension", sets: 2, best: best(50, 12)),
            line("hip-thrust", "Hip thrust", sets: 2, best: best(100, 10)),
            line("standing-calf-raise", "Standing calf raise", sets: 2, best: best(60, 12)),
        ])
        return ShareCardContent(summary: summary, unit: unit)
    }
}

/// `-strengthShareDemo`: R08 in the profile's unit (`-strengthUnit lb`).
struct StrengthShareDemoSheet: View {
    @Environment(LocalStore.self) private var store

    var body: some View {
        StrengthShareSheet(content: .demo(now: AppClock.now, unit: store.profile?.strengthWeightUnit ?? .kilograms))
    }
}

#Preview("Share workout") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            StrengthShareSheet(content: .demo(now: AppClock.now))
        }
        .preferredColorScheme(.dark)
}
#endif

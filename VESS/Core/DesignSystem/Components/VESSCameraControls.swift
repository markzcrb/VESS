import SwiftUI

/// The camera's shutter row pieces (Add › Photo, Pantry › Scan receipt):
/// labels for the caller's own `Button` or `PhotosPicker`, so each screen
/// keeps its actions, states and identifiers.

/// The round shutter: a filled circle in a ring, 72 pt (84 with the ring).
struct VESSCameraShutter: View {
    var body: some View {
        Circle()
            .fill(VESSColor.accentFill)
            .frame(width: VESSSize.cameraShutter, height: VESSSize.cameraShutter)
            .overlay(Circle().strokeBorder(VESSColor.borderStrong, lineWidth: 4).padding(-6))
    }
}

/// A round side button beside the shutter, such as the photo library.
struct VESSCameraSideButton: View {
    let title: LocalizedStringResource
    let systemImage: String

    var body: some View {
        Label(title: { Text(title) }, icon: { Image(systemName: systemImage) })
            .labelStyle(.iconOnly)
            .font(.title3)
            .foregroundStyle(VESSColor.text)
            .frame(width: VESSSize.addButton, height: VESSSize.addButton)
            .background(VESSColor.fill, in: Circle())
    }
}

#Preview("Camera controls") {
    HStack {
        VESSCameraSideButton(title: "Photos", systemImage: "photo.on.rectangle")
        Spacer()
        VESSCameraShutter()
        Spacer()
        Color.clear.frame(width: VESSSize.addButton, height: VESSSize.addButton)
    }
    .padding(VESSSpacing.screenInset)
    .background(VESSColor.background)
    .preferredColorScheme(.dark)
}

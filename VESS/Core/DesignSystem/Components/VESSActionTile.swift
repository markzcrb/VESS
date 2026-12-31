import SwiftUI

/// ActionTile (Wave 8, `pantry-top-tiles.png`): a solid card that starts
/// something, such as Pantry's Scan barcode and Scan receipt. A large
/// filled symbol top left, a bold title and a secondary line under it.
/// Tiles sit in a `VESSActionTileGroup`, side by side with the card gap
/// and of one height; at accessibility sizes they stack. While `isBusy`
/// (a check before the action opens) a spinner takes the symbol's place
/// and the tile can't be tapped again.
struct VESSActionTile: View {
    let title: Text
    let subtitle: Text
    let systemImage: String
    var isBusy = false
    let action: () -> Void

    @ScaledMetric(relativeTo: .title2) private var iconSize = VESSSize.actionTileIcon

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: VESSRadius.card, style: .continuous)
    }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: VESSSpacing.sm) {
                Group {
                    if isBusy {
                        ProgressView()
                    } else {
                        Image(systemName: systemImage)
                            .resizable()
                            .scaledToFit()
                    }
                }
                .frame(width: iconSize, height: iconSize)
                .foregroundStyle(VESSColor.text)
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                    title
                        .vessTextStyle(.rowCardTitle)
                        .foregroundStyle(VESSColor.text)
                    subtitle
                        .vessTextStyle(.rowCardSubtitle)
                        .foregroundStyle(VESSColor.secondaryText)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(VESSSpacing.md)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(shape.fill(VESSColor.card).vessElevation())
            .contentShape(shape)
        }
        .buttonStyle(.vessPress)
        .disabled(isBusy)
        // Title and subtitle read as one label: a hint can be turned off.
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        // Disabled while checking: VoiceOver says why.
        .accessibilityValue(isBusy ? Text("Checking…") : Text(verbatim: ""))
    }
}

/// Two or more `VESSActionTile`s: side by side, `VESSRowCard.gap` apart and
/// as tall as the tallest; stacked at accessibility sizes.
struct VESSActionTileGroup<Content: View>: View {
    @ViewBuilder let content: Content

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: VESSRowCard.gap))
            : AnyLayout(HStackLayout(alignment: .top, spacing: VESSRowCard.gap))
        layout { content }
            .fixedSize(horizontal: false, vertical: true)
    }
}

#Preview("Action tiles") {
    VESSActionTileGroup {
        VESSActionTile(title: Text(verbatim: "Scan barcode"), subtitle: Text(verbatim: "One item at a time"), systemImage: "barcode.viewfinder") {}
        VESSActionTile(title: Text(verbatim: "Scan receipt"), subtitle: Text(verbatim: "Several items from one photo"), systemImage: "doc.viewfinder.fill") {}
    }
    .padding(VESSSpacing.screenInset)
    .frame(maxHeight: .infinity, alignment: .top)
    .background(VESSColor.background)
    .preferredColorScheme(.dark)
}

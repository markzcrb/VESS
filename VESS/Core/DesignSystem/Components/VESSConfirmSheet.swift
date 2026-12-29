import SwiftUI

/// A confirmation as a small floating sheet: a symbol, a large leading title,
/// one calm line of context, the action and a way back. Replaces
/// `confirmationDialog`, which iOS may show as a popover without its cancel
/// button. Swiping it down is the same as the way back.
///
///     .vessConfirmSheet(
///         isPresented: $confirmsFinish,
///         systemImage: "flag.checkered",
///         title: "Finish workout?",
///         message: "Sets you haven't checked aren't saved.",
///         confirmTitle: "Finish",
///         action: save
///     )
///
/// The action runs once the sheet has gone, so it can present or dismiss
/// something else safely.
struct VESSConfirmSheet: View {
    enum Role {
        /// `.vessPrimary`.
        case standard
        /// `.vessDestructive`: the action deletes or discards something.
        case destructive
    }

    let systemImage: String
    let title: LocalizedStringResource
    let message: LocalizedStringResource
    let confirmTitle: LocalizedStringResource
    var cancelTitle: LocalizedStringResource = "Keep going"
    var role: Role = .standard
    var confirmIdentifier = "confirmSheet.confirm"
    var cancelIdentifier = "confirmSheet.cancel"
    let onConfirm: () -> Void
    let onCancel: () -> Void

    @State private var contentHeight: CGFloat = 0

    var body: some View {
        ScrollView {
            content
                .vessMeasuresFloatingSheet($contentHeight)
        }
        .scrollBounceBehavior(.basedOnSize)
        .vessFloatingSheetBackground()
        // Sized to the content; taller than the screen (AX5) it stops at
        // the large detent and scrolls. A floating glass sheet on iOS 26.
        .vessFloatingSheet("confirm.\(title.key)", contentHeight: contentHeight)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: VESSSpacing.xl) {
            VESSFloatingSheetHeader(title: title, message: message, systemImage: systemImage)

            VStack(spacing: VESSSpacing.sm) {
                Button(action: onConfirm) { Text(confirmTitle) }
                    .buttonStyle(role == .destructive ? .vessDestructive : .vessPrimary)
                    .accessibilityIdentifier(confirmIdentifier)
                Button(action: onCancel) { Text(cancelTitle) }
                    .buttonStyle(.vessSecondary)
                    .accessibilityIdentifier(cancelIdentifier)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, VESSSpacing.screenInset)
        .padding(.top, VESSSpacing.xxl)
        .padding(.bottom, VESSSpacing.md)
    }
}

extension View {
    /// Presents `VESSConfirmSheet`. `action` runs after the sheet has closed;
    /// "Keep going" or a swipe down closes it without running anything.
    func vessConfirmSheet(
        isPresented: Binding<Bool>,
        systemImage: String,
        title: LocalizedStringResource,
        message: LocalizedStringResource,
        confirmTitle: LocalizedStringResource,
        cancelTitle: LocalizedStringResource = "Keep going",
        role: VESSConfirmSheet.Role = .standard,
        confirmIdentifier: String = "confirmSheet.confirm",
        cancelIdentifier: String = "confirmSheet.cancel",
        action: @escaping () -> Void
    ) -> some View {
        modifier(VESSConfirmSheetModifier(
            isPresented: isPresented,
            sheet: { onConfirm, onCancel in
                VESSConfirmSheet(
                    systemImage: systemImage, title: title, message: message,
                    confirmTitle: confirmTitle, cancelTitle: cancelTitle, role: role,
                    confirmIdentifier: confirmIdentifier, cancelIdentifier: cancelIdentifier,
                    onConfirm: onConfirm, onCancel: onCancel
                )
            },
            action: action
        ))
    }
}

private struct VESSConfirmSheetModifier: ViewModifier {
    @Binding var isPresented: Bool
    let sheet: (_ onConfirm: @escaping () -> Void, _ onCancel: @escaping () -> Void) -> VESSConfirmSheet
    let action: () -> Void

    @State private var confirmed = false

    func body(content: Content) -> some View {
        content.sheet(isPresented: $isPresented, onDismiss: {
            guard confirmed else { return }
            confirmed = false
            action()
        }) {
            sheet({
                confirmed = true
                isPresented = false
            }, {
                isPresented = false
            })
        }
    }
}

#if DEBUG
#Preview("Finish") {
    Color.clear
        .vessConfirmSheet(
            isPresented: .constant(true),
            systemImage: "flag.checkered",
            title: "Finish workout?",
            message: "Sets you haven't checked aren't saved.",
            confirmTitle: "Finish"
        ) {}
        .preferredColorScheme(.dark)
}

#Preview("Discard, Light") {
    Color.clear
        .vessConfirmSheet(
            isPresented: .constant(true),
            systemImage: "trash",
            title: "Discard this workout?",
            message: "No set is checked yet, so there is nothing to save.",
            confirmTitle: "Discard",
            role: .destructive
        ) {}
        .preferredColorScheme(.light)
}
#endif

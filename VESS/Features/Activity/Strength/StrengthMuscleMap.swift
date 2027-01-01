import SwiftUI

/// W01's muscle map: an original, simplified body, front and back, drawn
/// from rounded shapes, with the muscle groups this session trained in the
/// activity hue and the rest in the neutral track. Groups come from the
/// exercise library (`MuscleGroup`); "Full body" lights every group
/// softly. Static: fills change without animation. One VoiceOver element
/// that names the trained groups.
struct StrengthMuscleMap: View {
    /// Groups with at least one done working set this session.
    let trained: Set<MuscleGroup>

    var body: some View {
        HStack(alignment: .top, spacing: VESSSpacing.sm) {
            StrengthMuscleFigure(side: .front, trained: trained)
            StrengthMuscleFigure(side: .back, trained: trained)
        }
        .frame(maxHeight: VESSSize.muscleFigure)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.spokenLabel(trained))
    }

    /// "Muscles trained: chest, arms and shoulders", or "No muscles trained yet".
    static func spokenLabel(_ trained: Set<MuscleGroup>) -> Text {
        let names = MuscleGroup.allCases.filter(trained.contains).map { String(localized: $0.title) }
        guard !names.isEmpty else { return Text("No muscles trained yet") }
        return Text("Muscles trained: \(names.formatted(.list(type: .and)))",
                    comment: "W01 muscle map for VoiceOver, such as Muscles trained: chest, arms and shoulders.")
    }
}

/// One side of the body in a 100 × 220 box, scaled to fit.
private struct StrengthMuscleFigure: View {
    enum Side { case front, back }

    let side: Side
    let trained: Set<MuscleGroup>

    /// The drawing's own box; the figure keeps this aspect ratio.
    private static let box = CGSize(width: 100, height: 220)

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / Self.box.width, size.height / Self.box.height)
            let origin = CGPoint(x: (size.width - Self.box.width * scale) / 2, y: (size.height - Self.box.height * scale) / 2)
            for part in StrengthBodyPart.parts(side) {
                let rect = CGRect(x: origin.x + part.rect.minX * scale, y: origin.y + part.rect.minY * scale,
                                  width: part.rect.width * scale, height: part.rect.height * scale)
                let path = part.isRound
                    ? Path(ellipseIn: rect)
                    : Path(roundedRect: rect, cornerRadius: min(rect.width, rect.height) * 0.42, style: .continuous)
                context.fill(path, with: .color(color(for: part.group)))
            }
        }
        .aspectRatio(Self.box.width / Self.box.height, contentMode: .fit)
    }

    /// The hue for a trained group, softer when only "Full body" trained it,
    /// and the neutral track for the rest and for head, hands and feet.
    private func color(for group: MuscleGroup?) -> Color {
        guard let group else { return VESSColor.chartTrack }
        if trained.contains(group) { return VESSColor.activity }
        if trained.contains(.fullBody) { return VESSColor.activity.opacity(0.45) }
        return VESSColor.chartTrack
    }
}

/// A shape of the simplified body: a muscle group's region, or (no group)
/// head, neck, hips, hands and feet.
private struct StrengthBodyPart {
    let rect: CGRect
    let group: MuscleGroup?
    var isRound = false

    init(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ group: MuscleGroup?, round: Bool = false) {
        rect = CGRect(x: x, y: y, width: width, height: height)
        self.group = group
        isRound = round
    }

    /// Mirrored left and right around the centre line (x = 50).
    private static func pair(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ group: MuscleGroup?,
                             round: Bool = false) -> [StrengthBodyPart] {
        [StrengthBodyPart(x, y, width, height, group, round: round),
         StrengthBodyPart(100 - x - width, y, width, height, group, round: round)]
    }

    static func parts(_ side: StrengthMuscleFigure.Side) -> [StrengthBodyPart] {
        // Shared outline: head, neck, shoulders, arms, hands, lower legs, feet.
        let common: [StrengthBodyPart] = [StrengthBodyPart(38, 2, 24, 26, nil, round: true),
                                          StrengthBodyPart(44, 27, 12, 9, nil)]
            + pair(18, 36, 17, 17, .shoulders, round: true)
            + pair(14, 54, 12, 30, .arms)
            + pair(10, 86, 11, 30, .arms)
            + pair(9, 118, 11, 10, nil, round: true)
            + pair(35, 168, 13, 38, .legs)
            + pair(34, 207, 14, 8, nil, round: true)
        switch side {
        case .front:
            return common
                + pair(31, 37, 18, 22, .chest)
                + [StrengthBodyPart(35, 61, 30, 38, .core),
                   StrengthBodyPart(34, 101, 32, 12, nil)]
                + pair(33, 115, 16, 51, .legs)
        case .back:
            return common
                + [StrengthBodyPart(37, 35, 26, 10, .back)]
                + pair(30, 47, 19, 36, .back)
                + [StrengthBodyPart(37, 85, 26, 14, .core)]
                + pair(33, 101, 16, 17, .legs)
                + pair(33, 120, 16, 46, .legs)
        }
    }
}

#if DEBUG
#Preview("Muscle map") {
    VStack(spacing: VESSSpacing.xl) {
        StrengthMuscleMap(trained: [.chest, .arms, .shoulders])
        StrengthMuscleMap(trained: [.back, .legs, .core])
        StrengthMuscleMap(trained: [.fullBody])
        StrengthMuscleMap(trained: [])
    }
    .padding()
    .background(VESSColor.card)
}
#endif

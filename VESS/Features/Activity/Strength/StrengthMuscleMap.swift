import SwiftUI

/// W01's muscle map: an original anatomical outline, front and back, drawn
/// from smooth paths, with the muscle groups this session trained in the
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

/// One side of the body in a 100 × 220 box, scaled to fit: a smooth
/// outline with the muscle regions inside it, each with a hairline edge.
private struct StrengthMuscleFigure: View {
    enum Side { case front, back }

    let side: Side
    let trained: Set<MuscleGroup>

    /// The drawing's own box; the figure keeps this aspect ratio.
    private static let box = CGSize(width: 100, height: 220)

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / Self.box.width, size.height / Self.box.height)
            let fit = CGAffineTransform(translationX: (size.width - Self.box.width * scale) / 2,
                                        y: (size.height - Self.box.height * scale) / 2)
                .scaledBy(x: scale, y: scale)
            let edge = StrokeStyle(lineWidth: VESSSize.hairline, lineJoin: .round)
            let outline = StrengthBodyOutline.silhouette.applying(fit)
            context.fill(outline, with: .color(VESSColor.chartTrack))
            for region in StrengthBodyOutline.regions(side) {
                let path = region.path.applying(fit)
                context.fill(path, with: .color(color(for: region.group)))
                context.stroke(path, with: .color(VESSColor.borderStrong), style: edge)
            }
            context.stroke(StrengthBodyOutline.details(side).applying(fit), with: .color(VESSColor.borderStrong), style: edge)
            context.stroke(outline, with: .color(VESSColor.borderStrong), style: edge)
        }
        .aspectRatio(Self.box.width / Self.box.height, contentMode: .fit)
    }

    /// The hue for a trained group, softer when only "Full body" trained it,
    /// and the neutral track for the rest.
    private func color(for group: MuscleGroup) -> Color {
        if trained.contains(group) { return VESSColor.activity }
        if trained.contains(.fullBody) { return VESSColor.muscleFullBody }
        return VESSColor.chartTrack
    }
}

/// The body's paths in the 100 × 220 box. Each shape is drawn for the
/// figure's left half and mirrored around the centre line (x = 50).
private enum StrengthBodyOutline {
    struct Region {
        let group: MuscleGroup
        let path: Path
    }

    private static let mirror = CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: 100, ty: 0)

    /// Both halves; `joined` merges them into one shape where the muscle
    /// crosses the centre line (trapezius, lower back), so no seam shows.
    private static func mirrored(joined: Bool = false, _ half: Path) -> Path {
        if joined { return half.union(half.applying(mirror)) }
        var path = half
        path.addPath(half.applying(mirror))
        return path
    }

    /// Lines drawn over the regions, such as the ab segments.
    static func details(_ side: StrengthMuscleFigure.Side) -> Path {
        guard side == .front else { return Path() }
        return mirrored(Path { p in
            for y: CGFloat in [71, 81, 91] {
                p.move(to: CGPoint(x: 38.8, y: y + 0.5))
                p.addQuadCurve(to: CGPoint(x: 49, y: y), control: CGPoint(x: 44, y: y - 1.5))
            }
        })
    }

    /// Head, neck, arms, torso and legs as one continuous outline.
    static let silhouette: Path = {
        let half = Path { p in
            p.move(to: CGPoint(x: 50, y: 2))
            // Head and jaw, neck.
            p.addCurve(to: CGPoint(x: 41.5, y: 13), control1: CGPoint(x: 45, y: 2), control2: CGPoint(x: 41.5, y: 6.5))
            p.addCurve(to: CGPoint(x: 45.5, y: 25), control1: CGPoint(x: 41.5, y: 19), control2: CGPoint(x: 43, y: 23))
            p.addLine(to: CGPoint(x: 45.5, y: 30))
            // Trapezius slope, shoulder cap.
            p.addCurve(to: CGPoint(x: 30, y: 37), control1: CGPoint(x: 40, y: 33), control2: CGPoint(x: 35, y: 34))
            p.addCurve(to: CGPoint(x: 20.5, y: 51), control1: CGPoint(x: 24, y: 39), control2: CGPoint(x: 20.5, y: 44))
            // Upper arm, forearm, hand.
            p.addCurve(to: CGPoint(x: 17.5, y: 83), control1: CGPoint(x: 20, y: 63), control2: CGPoint(x: 17.5, y: 73))
            p.addCurve(to: CGPoint(x: 13, y: 114), control1: CGPoint(x: 15.5, y: 95), control2: CGPoint(x: 13.5, y: 106))
            p.addCurve(to: CGPoint(x: 12, y: 128), control1: CGPoint(x: 10.5, y: 118), control2: CGPoint(x: 10.5, y: 124))
            p.addCurve(to: CGPoint(x: 19, y: 127), control1: CGPoint(x: 14, y: 132), control2: CGPoint(x: 18, y: 131))
            p.addCurve(to: CGPoint(x: 20.5, y: 115), control1: CGPoint(x: 20, y: 123), control2: CGPoint(x: 20.5, y: 119))
            p.addCurve(to: CGPoint(x: 27.5, y: 86), control1: CGPoint(x: 23.5, y: 104), control2: CGPoint(x: 27, y: 94))
            p.addCurve(to: CGPoint(x: 31, y: 58), control1: CGPoint(x: 29.5, y: 76), control2: CGPoint(x: 31, y: 66))
            // Flank, waist, hip.
            p.addCurve(to: CGPoint(x: 34, y: 94), control1: CGPoint(x: 32, y: 72), control2: CGPoint(x: 34, y: 84))
            p.addCurve(to: CGPoint(x: 30.5, y: 114), control1: CGPoint(x: 33.5, y: 102), control2: CGPoint(x: 30.5, y: 107))
            // Thigh, knee, calf, ankle, foot.
            p.addCurve(to: CGPoint(x: 33.5, y: 162), control1: CGPoint(x: 29.5, y: 132), control2: CGPoint(x: 31.5, y: 150))
            p.addCurve(to: CGPoint(x: 32.5, y: 186), control1: CGPoint(x: 33.5, y: 170), control2: CGPoint(x: 31.5, y: 178))
            p.addCurve(to: CGPoint(x: 38, y: 208), control1: CGPoint(x: 33.5, y: 196), control2: CGPoint(x: 37, y: 202))
            p.addCurve(to: CGPoint(x: 36.5, y: 215), control1: CGPoint(x: 36.5, y: 210.5), control2: CGPoint(x: 35, y: 213))
            p.addLine(to: CGPoint(x: 46, y: 216))
            p.addCurve(to: CGPoint(x: 45, y: 206), control1: CGPoint(x: 46.5, y: 212), control2: CGPoint(x: 45, y: 209))
            // Inner calf, inner thigh.
            p.addCurve(to: CGPoint(x: 45.5, y: 166), control1: CGPoint(x: 45.5, y: 192), control2: CGPoint(x: 47, y: 176))
            p.addCurve(to: CGPoint(x: 49, y: 123), control1: CGPoint(x: 45, y: 150), control2: CGPoint(x: 48, y: 132))
            p.addLine(to: CGPoint(x: 50, y: 121))
            p.closeSubpath()
        }
        return half.union(half.applying(mirror))
    }()

    static func regions(_ side: StrengthMuscleFigure.Side) -> [Region] {
        switch side {
        case .front: front
        case .back: back
        }
    }

    private static let front: [Region] = [
        Region(group: .back, path: mirrored(Path { p in // Trapezius above the collarbone.
            p.move(to: CGPoint(x: 45.5, y: 31.5))
            p.addCurve(to: CGPoint(x: 33, y: 37.5), control1: CGPoint(x: 41, y: 34), control2: CGPoint(x: 37, y: 35.5))
            p.addCurve(to: CGPoint(x: 46, y: 38), control1: CGPoint(x: 38, y: 39), control2: CGPoint(x: 43, y: 39))
            p.closeSubpath()
        })),
        Region(group: .shoulders, path: mirrored(deltoid)),
        Region(group: .chest, path: mirrored(Path { p in
            p.move(to: CGPoint(x: 49, y: 40))
            p.addCurve(to: CGPoint(x: 33.5, y: 41.5), control1: CGPoint(x: 43, y: 39.5), control2: CGPoint(x: 37, y: 40))
            p.addCurve(to: CGPoint(x: 31.5, y: 55), control1: CGPoint(x: 32, y: 45), control2: CGPoint(x: 31, y: 50))
            p.addCurve(to: CGPoint(x: 49, y: 58), control1: CGPoint(x: 37, y: 60), control2: CGPoint(x: 44, y: 60))
            p.closeSubpath()
        })),
        Region(group: .arms, path: mirrored(upperArm)), // Biceps.
        Region(group: .arms, path: mirrored(forearm)),
        Region(group: .core, path: mirrored(Path { p in // Abs.
            p.move(to: CGPoint(x: 49, y: 61))
            p.addLine(to: CGPoint(x: 39, y: 61.5))
            p.addCurve(to: CGPoint(x: 38.5, y: 97), control1: CGPoint(x: 38.5, y: 74), control2: CGPoint(x: 38, y: 88))
            p.addCurve(to: CGPoint(x: 49, y: 108), control1: CGPoint(x: 41, y: 102), control2: CGPoint(x: 46, y: 106))
            p.closeSubpath()
        })),
        Region(group: .core, path: mirrored(Path { p in // Obliques.
            p.move(to: CGPoint(x: 33, y: 60))
            p.addCurve(to: CGPoint(x: 34.5, y: 92), control1: CGPoint(x: 33.5, y: 72), control2: CGPoint(x: 34.5, y: 84))
            p.addLine(to: CGPoint(x: 37, y: 96))
            p.addCurve(to: CGPoint(x: 37.5, y: 62), control1: CGPoint(x: 36.5, y: 84), control2: CGPoint(x: 37, y: 70))
            p.closeSubpath()
        })),
        Region(group: .legs, path: mirrored(Path { p in // Quads.
            p.move(to: CGPoint(x: 32, y: 115))
            p.addCurve(to: CGPoint(x: 35, y: 158), control1: CGPoint(x: 30.5, y: 132), control2: CGPoint(x: 32, y: 148))
            p.addCurve(to: CGPoint(x: 44.5, y: 159), control1: CGPoint(x: 38, y: 162), control2: CGPoint(x: 42, y: 162))
            p.addCurve(to: CGPoint(x: 48, y: 125), control1: CGPoint(x: 46, y: 146), control2: CGPoint(x: 47.5, y: 134))
            p.addCurve(to: CGPoint(x: 32, y: 115), control1: CGPoint(x: 42, y: 119), control2: CGPoint(x: 36, y: 114))
            p.closeSubpath()
        })),
        Region(group: .legs, path: mirrored(Path { p in // Shins and calves.
            p.move(to: CGPoint(x: 34.5, y: 170))
            p.addCurve(to: CGPoint(x: 38.5, y: 203), control1: CGPoint(x: 33, y: 182), control2: CGPoint(x: 35.5, y: 195))
            p.addLine(to: CGPoint(x: 44, y: 203))
            p.addCurve(to: CGPoint(x: 45, y: 170), control1: CGPoint(x: 44.5, y: 190), control2: CGPoint(x: 46, y: 180))
            p.addCurve(to: CGPoint(x: 34.5, y: 170), control1: CGPoint(x: 42, y: 166), control2: CGPoint(x: 37, y: 166))
            p.closeSubpath()
        })),
    ]

    private static let back: [Region] = [
        Region(group: .back, path: mirrored(joined: true, Path { p in // Trapezius.
            p.move(to: CGPoint(x: 50, y: 28))
            p.addLine(to: CGPoint(x: 46, y: 30.5))
            p.addCurve(to: CGPoint(x: 33, y: 38), control1: CGPoint(x: 41, y: 34), control2: CGPoint(x: 37, y: 36))
            p.addCurve(to: CGPoint(x: 50, y: 72), control1: CGPoint(x: 40, y: 44), control2: CGPoint(x: 46, y: 58))
            p.closeSubpath()
        })),
        Region(group: .shoulders, path: mirrored(deltoid)),
        Region(group: .back, path: mirrored(Path { p in // Upper back.
            p.move(to: CGPoint(x: 33.5, y: 41))
            p.addCurve(to: CGPoint(x: 31.5, y: 55), control1: CGPoint(x: 32, y: 46), control2: CGPoint(x: 31.5, y: 50))
            p.addCurve(to: CGPoint(x: 43.5, y: 58), control1: CGPoint(x: 35, y: 58), control2: CGPoint(x: 40, y: 59))
            p.addCurve(to: CGPoint(x: 33.5, y: 41), control1: CGPoint(x: 40, y: 52), control2: CGPoint(x: 37, y: 45))
            p.closeSubpath()
        })),
        Region(group: .back, path: mirrored(Path { p in // Lats.
            p.move(to: CGPoint(x: 31.5, y: 58))
            p.addCurve(to: CGPoint(x: 35, y: 92), control1: CGPoint(x: 32.5, y: 72), control2: CGPoint(x: 34.5, y: 84))
            p.addCurve(to: CGPoint(x: 48.5, y: 84), control1: CGPoint(x: 40, y: 90), control2: CGPoint(x: 45, y: 88))
            p.addCurve(to: CGPoint(x: 45, y: 62), control1: CGPoint(x: 48.5, y: 76), control2: CGPoint(x: 47, y: 67))
            p.addCurve(to: CGPoint(x: 31.5, y: 58), control1: CGPoint(x: 40, y: 61), control2: CGPoint(x: 35, y: 60))
            p.closeSubpath()
        })),
        Region(group: .core, path: mirrored(joined: true, Path { p in // Lower back.
            p.move(to: CGPoint(x: 50, y: 87))
            p.addCurve(to: CGPoint(x: 35.5, y: 95), control1: CGPoint(x: 44, y: 91), control2: CGPoint(x: 40, y: 94))
            p.addCurve(to: CGPoint(x: 35, y: 104), control1: CGPoint(x: 35, y: 98), control2: CGPoint(x: 35, y: 101))
            p.addCurve(to: CGPoint(x: 50, y: 103), control1: CGPoint(x: 40, y: 102), control2: CGPoint(x: 45, y: 102))
            p.closeSubpath()
        })),
        Region(group: .arms, path: mirrored(upperArm)), // Triceps.
        Region(group: .arms, path: mirrored(forearm)),
        Region(group: .legs, path: mirrored(Path { p in // Glutes.
            p.move(to: CGPoint(x: 49, y: 106))
            p.addCurve(to: CGPoint(x: 33, y: 108), control1: CGPoint(x: 43, y: 105), control2: CGPoint(x: 37, y: 105))
            p.addCurve(to: CGPoint(x: 32, y: 122), control1: CGPoint(x: 31.5, y: 112), control2: CGPoint(x: 31, y: 118))
            p.addCurve(to: CGPoint(x: 49, y: 127), control1: CGPoint(x: 36, y: 129), control2: CGPoint(x: 44, y: 130))
            p.closeSubpath()
        })),
        Region(group: .legs, path: mirrored(Path { p in // Hamstrings.
            p.move(to: CGPoint(x: 32, y: 127))
            p.addCurve(to: CGPoint(x: 35, y: 160), control1: CGPoint(x: 31, y: 140), control2: CGPoint(x: 32.5, y: 152))
            p.addCurve(to: CGPoint(x: 45, y: 160), control1: CGPoint(x: 38, y: 163), control2: CGPoint(x: 42, y: 163))
            p.addCurve(to: CGPoint(x: 48, y: 131), control1: CGPoint(x: 46.5, y: 148), control2: CGPoint(x: 48, y: 139))
            p.addCurve(to: CGPoint(x: 32, y: 127), control1: CGPoint(x: 42, y: 133), control2: CGPoint(x: 36, y: 132))
            p.closeSubpath()
        })),
        Region(group: .legs, path: mirrored(Path { p in // Calves.
            p.move(to: CGPoint(x: 34.5, y: 166))
            p.addCurve(to: CGPoint(x: 37.5, y: 196), control1: CGPoint(x: 32, y: 176), control2: CGPoint(x: 33.5, y: 190))
            p.addCurve(to: CGPoint(x: 45, y: 194), control1: CGPoint(x: 40, y: 199), control2: CGPoint(x: 43, y: 198))
            p.addCurve(to: CGPoint(x: 45.5, y: 167), control1: CGPoint(x: 46.5, y: 184), control2: CGPoint(x: 47, y: 173))
            p.addCurve(to: CGPoint(x: 34.5, y: 166), control1: CGPoint(x: 42, y: 163), control2: CGPoint(x: 37, y: 163))
            p.closeSubpath()
        })),
    ]

    /// The shoulder cap, the same front and back.
    private static let deltoid = Path { p in
        p.move(to: CGPoint(x: 31, y: 38.5))
        p.addCurve(to: CGPoint(x: 21.5, y: 51), control1: CGPoint(x: 25.5, y: 40), control2: CGPoint(x: 21.5, y: 45))
        p.addCurve(to: CGPoint(x: 27.5, y: 58), control1: CGPoint(x: 22.5, y: 55), control2: CGPoint(x: 24.5, y: 58))
        p.addCurve(to: CGPoint(x: 33, y: 43.5), control1: CGPoint(x: 30.5, y: 54), control2: CGPoint(x: 32, y: 48))
        p.closeSubpath()
    }

    /// Biceps on the front, triceps on the back.
    private static let upperArm = Path { p in
        p.move(to: CGPoint(x: 23, y: 57))
        p.addCurve(to: CGPoint(x: 20, y: 79), control1: CGPoint(x: 21, y: 63), control2: CGPoint(x: 20, y: 72))
        p.addCurve(to: CGPoint(x: 27, y: 82), control1: CGPoint(x: 22, y: 83), control2: CGPoint(x: 25, y: 84))
        p.addCurve(to: CGPoint(x: 30, y: 61), control1: CGPoint(x: 29, y: 74), control2: CGPoint(x: 30.5, y: 66))
        p.addCurve(to: CGPoint(x: 23, y: 57), control1: CGPoint(x: 28, y: 59), control2: CGPoint(x: 25, y: 58))
        p.closeSubpath()
    }

    private static let forearm = Path { p in
        p.move(to: CGPoint(x: 18, y: 87))
        p.addCurve(to: CGPoint(x: 14, y: 112), control1: CGPoint(x: 16, y: 96), control2: CGPoint(x: 14.5, y: 105))
        p.addLine(to: CGPoint(x: 20, y: 113))
        p.addCurve(to: CGPoint(x: 26.5, y: 88), control1: CGPoint(x: 23, y: 103), control2: CGPoint(x: 26, y: 95))
        p.addCurve(to: CGPoint(x: 18, y: 87), control1: CGPoint(x: 24, y: 85), control2: CGPoint(x: 20, y: 85))
        p.closeSubpath()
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

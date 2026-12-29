import SwiftUI
import UIKit

/// A country's flag in the `flag-style.svg` shape: 5:4, continuous corners
/// 1/6 of its height, a faint dark inner border and a faint light along the
/// top inside edge. The artwork is flag-icons (MIT, `Redesign/docs/THIRD-PARTY.md`);
/// a code without a bundled flag shows the shape alone. Decorative: the
/// country's name is always text beside it.
struct VESSFlag: View {
    /// ISO 3166-1 alpha-2, either case ("DE", "cz").
    let code: String
    var width: CGFloat = VESSFlagSize.small

    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let width = width * min(scale, VESSFlagSize.maxScale)
        let height = width / VESSFlagSize.aspectRatio
        let line = max(height * VESSFlagSize.lineFraction, 1 / displayScale)
        let shape = RoundedRectangle(cornerRadius: height * VESSFlagSize.cornerFraction, style: .continuous)
        let inner = shape.inset(by: line)

        Group {
            if let assetName {
                Image(assetName)
                    .resizable()
                    .scaledToFill()
            } else {
                VESSColor.fill
            }
        }
        .frame(width: width, height: height)
        .clipShape(shape)
        .overlay {
            // The inner edge's top less itself moved down a line: a sliver
            // that follows the corners, as in the reference.
            inner.subtracting(inner.offset(y: line))
                .fill(VESSColor.flagHighlight)
        }
        .overlay { shape.strokeBorder(VESSColor.flagBorder, lineWidth: line) }
        .accessibilityHidden(true)
    }

    private var assetName: String? {
        let name = "flag-\(code.lowercased())"
        if let known = Self.assetExists[name] { return known ? name : nil }
        let exists = UIImage(named: name) != nil
        Self.assetExists[name] = exists
        return exists ? name : nil
    }

    /// Whether a flag asset exists, looked up once per code: the country
    /// picker redraws ~250 rows while scrolling and searching.
    private static var assetExists: [String: Bool] = [:]
}

#if DEBUG
#Preview("Flags") {
    VStack(alignment: .leading, spacing: VESSSpacing.md) {
        HStack(spacing: VESSSpacing.sm) {
            // White-heavy flags show the border; QO has no flag (placeholder).
            ForEach(["CZ", "DE", "JP", "PL", "GB", "BR", "QO"], id: \.self) { VESSFlag(code: $0) }
        }
        HStack(spacing: VESSSpacing.sm) {
            ForEach(["SK", "FR", "US"], id: \.self) { VESSFlag(code: $0, width: 60) }
        }
    }
    .padding()
    .background(VESSColor.background)
}
#endif

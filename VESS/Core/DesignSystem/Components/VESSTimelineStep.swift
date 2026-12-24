import SwiftUI

/// One step of a vertical timeline: a symbol in a fixed circle, a title and
/// a detail line. A hairline runs from each circle down to the next one, so
/// the steps read as one sequence. The current step is tinted with the link
/// accent; later steps stay quiet.
struct VESSTimelineStep: View {
    let systemImage: String
    let title: Text
    let detail: Text
    var isCurrent = false
    /// The last step draws no line below its circle.
    var isLast = false

    @ScaledMetric(relativeTo: .body) private var mark = VESSSize.timelineMark

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: VESSSpacing.sm) {
            circle
            VStack(alignment: .leading, spacing: VESSSpacing.xxs) {
                title
                    .vessTextStyle(.bodyMStrong)
                    .foregroundStyle(VESSColor.text)
                detail
                    .vessTextStyle(.bodyS)
                    .foregroundStyle(VESSColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.bottom, isLast ? 0 : VESSSpacing.md)
        // The line fills the row below the circle, including the gap to the
        // next step, so it stays joined at every text size.
        .background(alignment: .topLeading) {
            if !isLast {
                Rectangle()
                    .fill(VESSColor.borderStrong)
                    .frame(width: VESSSize.hairline)
                    .padding(.top, mark)
                    .frame(width: mark)
                    .accessibilityHidden(true)
            }
        }
    }

    private var circle: some View {
        Image(systemName: systemImage)
            .resizable()
            .scaledToFit()
            .fontWeight(isCurrent ? .semibold : .regular)
            .frame(width: mark / 2, height: mark / 2)
            .foregroundStyle(isCurrent ? VESSColor.accent : VESSColor.tertiaryText)
            .frame(width: mark, height: mark)
            .background(Circle().fill(isCurrent ? VESSColor.accentSoft : VESSColor.fill))
            // The title's first line sits level with the circle's centre.
            .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + $0.height * 0.2 }
            .accessibilityHidden(true)
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 0) {
        VESSTimelineStep(systemImage: "lock.open", title: Text(verbatim: "Today"),
                         detail: Text(verbatim: "Full UMEVA+, nothing charged"), isCurrent: true)
        VESSTimelineStep(systemImage: "bell", title: Text(verbatim: "In 5 days"),
                         detail: Text(verbatim: "We remind you the trial is ending"))
        VESSTimelineStep(systemImage: "checkmark.seal", title: Text(verbatim: "In 7 days"),
                         detail: Text(verbatim: "€39.99 a year starts, unless you cancel"), isLast: true)
    }
    .padding(VESSSpacing.screenInset)
    .background(VESSColor.background)
}

import SwiftUI

/// "To dinner ⌄ · Today · 19:30" at the top of Food and Quick add: the meal
/// is a menu so it can change without leaving. At accessibility sizes the
/// time goes under it.
struct AddMealSelector: View {
    @Binding var meal: MealType
    let day: Date
    var calendar: Calendar = .current

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: VESSSpacing.xxs))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
        let time = meal.logTime(on: day, calendar: calendar)
        layout {
            Menu {
                Picker("Meal", selection: $meal) {
                    ForEach(MealType.dayOrder) { meal in
                        Text(meal.title).tag(meal)
                    }
                }
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: VESSSpacing.xs) {
                    Text(meal.toTitle)
                        .vessTextStyle(.titleL)
                        .fixedSize(horizontal: false, vertical: true)
                    Image(systemName: "chevron.down")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(VESSColor.secondaryText)
                }
                .foregroundStyle(VESSColor.text)
                .frame(minHeight: VESSHitTarget.minimum)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(Text("Meal: \(Text(meal.title))"))
            .accessibilityIdentifier("mealPicker")
            if !dynamicTypeSize.isAccessibilitySize {
                Spacer(minLength: VESSSpacing.sm)
            }
            Group {
                if calendar.isDate(day, inSameDayAs: AppClock.now) {
                    Text("Today · \(VESSFormat.time(time))")
                } else {
                    Text("\(day, format: .dateTime.weekday(.abbreviated).day().month(.abbreviated)) · \(VESSFormat.time(time))")
                }
            }
            .vessTextStyle(.bodyS)
            .foregroundStyle(VESSColor.secondaryText)
        }
    }
}

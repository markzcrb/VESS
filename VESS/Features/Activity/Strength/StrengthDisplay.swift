import Foundation
import SwiftUI

/// How W01 shows strength numbers: weights in the profile's unit (stored in
/// kilograms), "BW" for bodyweight, "70 × 8" for a set. Formatting only.
struct StrengthDisplay {
    let unit: WeightUnit

    init(unit: WeightUnit?) {
        self.unit = unit ?? .kilograms
    }

    /// The weight column's header: "kg" or "lb" (shown as tracked caps).
    var unitTitle: LocalizedStringResource {
        unit == .kilograms ? "kg" : "lb"
    }

    /// "72,5" in the profile's unit, without the unit.
    func weight(_ kilograms: Double) -> String {
        VESSFormat.number(unit.display(fromKilograms: kilograms), fractionLength: unit == .kilograms ? 0...2 : 0...1)
    }

    /// "72,5 kg" or "160 lb".
    func weightWithUnit(_ kilograms: Double) -> String {
        weight(kilograms) + VESSFormat.unitSpace + String(localized: unitTitle)
    }

    /// A whole e1RM with its unit: "94 kg".
    func estimate(_ kilograms: Double) -> String {
        VESSFormat.number(unit.display(fromKilograms: kilograms), fractionLength: 0...0) + VESSFormat.unitSpace + String(localized: unitTitle)
    }

    /// What the user typed, in kilograms; `nil` when empty or not a number.
    func kilograms(fromTyped text: String) -> Double? {
        VESSFormat.number(from: text).map(unit.kilograms(fromDisplay:))
    }

    /// The Previous column: "70 × 8", "BW × 9".
    func previous(_ set: SetEntry) -> String {
        let weight = set.weightKg.map(weight) ?? String(localized: "BW", comment: "Bodyweight, in the strength set table. Keep it two or three letters.")
        return "\(weight) × \(set.reps)"
    }

    /// "1:12" or "1:02:15".
    static func clock(_ seconds: TimeInterval) -> String {
        let duration = Duration.seconds(max(0, seconds.rounded(.down)))
        return seconds >= 3600
            ? duration.formatted(.time(pattern: .hourMinuteSecond))
            : duration.formatted(.time(pattern: .minuteSecond))
    }
}

/// The protein card under the session: today's protein against the target,
/// from the day's totals (`DaySummary`). `nil` without a protein target.
struct StrengthProteinNote {
    let eatenGrams: Double
    let targetGrams: Double
    /// From 15:00 the next meal is dinner; before then, "a meal".
    let isDinnerNext: Bool

    /// A meal's worth: the suggestion never asks for more than this at once.
    static let mealGrams = 40.0

    init?(profile: UserProfile?, entries: [FoodLogEntry], drinks: [HydrationLog], now: Date, calendar: Calendar) {
        guard let profile, profile.nutritionTargets.proteinGrams > 0 else { return nil }
        let summary = DaySummary(entries: entries, hydrationLogs: drinks, targets: profile.nutritionTargets,
                                 waterTargetMilliliters: profile.waterTargetMilliliters, day: now, now: now, calendar: calendar)
        eatenGrams = summary.consumed.proteinGrams
        targetGrams = profile.nutritionTargets.proteinGrams
        isDinnerNext = calendar.component(.hour, from: now) >= 15
    }

    var text: Text {
        let eaten = VESSFormat.grams(eatenGrams)
        let target = VESSFormat.grams(targetGrams)
        let remaining = targetGrams - eatenGrams
        guard remaining >= 5 else {
            return Text("\(eaten) of \(target) g so far. You're at today's protein target.")
        }
        // Rounded to 5 g, and never more than a meal's worth.
        let suggested = min((remaining / 5).rounded() * 5, Self.mealGrams)
        let grams = VESSFormat.grams(max(suggested, 5))
        switch (remaining > Self.mealGrams + 5, isDinnerNext) {
        case (true, true):
            return Text("\(eaten) of \(target) g so far. A dinner with about \(grams) g of protein gets you closer to your target.")
        case (true, false):
            return Text("\(eaten) of \(target) g so far. A meal with about \(grams) g of protein gets you closer to your target.")
        case (false, true):
            return Text("\(eaten) of \(target) g so far. A dinner with about \(grams) g of protein gets you close to your target.")
        case (false, false):
            return Text("\(eaten) of \(target) g so far. A meal with about \(grams) g of protein gets you close to your target.")
        }
    }
}

extension MuscleGroup {
    var title: LocalizedStringResource {
        switch self {
        case .chest: "Chest"
        case .back: "Back"
        case .legs: "Legs"
        case .shoulders: "Shoulders"
        case .arms: "Arms"
        case .core: "Core"
        case .fullBody: "Full body"
        }
    }
}

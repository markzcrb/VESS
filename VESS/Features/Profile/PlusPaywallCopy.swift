import Foundation

/// The daily AI limits in words: "30 a day"; UMEVA+ photo and menu
/// estimates "Up to 30 a day", the real cap, never "unlimited". The
/// numbers come from `UMEVAPlusLimits` (or the server's, once known).
enum PlusLimitCopy {
    /// "30 a day".
    static func perDay(_ count: Int) -> String {
        String(localized: "\(count) a day")
    }

    /// "Up to 30 a day": UMEVA+ photo and menu estimates.
    static func upTo(_ count: Int) -> String {
        String(localized: "Up to \(count) a day")
    }

    /// A tier's photo and menu estimates: "Up to 30 a day" with UMEVA+, "1 a day" free.
    static func photo(_ tier: UMEVAPlusLimits.Tier) -> String {
        tier == UMEVAPlusLimits.plus ? upTo(tier.photoEstimates) : perDay(tier.photoEstimates)
    }
}

/// P02's words for one plan, from its price as StoreKit formats it and its
/// trial (`nil` when the plan has none or the user isn't eligible), so no
/// price or trial length is ever written into the copy.
struct PlusPlanCopy: Equatable {
    enum Billing: Equatable { case yearly, monthly }

    let billing: Billing
    /// "39,99 €", from `Product.displayPrice`.
    let price: String
    let trial: PlusPricing.Trial?

    /// "7 days free, then 39,99 € a year"; none without a trial.
    var trialLine: String? {
        guard let trial else { return nil }
        return switch billing {
        case .yearly: Self.inflected("^[\(trial.days) day](inflect: true) free, then \(price) a year")
        case .monthly: Self.inflected("^[\(trial.days) day](inflect: true) free, then \(price) a month")
        }
    }

    /// Under the card's price: "7 days free, then billed yearly", or
    /// "Billed yearly" without a trial.
    var periodLine: String {
        switch (billing, trial) {
        case (.yearly, let trial?): Self.inflected("^[\(trial.days) day](inflect: true) free, then billed yearly")
        case (.yearly, nil): String(localized: "Billed yearly")
        case (.monthly, let trial?): Self.inflected("^[\(trial.days) day](inflect: true) free, then billed monthly")
        case (.monthly, nil): String(localized: "Billed monthly")
        }
    }

    /// After the card's price: "/year".
    var priceSuffix: String {
        billing == .yearly ? String(localized: "/year") : String(localized: "/month")
    }

    /// The suffix as VoiceOver reads it: "per year".
    var spokenPriceSuffix: String {
        billing == .yearly ? String(localized: "per year") : String(localized: "per month")
    }

    /// The plain line under the button, with the full price per period and
    /// that it renews (App Review 3.1.2, next to the button):
    /// "7 days free, then 39,99 € a year. Renews automatically.", or without
    /// a trial "39,99 € a year. Renews automatically.".
    var summaryLine: String {
        switch (billing, trial) {
        case (.yearly, let trial?):
            Self.inflected("^[\(trial.days) day](inflect: true) free, then \(price) a year. Renews automatically.")
        case (.yearly, nil):
            String(localized: "\(price) a year. Renews automatically.")
        case (.monthly, let trial?):
            Self.inflected("^[\(trial.days) day](inflect: true) free, then \(price) a month. Renews automatically.")
        case (.monthly, nil):
            String(localized: "\(price) a month. Renews automatically.")
        }
    }

    /// "Start free trial", or without one "Subscribe for 39,99 €/year"
    /// (the price as StoreKit formats it).
    var buttonTitle: String {
        guard trial == nil else { return String(localized: "Start free trial") }
        return switch billing {
        case .yearly: String(localized: "Subscribe for \(price)/year")
        case .monthly: String(localized: "Subscribe for \(price)/month")
        }
    }

    /// "Billed yearly after the trial. Cancel any time in Settings."
    var billingLine: String {
        switch (billing, trial != nil) {
        case (.yearly, true): String(localized: "Billed yearly after the trial. Cancel any time in Settings.")
        case (.yearly, false): String(localized: "Billed yearly. Cancel any time in Settings.")
        case (.monthly, true): String(localized: "Billed monthly after the trial. Cancel any time in Settings.")
        case (.monthly, false): String(localized: "Billed monthly. Cancel any time in Settings.")
        }
    }

    /// The renewal terms the App Store requires (3.1.2): length, price and
    /// that it renews automatically.
    var renewalTerms: String {
        switch (billing, trial) {
        case (.yearly, let trial?):
            Self.inflected("Free for ^[\(trial.days) day](inflect: true), then \(price) a year. Renews automatically unless you cancel at least 24 hours before the trial or the year ends.")
        case (.yearly, nil):
            String(localized: "\(price) a year. Renews automatically unless you cancel at least 24 hours before the year ends.")
        case (.monthly, let trial?):
            Self.inflected("Free for ^[\(trial.days) day](inflect: true), then \(price) a month. Renews automatically unless you cancel at least 24 hours before the trial or the month ends.")
        case (.monthly, nil):
            String(localized: "\(price) a month. Renews automatically unless you cancel at least 24 hours before the month ends.")
        }
    }

    /// The fine print under the button.
    var disclosure: String { "\(billingLine) \(renewalTerms)" }

    /// "Save 52 %": the percent in the storefront's format, like the prices.
    static func savingBadge(_ percent: Int, locale: Locale) -> String {
        let formatted = (Double(percent) / 100).formatted(.percent.precision(.fractionLength(0)).locale(locale))
        return String(localized: "Save \(formatted)")
    }

    /// "1 day" and "3 days" from one string (automatic grammar agreement).
    static func inflected(_ value: String.LocalizationValue) -> String {
        String(AttributedString(localized: value).characters)
    }
}

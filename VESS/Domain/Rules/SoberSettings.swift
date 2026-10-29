import Foundation

/// Sober's privacy settings (You › Privacy). Both are off by default.
nonisolated enum SoberSettings {
    /// "Share Sober with Coach".
    static let shareWithCoachKey = "sober.shareWithCoach"
    /// The consent version the user agreed to when turning sharing on.
    static let consentVersionKey = "sober.coachConsentVersion"
    /// Raised when what Coach gets changes; sharing then asks again.
    static let consentVersion = 1
    /// "Lock Sober with Face ID".
    static let lockKey = "sober.lockWithFaceID"

    /// On only with the current consent.
    static var sharesWithCoach: Bool {
        let defaults = UserDefaults.standard
        return defaults.bool(forKey: shareWithCoachKey) && defaults.integer(forKey: consentVersionKey) == consentVersion
    }

    static func setSharesWithCoach(_ on: Bool) {
        let defaults = UserDefaults.standard
        defaults.set(on, forKey: shareWithCoachKey)
        defaults.set(on ? consentVersion : 0, forKey: consentVersionKey)
    }
}

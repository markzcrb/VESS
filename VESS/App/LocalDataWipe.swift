import Foundation

/// "Delete all data" and "Delete account and all data": the store (Sober
/// included), the Keychain session, the cached plan answer and URL cache,
/// where you shop, cached prices, saved product checks, every AI consent, every scheduled or delivered reminder, and the profile's
/// iCloud copy. With no profile left, the app starts again at B02.
enum LocalDataWipe {
    /// Every `UserDefaults` key the app writes, except Appearance (a display
    /// setting, not data). Consent toggles, AI counts, last-used choices.
    static let defaultsKeys: [String] = [
        ShoppingLocation.countryKey, ShoppingLocation.legacyCityKey, PlanStore.cacheKey,
        SoberSettings.shareWithCoachKey, SoberSettings.consentVersionKey, SoberSettings.lockKey,
        CoachSettings.shareCycleKey, "coach.promptRotation",
        "coach.remaining", "coach.remainingDay", "photo.remaining", "photo.remainingDay",
        "chef.remaining", "chef.remainingDay", "photo.mode",
        AddSheet.lastTypeKey, AddSheet.lastTypeAtKey, "drink.lastPreset", "drink.lastSizes",
        HealthDataStore.accessKey, PlusWelcomeLedger.key,
    ]

    static func run(store: LocalStore, consent: AIConsentStore, reminders: ReminderService, mirror: ProfileMirror, prices: PriceStore, account: AccountStore) throws {
        try store.deleteAllData()
        consent.revokeAll()
        reminders.removeAll()
        reminders.mealRemindersOn = false
        mirror.clear()
        defaultsKeys.forEach { UserDefaults.standard.removeObject(forKey: $0) }
        prices.clear()
        prices.isHidden = false
        account.signOutOnThisDevice()
        URLCache.shared.removeAllCachedResponses()
        // Saved product checks are a record of what was scanned.
        ProductCheckCache().clear()
        SwapCandidateCache().clear()
    }
}

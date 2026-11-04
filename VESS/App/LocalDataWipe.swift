import Foundation

/// "Delete all data" and "Delete account and all data": the store (Sober
/// included), the Keychain session, the cached plan answer and URL cache,
/// where you shop, cached prices, saved product checks, every AI consent, every scheduled or delivered reminder, and the profile's
/// iCloud copy. With no profile left, the app starts again at B02.
enum LocalDataWipe {
    static func run(store: LocalStore, consent: AIConsentStore, reminders: ReminderService, mirror: ProfileMirror, prices: PriceStore, account: AccountStore) throws {
        try store.deleteAllData()
        consent.revokeAll()
        reminders.removeAll()
        mirror.clear()
        // Where you shop is kept outside the store.
        UserDefaults.standard.removeObject(forKey: ShoppingLocation.countryKey)
        UserDefaults.standard.removeObject(forKey: ShoppingLocation.legacyCityKey)
        prices.clear()
        prices.isHidden = false
        account.signOutOnThisDevice()
        UserDefaults.standard.removeObject(forKey: PlanStore.cacheKey)
        URLCache.shared.removeAllCachedResponses()
        // Saved product checks are a record of what was scanned.
        ProductCheckCache().clear()
        SwapCandidateCache().clear()
    }
}

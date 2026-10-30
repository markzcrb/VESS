import Foundation

/// "Delete all data" and "Delete account and all data": the store, where
/// you shop, cached prices, every AI consent, every scheduled or delivered reminder, and the profile's
/// iCloud copy. With no profile left, the app starts again at B02.
enum LocalDataWipe {
    static func run(store: LocalStore, consent: AIConsentStore, reminders: ReminderService, mirror: ProfileMirror, prices: PriceStore) throws {
        try store.deleteAllData()
        consent.revokeAll()
        reminders.removeAll()
        mirror.clear()
        // Where you shop is kept outside the store.
        UserDefaults.standard.removeObject(forKey: ShoppingLocation.countryKey)
        UserDefaults.standard.removeObject(forKey: ShoppingLocation.legacyCityKey)
        prices.clear()
        prices.isHidden = false
    }
}

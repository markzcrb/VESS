import Foundation
import SwiftUI
import Testing
@testable import VESS

/// Release audit 3.9 and 3.12.
@MainActor
@Suite("Security audit")
struct SecurityAuditTests {
    private func suite() -> UserDefaults {
        let name = "SecurityAuditTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test("Delete all data signs out on this iPhone and clears the store, prices, where you shop and the cached plan")
    func wipe() throws {
        let defaults = suite()
        let config = SupabaseConfig(url: URL(string: "https://example.supabase.co")!, publishableKey: "pk", appleSignInEnabled: false)
        let sessions = MemorySessionStore(AIMockTransport.session)
        let account = AccountStore(config: config, transport: ScriptedTransport([]), store: sessions)
        let store = try LocalStore.inMemory()
        try store.saveProfile(MockData(now: .now, calendar: .current).profile)
        let prices = PriceStore(account: account, usda: GenericFoodDatabase(), defaults: defaults, country: { "SK" })
        UserDefaults.standard.set("SK", forKey: ShoppingLocation.countryKey)
        UserDefaults.standard.set(Data("{}".utf8), forKey: PlanStore.cacheKey)
        SoberSettings.setSharesWithCoach(true)
        let written = ["sober.lockWithFaceID", "coach.shareCycle", "coach.remaining", "coach.remainingDay", "photo.remaining",
                       "photo.remainingDay", "chef.remaining", "chef.remainingDay", "add.lastType", "add.lastTypeAt",
                       "drink.lastPreset", "drink.lastSizes", "health.didRequestAccess"]
        written.forEach { UserDefaults.standard.set("x", forKey: $0) }
        let reminders = ReminderService(center: nil, defaults: defaults)
        reminders.mealRemindersOn = true
        let swaps = SwapCandidateCache()
        swaps.store([], category: "en:breakfast-cereals", countryTag: "en:slovakia", now: .now)
        #expect(swaps.products(category: "en:breakfast-cereals", countryTag: "en:slovakia", now: .now) != nil)
        #expect(account.isSignedIn)

        // A strength session left open.
        let strength = StrengthSessionEngine(store: store)
        strength.start(title: "Upper body")
        #expect(store.activeWorkoutSession != nil)

        try LocalDataWipe.run(store: store, consent: AIConsentStore(defaults: defaults), reminders: reminders,
                              mirror: ProfileMirror(storage: nil), prices: prices, account: account, undo: FoodLogUndo(), strength: strength)
        // It's gone from memory too, so no later edit saves it back.
        #expect(strength.session == nil)
        strength.setSessionNote("after the wipe")
        #expect(store.activeWorkoutSession == nil)

        #expect(!account.isSignedIn && sessions.load() == nil, "The Keychain session is gone")
        #expect(store.profile == nil, "Next launch starts at onboarding")
        #expect(UserDefaults.standard.string(forKey: ShoppingLocation.countryKey) == nil)
        #expect(UserDefaults.standard.data(forKey: PlanStore.cacheKey) == nil)
        #expect(prices.cache.isEmpty)
        #expect(!SoberSettings.sharesWithCoach, "Share Sober with Coach is off after a wipe")
        #expect(UserDefaults.standard.object(forKey: SoberSettings.shareWithCoachKey) == nil)
        #expect(UserDefaults.standard.object(forKey: SoberSettings.consentVersionKey) == nil)
        for key in written { #expect(UserDefaults.standard.object(forKey: key) == nil, "\(key) survives the wipe") }
        #expect(!reminders.mealRemindersOn)
        #expect(!FileManager.default.fileExists(atPath: swaps.directory.path), "Saved swap candidates are gone")
    }

    @Test("Delete all data runs a swiped delete still waiting before the erase, and drops the Undo toast without running it")
    func wipeFlushesSwipeAndUndo() throws {
        let defaults = suite()
        let config = SupabaseConfig(url: URL(string: "https://example.supabase.co")!, publishableKey: "pk", appleSignInEnabled: false)
        let account = AccountStore(config: config, transport: ScriptedTransport([]), store: MemorySessionStore(AIMockTransport.session))
        let store = try LocalStore.inMemory()
        try store.saveProfile(MockData(now: .now, calendar: .current).profile)
        let prices = PriceStore(account: account, usda: GenericFoodDatabase(), defaults: defaults, country: { "SK" })
        let pending = VESSSwipePendingActions(notificationCenter: NotificationCenter(), deadline: .seconds(60))
        var swipeRanBeforeErase: Bool?
        _ = pending.add { swipeRanBeforeErase = store.profile != nil }
        let undo = FoodLogUndo(isVoiceOverRunning: { false })
        var undoRan = false
        undo.showDeleted(Text("Deleted Oat porridge")) { _ in undoRan = true }

        try LocalDataWipe.run(store: store, consent: AIConsentStore(defaults: defaults), reminders: ReminderService(center: nil, defaults: defaults),
                              mirror: ProfileMirror(storage: nil), prices: prices, account: account, undo: undo, strength: StrengthSessionEngine(store: store), pendingSwipes: pending)

        #expect(swipeRanBeforeErase == true, "The pending delete ran, before the store was erased")
        #expect(pending.count == 0)
        #expect(undo.item == nil, "No Undo is left to write erased data back")
        try undo.undo(in: store)
        #expect(!undoRan)
    }

    @Test("Every purpose string the app's protected APIs need is in Info.plist (App Store validation asks for Health's update string too)")
    func purposeStrings() {
        let info = Bundle.main.infoDictionary ?? [:]
        for key in ["NSHealthShareUsageDescription", "NSHealthUpdateUsageDescription", "NSCameraUsageDescription", "NSFaceIDUsageDescription"] {
            let value = info[key] as? String ?? ""
            #expect(!value.isEmpty, "\(key) is missing")
            #expect(!value.contains("VESS"), "\(key) names the old app")
        }
    }

    @Test("Health is read-only: every authorization request shares nothing")
    func healthReadOnly() throws {
        // Read from the repo, so on the simulator only (the phone has no sources).
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        guard let source = try? String(contentsOf: root.appending(path: "VESS/Services/HealthKit/HealthService.swift"), encoding: .utf8) else { return }
        let calls = source.components(separatedBy: "toShare:").dropFirst()
        #expect(calls.count >= 2)
        for call in calls { #expect(call.hasPrefix(" [],"), "toShare must be empty: \(call.prefix(40))") }
    }

    @Test("AI Chef's request limits what was typed: names to 80 characters, at most 50 don't-eat entries")
    func chefLimits() {
        let long = String(repeating: "a", count: 500)
        let item = InventoryItem(id: UUID(), name: long, quantity: 1, unit: .piece, purchaseDate: nil, expirationDate: nil,
                                 category: .other, location: .pantry, notes: nil, status: .available, reminderSnoozedUntil: nil)
        let preferences = NutritionPreferences(avoidIngredients: (0..<200).map { "\($0)" + long })
        let request = ChefRequest.make(pantry: [item], mustUse: [item], meal: .dinner, goal: nil, servings: 2, onlyWhatIHave: false,
                                       preferences: preferences, allergies: [], proteinGapGrams: nil, locale: "en", now: .now, calendar: .current)
        #expect(request.pantry.allSatisfy { $0.name.count == InputLimits.itemName })
        #expect(request.mustUse.allSatisfy { $0.count == InputLimits.itemName })
        #expect(request.avoid.count == InputLimits.avoidCount && request.avoid.allSatisfy { $0.count <= InputLimits.itemName })
    }
}

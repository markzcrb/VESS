import Foundation

/// The receipt-scan request: the prepared JPEG (`PhotoPreparation`) and the
/// language for the names. Nothing else leaves the iPhone.
nonisolated struct ReceiptScanRequest: Encodable, Sendable {
    let imageBase64: String
    let mediaType = "image/jpeg"
    let locale: String

    enum CodingKeys: String, CodingKey {
        case imageBase64 = "image_base64"
        case mediaType = "media_type"
        case locale
    }

    init(jpeg: Data, locale: String) {
        imageBase64 = jpeg.base64EncodedString()
        self.locale = locale
    }
}

/// What the server found: food and drink items only, and the photo
/// estimates left today (receipts share that limit). Decoded leniently: a
/// malformed item is skipped, not the whole answer.
nonisolated struct ReceiptScanResponse: Decodable, Equatable, Sendable {
    struct Item: Equatable, Sendable {
        let name: String
        let quantity: Double?
        let unit: String?
    }

    let items: [Item]
    let remaining: Int?

    private enum CodingKeys: String, CodingKey { case items, remaining }
    /// One element of `items`. Its init never throws, so one malformed
    /// element (not an object, a wrong type) can't fail the whole array.
    private struct RawItem: Decodable {
        let name: String?
        let quantity: Double?
        let unit: String?

        private enum CodingKeys: String, CodingKey { case name, quantity, unit }
        init(from decoder: Decoder) {
            guard let c = try? decoder.container(keyedBy: CodingKeys.self) else {
                name = nil; quantity = nil; unit = nil
                return
            }
            name = try? c.decodeIfPresent(String.self, forKey: .name)
            // A number, or a numeric string ("1.5", "1,5").
            quantity = (try? c.decodeIfPresent(Double.self, forKey: .quantity))
                ?? (try? c.decodeIfPresent(String.self, forKey: .quantity)).flatMap { text in
                    Double(text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: "."))
                }
            unit = try? c.decodeIfPresent(String.self, forKey: .unit)
        }
    }

    init(items: [Item], remaining: Int?) {
        self.items = items
        self.remaining = remaining
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let raw = (try? c.decodeIfPresent([RawItem].self, forKey: .items)) ?? []
        items = raw.compactMap { raw in
            let name = (raw.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { return nil }
            return Item(name: String(name.prefix(ReceiptScanRules.maxNameLength)),
                        quantity: ReceiptScanRules.clamp(raw.quantity), unit: raw.unit)
        }
        .prefix(ReceiptScanRules.maxItems)
        .map { $0 }
        remaining = try? c.decodeIfPresent(Int.self, forKey: .remaining)
    }
}

/// Sends a receipt photo once through UMEVA's server (`receipt-scan`).
/// The photo is made smaller and stripped of metadata first, as for food photos.
@MainActor
enum ReceiptScanClient {
    static func scan(_ photo: Data, account: AccountStore) async throws -> ReceiptScanResponse {
        let jpeg = await Task.detached(priority: .userInitiated) { PhotoPreparation.jpeg(from: photo) }.value
        guard let jpeg else { throw BackendError.badRequest("bad_image") }
        return try await account.callFunction("receipt-scan", body: ReceiptScanRequest(jpeg: jpeg, locale: CoachRequest.locale))
    }
}

/// Turns the server's items into editable pantry rows.
nonisolated enum ReceiptScanRules {
    static let maxItems = 60
    static let maxNameLength = 60
    static let maxQuantity = 10_000.0

    /// A positive, finite amount up to 10 000, else `nil`.
    static func clamp(_ quantity: Double?) -> Double? {
        guard let quantity, quantity.isFinite, quantity > 0 else { return nil }
        return min(quantity, maxQuantity)
    }

    static func unit(_ raw: String?) -> QuantityUnit {
        switch raw?.lowercased() {
        case "g": .gram
        case "kg": .kilogram
        case "ml": .milliliter
        case "l": .liter
        case "pack": .pack
        default: .piece
        }
    }

    /// One row per item, included, 1 piece when the amount isn't known.
    static func rows(from response: ReceiptScanResponse) -> [ReceiptItemDraft] {
        response.items.map { item in
            ReceiptItemDraft(name: item.name, quantityText: VESSFormat.quantity(item.quantity ?? 1),
                             unit: item.quantity == nil ? .piece : unit(item.unit), location: .fridge)
        }
    }
}

/// A found item while it's reviewed; nothing is in the pantry yet.
nonisolated struct ReceiptItemDraft: Identifiable, Equatable, Sendable {
    let id = UUID()
    var name: String
    var quantityText: String
    var unit: QuantityUnit
    var location: StorageLocation
    var isIncluded = true

    /// The pantry item, or `nil` while the name is empty or the amount invalid.
    func inventoryItem(now: Date) -> InventoryItem? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isIncluded, !trimmed.isEmpty,
              let quantity = VESSFormat.number(from: quantityText), quantity > 0, quantity <= 100_000
        else { return nil }
        // The draft's id, so a retried Add updates the same item instead of adding it twice.
        return InventoryItem(
            id: id, name: trimmed, quantity: quantity, unit: unit,
            purchaseDate: now, expirationDate: nil,
            category: .other, location: location, notes: nil,
            status: .available, reminderSnoozedUntil: nil
        )
    }
}

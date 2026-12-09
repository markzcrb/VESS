import Foundation
import SwiftData

// SwiftData records for on-device storage.
//
// Each record keeps the fields needed for querying (id, date) as columns and
// the full domain value as JSON in `payload`. The domain types stay plain
// value types with no persistence dependency, and the same Codable form will
// be used for cloud sync later. New optional domain fields need no migration.

@Model
final class StoredProfile {
    @Attribute(.unique) var id: UUID
    var payload: Data

    init(id: UUID, payload: Data) {
        self.id = id
        self.payload = payload
    }
}

@Model
final class StoredFoodLogEntry {
    @Attribute(.unique) var id: UUID
    var loggedAt: Date
    var payload: Data

    init(id: UUID, loggedAt: Date, payload: Data) {
        self.id = id
        self.loggedAt = loggedAt
        self.payload = payload
    }
}

/// A food saved on this device: user-created, cached from an online
/// provider, or a catalog food the user marked as a favorite.
@Model
final class StoredFood {
    @Attribute(.unique) var id: UUID
    /// Normalized name and brand, for search (see `FoodSearch.normalized`).
    var searchKey: String
    var barcode: String?
    var isFavorite: Bool
    var updatedAt: Date
    var payload: Data

    init(id: UUID, searchKey: String, barcode: String?, isFavorite: Bool, updatedAt: Date, payload: Data) {
        self.id = id
        self.searchKey = searchKey
        self.barcode = barcode
        self.isFavorite = isFavorite
        self.updatedAt = updatedAt
        self.payload = payload
    }
}

@Model
final class StoredHydrationLog {
    @Attribute(.unique) var id: UUID
    var loggedAt: Date
    var payload: Data

    init(id: UUID, loggedAt: Date, payload: Data) {
        self.id = id
        self.loggedAt = loggedAt
        self.payload = payload
    }
}

/// Something at home (Pantry). Added in the redesign; an additive entity,
/// so stores from earlier builds open unchanged.
@Model
final class StoredInventoryItem {
    @Attribute(.unique) var id: UUID
    var expirationDate: Date?
    /// `false` once used up or thrown away; kept for food-waste insights.
    var isActive: Bool
    var payload: Data

    init(id: UUID, expirationDate: Date?, isActive: Bool, payload: Data) {
        self.id = id
        self.expirationDate = expirationDate
        self.isActive = isActive
        self.payload = payload
    }
}

/// A meal planned for a day (Plan). Additive, like `StoredInventoryItem`.
@Model
final class StoredPlannedMeal {
    @Attribute(.unique) var id: UUID
    /// The start of the planned day, for week queries.
    var day: Date
    var payload: Data

    init(id: UUID, day: Date, payload: Data) {
        self.id = id
        self.day = day
        self.payload = payload
    }
}

/// A workout the user entered (recorded ones stay in Apple Health). Additive.
@Model
final class StoredWorkout {
    @Attribute(.unique) var id: UUID
    /// When it finished, for history queries.
    var completedAt: Date
    var payload: Data

    init(id: UUID, completedAt: Date, payload: Data) {
        self.id = id
        self.completedAt = completedAt
        self.payload = payload
    }
}

/// A supplement the user takes, with its own reminder. Additive.
@Model
final class StoredSupplement {
    @Attribute(.unique) var id: UUID
    var payload: Data

    init(id: UUID, payload: Data) {
        self.id = id
        self.payload = payload
    }
}

/// A logged cycle day (opt-in cycle tracking). One per calendar day; stays
/// on this iPhone. Additive.
@Model
final class StoredCycleDay {
    @Attribute(.unique) var id: UUID
    /// The start of the logged day, for month queries.
    var day: Date
    var payload: Data

    init(id: UUID, day: Date, payload: Data) {
        self.id = id
        self.day = day
        self.payload = payload
    }
}

/// A habit (14). Additive.
@Model
final class StoredHabit {
    @Attribute(.unique) var id: UUID
    /// For a stable list order.
    var createdAt: Date
    var payload: Data

    init(id: UUID, createdAt: Date, payload: Data) {
        self.id = id
        self.createdAt = createdAt
        self.payload = payload
    }
}

/// A day a hand-ticked habit was done. Additive.
@Model
final class StoredHabitCheck {
    @Attribute(.unique) var id: UUID
    var habitID: UUID
    /// The start of the day.
    var day: Date
    var payload: Data

    init(id: UUID, habitID: UUID, day: Date, payload: Data) {
        self.id = id
        self.habitID = habitID
        self.day = day
        self.payload = payload
    }
}

/// A Coach message (12). Additive; only on this iPhone.
@Model
final class StoredCoachMessage {
    @Attribute(.unique) var id: UUID
    var createdAt: Date
    var payload: Data

    init(id: UUID, createdAt: Date, payload: Data) {
        self.id = id
        self.createdAt = createdAt
        self.payload = payload
    }
}

/// A supplement taken (22). Additive.
@Model
final class StoredSupplementLog {
    @Attribute(.unique) var id: UUID
    var supplementID: UUID
    var takenAt: Date
    var payload: Data

    init(id: UUID, supplementID: UUID, takenAt: Date, payload: Data) {
        self.id = id
        self.supplementID = supplementID
        self.takenAt = takenAt
        self.payload = payload
    }
}

/// What the user added to or changed on the grocery list. Additive.
@Model
final class StoredGroceryItem {
    @Attribute(.unique) var id: UUID
    var payload: Data

    init(id: UUID, payload: Data) {
        self.id = id
        self.payload = payload
    }
}

/// A recipe the user made or saved from AI Chef, with its own photo.
/// Additive; only on this iPhone.
@Model
final class StoredRecipe {
    @Attribute(.unique) var id: String
    var updatedAt: Date
    var payload: Data
    /// The user's photo, JPEG.
    @Attribute(.externalStorage) var photo: Data?

    init(id: String, updatedAt: Date, payload: Data, photo: Data?) {
        self.id = id
        self.updatedAt = updatedAt
        self.payload = payload
        self.photo = photo
    }
}

/// A Sober tracker (S01/S02). Stays on this iPhone. Additive.
@Model
final class StoredSoberTracker {
    @Attribute(.unique) var id: UUID
    var createdAt: Date
    var payload: Data

    init(id: UUID, createdAt: Date, payload: Data) {
        self.id = id
        self.createdAt = createdAt
        self.payload = payload
    }
}

/// A Sober check-in, craving or slip. Additive.
@Model
final class StoredSoberEvent {
    @Attribute(.unique) var id: UUID
    var trackerID: UUID
    var date: Date
    var payload: Data

    init(id: UUID, trackerID: UUID, date: Date, payload: Data) {
        self.id = id
        self.trackerID = trackerID
        self.date = date
        self.payload = payload
    }
}

/// A strength session (1.1), finished or in progress (`end == nil`).
/// Stays on this iPhone. Additive.
@Model
final class StoredWorkoutSession {
    @Attribute(.unique) var id: UUID
    var start: Date
    /// `nil` while the session is in progress.
    var end: Date?
    var payload: Data

    init(id: UUID, start: Date, end: Date?, payload: Data) {
        self.id = id
        self.start = start
        self.end = end
        self.payload = payload
    }
}

/// A strength template (1.1). Additive.
@Model
final class StoredWorkoutTemplate {
    @Attribute(.unique) var id: UUID
    var createdAt: Date
    var payload: Data

    init(id: UUID, createdAt: Date, payload: Data) {
        self.id = id
        self.createdAt = createdAt
        self.payload = payload
    }
}

/// An exercise the user added to the library (1.1). Additive.
@Model
final class StoredCustomExercise {
    @Attribute(.unique) var id: String
    var payload: Data

    init(id: String, payload: Data) {
        self.id = id
        self.payload = payload
    }
}

/// The training week (1.1): one record, the plan as a whole. Additive.
@Model
final class StoredTrainingPlan {
    @Attribute(.unique) var id: String
    var payload: Data

    init(id: String, payload: Data) {
        self.id = id
        self.payload = payload
    }
}

import CoreLocation
import Foundation
import Observation
import os

/// A place that flights can be loaded for, instead of the current location
struct SavedPlace: Codable, Equatable, Identifiable {
    let id: UUID
    var name: String
    let latitude: Double
    let longitude: Double
    
    init(id: UUID = UUID(), name: String, latitude: Double, longitude: Double) {
        self.id = id
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
    }
    
    var location: CLLocation {
        CLLocation(latitude: latitude, longitude: longitude)
    }
}

/// Saved places and the chosen one, stored on the device.
/// Names and positions are never logged, because they can say where somebody lives.
@Observable
@MainActor
final class PlacesStore {
    /// Uses throwaway storage while running tests, so tests can't change real places
    static let shared = AppEnvironment.isRunningTests ? PlacesStore.ephemeral() : PlacesStore(defaults: .standard)
    
    private struct Content: Codable {
        var places: [SavedPlace] = []
        var selectedID: SavedPlace.ID?
    }
    
    private static let key = "upthere.places"
    private var content = Content()
    private let defaults: UserDefaults
    
    var places: [SavedPlace] { content.places }
    
    /// The chosen place, or nil for the current location
    var selected: SavedPlace? {
        content.places.first { $0.id == content.selectedID }
    }
    
    init(defaults: UserDefaults) {
        self.defaults = defaults
        guard let data = defaults.data(forKey: Self.key) else { return }
        do {
            content = try JSONDecoder().decode(Content.self, from: data)
            AppLogger.places.info("Loaded \(self.content.places.count, privacy: .public) places")
        } catch {
            // The error can contain the stored text, so only its type is logged
            AppLogger.places.error("Reading places failed: \(String(describing: type(of: error)), privacy: .public)")
        }
    }
    
    static func ephemeral() -> PlacesStore {
        let suiteName = "upthere.places.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return PlacesStore(defaults: defaults)
    }
    
    func add(_ place: SavedPlace) {
        content.places.append(place)
        save()
        AppLogger.places.info("Added a place")
    }
    
    /// An empty name is ignored
    func rename(_ place: SavedPlace, to name: String) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, let index = content.places.firstIndex(where: { $0.id == place.id }) else { return }
        content.places[index].name = name
        save()
        AppLogger.places.info("Renamed a place")
    }
    
    func remove(_ place: SavedPlace) {
        content.places.removeAll { $0.id == place.id }
        if content.selectedID == place.id { content.selectedID = nil }
        save()
        AppLogger.places.info("Removed a place")
    }
    
    func select(_ place: SavedPlace?) {
        content.selectedID = place?.id
        save()
    }
    
    private func save() {
        do {
            defaults.set(try JSONEncoder().encode(content), forKey: Self.key)
        } catch {
            AppLogger.places.error("Saving places failed: \(String(describing: type(of: error)), privacy: .public)")
        }
    }
}

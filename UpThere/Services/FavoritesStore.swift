import Foundation
import Observation
import os

/// A callsign or an aircraft that the user wants to recognize again
struct Favorite: Codable, Hashable, Identifiable {
    enum Kind: String, Codable {
        /// The same flight, flown by changing aircraft
        case callsign
        /// The same aircraft (ICAO 24-bit address), on changing flights
        case aircraft
    }
    
    let kind: Kind
    /// Callsign in upper case, or address in lower case, as in `Flight.id`
    let value: String
    /// Callsign of an aircraft when it was added, because an address alone says little
    var seenAs: String?
    
    var id: String { "\(kind.rawValue)-\(value)" }
    
    /// Nil if the aircraft sends no callsign
    static func callsign(of flight: Flight) -> Favorite? {
        let callsign = flight.formattedCallsign
        return callsign.isEmpty ? nil : Favorite(kind: .callsign, value: callsign)
    }
    
    static func aircraft(of flight: Flight) -> Favorite {
        let callsign = flight.formattedCallsign
        return Favorite(kind: .aircraft, value: flight.id.lowercased(), seenAs: callsign.isEmpty ? nil : callsign)
    }
    
    func matches(_ flight: Flight) -> Bool {
        switch kind {
        case .callsign: flight.formattedCallsign == value
        case .aircraft: flight.id.lowercased() == value
        }
    }
    
    var title: String {
        kind == .callsign ? value : value.uppercased()
    }
    
    var subtitle: String {
        switch kind {
        case .callsign: "Callsign"
        case .aircraft: seenAs.map { "Aircraft, added as \($0)" } ?? "Aircraft"
        }
    }
}

/// The favorites of the user, stored on the device
@Observable
@MainActor
final class FavoritesStore {
    /// Uses throwaway storage while running tests, so tests can't change real favorites
    static let shared = AppEnvironment.isRunningTests ? FavoritesStore.ephemeral() : FavoritesStore(defaults: .standard)
    
    private(set) var favorites: [Favorite] = []
    
    private static let key = "upthere.favorites"
    private let defaults: UserDefaults
    
    init(defaults: UserDefaults) {
        self.defaults = defaults
        guard let data = defaults.data(forKey: Self.key) else { return }
        do {
            favorites = try JSONDecoder().decode([Favorite].self, from: data)
            AppLogger.favorites.info("Loaded \(self.favorites.count, privacy: .public) favorites")
        } catch {
            AppLogger.favorites.error("Reading favorites failed: \(error.localizedDescription, privacy: .public)")
        }
    }
    
    static func ephemeral() -> FavoritesStore {
        let suiteName = "upthere.favorites.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return FavoritesStore(defaults: defaults)
    }
    
    func contains(_ favorite: Favorite) -> Bool {
        favorites.contains { $0.id == favorite.id }
    }
    
    /// Whether the callsign or the aircraft of the flight is a favorite
    func isFavorite(_ flight: Flight) -> Bool {
        favorites.contains { $0.matches(flight) }
    }
    
    func toggle(_ favorite: Favorite) {
        if contains(favorite) {
            remove(favorite)
        } else {
            favorites.append(favorite)
            save()
            AppLogger.favorites.info("Added a favorite: \(favorite.kind.rawValue, privacy: .public)")
        }
    }
    
    func remove(_ favorite: Favorite) {
        favorites.removeAll { $0.id == favorite.id }
        save()
        AppLogger.favorites.info("Removed a favorite: \(favorite.kind.rawValue, privacy: .public)")
    }
    
    private func save() {
        do {
            defaults.set(try JSONEncoder().encode(favorites), forKey: Self.key)
        } catch {
            AppLogger.favorites.error("Saving favorites failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}

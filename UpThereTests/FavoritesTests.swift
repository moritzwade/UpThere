import Foundation
import Testing

@testable import UpThere

@MainActor
struct FavoritesTests {
    private func flight(_ id: String, _ callsign: String) throws -> Flight {
        try #require(Flight(
            from: [
                id, callsign, "Germany", 0, 0, 8.0, 50.0, 1000.0,
                false, 200.0, 90.0, 0.0, NSNull(), 1000.0, NSNull(), false, 0
            ] as [Any],
            lastUpdate: Date()
        ))
    }
    
    @Test
    func testCallsignMatchesAnyAircraft() throws {
        let store = FavoritesStore.ephemeral()
        store.toggle(try #require(Favorite.callsign(of: flight("abc123", "DLH123  "))))
        #expect(store.isFavorite(try flight("def456", "DLH123")))
        #expect(!store.isFavorite(try flight("abc123", "DLH1234")))
    }
    
    @Test
    func testAircraftMatchesAnyCallsign() throws {
        let store = FavoritesStore.ephemeral()
        store.toggle(.aircraft(of: try flight("abc123", "DLH123")))
        #expect(store.isFavorite(try flight("abc123", "DLH999")))
        #expect(!store.isFavorite(try flight("def456", "DLH123")))
    }
    
    @Test
    func testBothCanBeAddedAndRemovedSeparately() throws {
        let store = FavoritesStore.ephemeral()
        let flight = try flight("abc123", "DLH123")
        let callsign = try #require(Favorite.callsign(of: flight))
        store.toggle(callsign)
        store.toggle(.aircraft(of: flight))
        #expect(store.favorites.count == 2)
        
        store.toggle(callsign)
        #expect(!store.contains(callsign))
        // Added with another callsign, it is still the same aircraft
        #expect(store.contains(.aircraft(of: try self.flight("abc123", "OTHER"))))
    }
    
    @Test
    func testFlightWithoutCallsignOnlyHasAnAircraft() throws {
        #expect(Favorite.callsign(of: try flight("abc123", "  ")) == nil)
        #expect(Favorite.aircraft(of: try flight("abc123", "  ")).seenAs == nil)
    }
    
    @Test
    func testFavoritesAreKeptAfterARestart() throws {
        let defaults = try #require(UserDefaults(suiteName: "upthere.tests.\(UUID().uuidString)"))
        let favorite = Favorite.aircraft(of: try flight("abc123", "DLH123"))
        FavoritesStore(defaults: defaults).toggle(favorite)
        #expect(FavoritesStore(defaults: defaults).favorites == [favorite])
        FavoritesStore(defaults: defaults).remove(favorite)
        #expect(FavoritesStore(defaults: defaults).favorites.isEmpty)
    }
}

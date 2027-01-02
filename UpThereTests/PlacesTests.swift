import CoreLocation
import Foundation
import Observation
import Testing

@testable import UpThere

@MainActor
struct PlacesTests {
    private let airport = SavedPlace(name: "Hamburg Airport", latitude: 53.630, longitude: 9.988)
    
    @Observable
    @MainActor
    final class DeniedLocation: LocationProviding {
        let currentLocation: CLLocation? = nil
        let authorizationStatus = CLAuthorizationStatus.denied
        func requestPermission() {}
        func startUpdating() {}
        func stopUpdating() {}
    }
    
    private func isNear(_ flights: [Flight], _ location: CLLocation) -> Bool {
        !flights.isEmpty && flights.allSatisfy { ($0.distanceKm(from: location) ?? .infinity) < 200 }
    }
    
    // MARK: - Storage
    
    @Test
    func testPlacesAndTheChoiceAreKeptAfterARestart() throws {
        let defaults = try #require(UserDefaults(suiteName: "upthere.tests.\(UUID().uuidString)"))
        let store = PlacesStore(defaults: defaults)
        store.add(airport)
        store.select(airport)
        
        let restarted = PlacesStore(defaults: defaults)
        #expect(restarted.places == [airport])
        #expect(restarted.selected == airport)
    }
    
    @Test
    func testRename() {
        let store = PlacesStore.ephemeral()
        store.add(airport)
        store.rename(airport, to: " Home airport ")
        #expect(store.places.first?.name == "Home airport")
        store.rename(airport, to: "  ")
        #expect(store.places.first?.name == "Home airport")
    }
    
    @Test
    func testRemovingTheChosenPlaceLeadsToTheCurrentLocation() {
        let store = PlacesStore.ephemeral()
        store.add(airport)
        store.select(airport)
        store.remove(airport)
        #expect(store.places.isEmpty)
        #expect(store.selected == nil)
    }
    
    // MARK: - Switching
    
    @Test
    func testFlightsFollowTheChosenPlace() async {
        let viewModel = DemoMode.makeViewModel(settings: .ephemeral())
        await viewModel.refreshFlights()
        #expect(isNear(viewModel.flights, DemoData.location))
        viewModel.selectFlight(viewModel.flights.first)
        
        viewModel.places.add(airport)
        viewModel.selectPlace(airport)
        #expect(viewModel.flights.isEmpty)
        #expect(viewModel.trails.isEmpty)
        #expect(viewModel.selectedFlight == nil)
        #expect(viewModel.trackingStatus == .loadingFlights)
        
        await viewModel.refreshFlights()
        #expect(isNear(viewModel.flights, airport.location))
        
        viewModel.removePlace(airport)
        await viewModel.refreshFlights()
        #expect(isNear(viewModel.flights, DemoData.location))
    }
    
    @Test
    func testResponseForThePreviousAreaIsDiscarded() async {
        let viewModel = DemoMode.makeViewModel(settings: .ephemeral())
        viewModel.places.add(airport)
        let refresh = Task { await viewModel.refreshFlights() }
        while !viewModel.isLoading { await Task.yield() }
        viewModel.selectPlace(airport)
        await refresh.value
        #expect(isNear(viewModel.flights, airport.location))
        #expect(!viewModel.isLoading)
    }
    
    @Test
    func testPlaceWorksWithoutLocationAccess() async {
        let viewModel = DemoMode.makeViewModel(settings: .ephemeral(), locationService: DeniedLocation())
        #expect(viewModel.trackingStatus == .locationDenied)
        
        viewModel.places.add(airport)
        viewModel.selectPlace(airport)
        await viewModel.refreshFlights()
        #expect(isNear(viewModel.flights, airport.location))
        #expect(viewModel.trackingStatus == .showingFlights)
    }
}

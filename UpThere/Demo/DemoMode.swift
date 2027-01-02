#if DEBUG
import CoreLocation
import Foundation
import Observation
import os

/// Runs the app with synthetic flights and a fixed location, without network, account,
/// location access or the stored settings. Started with the launch argument `-demo`.
@MainActor
enum DemoMode {
    nonisolated static let launchArgument = "-demo"
    
    nonisolated static var isActive: Bool {
        ProcessInfo.processInfo.arguments.contains(launchArgument)
    }
    
    /// The screen to open on launch, given as `-demoScreen <name>`, for example for images in PRs
    enum Screen: String {
        case list, settings, selected, selectedInList, details
        /// Details of a flight that disappears from the results after a few seconds
        case lost
        /// Every request after the first few seconds fails
        case offline
        /// Some flights are favorites
        case favorites, favoritesOnMap, favoritesInList
        /// The list of places, and the map with a chosen place
        case places, place
    }
    
    nonisolated static var screen: Screen? {
        let arguments = ProcessInfo.processInfo.arguments
        guard isActive,
              let index = arguments.firstIndex(of: "-demoScreen"),
              arguments.indices.contains(index + 1) else { return nil }
        return Screen(rawValue: arguments[index + 1])
    }
    
    static let settings = AppSettings.ephemeral()
    
    static let viewModel: UpThereViewModel = {
        AppLogger.viewModel.info("Demo mode: using synthetic flights and a fixed location")
        URLProtocol.registerClass(DemoImageURLProtocol.self)
        return makeViewModel(settings: settings)
    }()
    
    static func makeViewModel(
        settings: AppSettings,
        flightCache: FlightCache? = nil,
        protocolClass: URLProtocol.Type = DemoURLProtocol.self,
        now: @escaping () -> Date = Date.init,
        locationService: (any LocationProviding)? = nil
    ) -> UpThereViewModel {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [protocolClass]
        let session = URLSession(configuration: configuration)
        let noCredentials = ResolvedCredentials(clientId: nil, clientSecret: nil, sourceDescription: "demo mode")
        return UpThereViewModel(
            settings: settings,
            flightService: FlightService(credentials: noCredentials, session: session),
            locationService: locationService ?? DemoLocationService(),
            routeService: FlightRouteService(apiKey: nil, session: session),
            flightCache: flightCache,
            favorites: demoFavorites(),
            places: demoPlaces(),
            placeSearch: DemoPlaceSearch(),
            now: now
        )
    }
}

@MainActor
private func demoFavorites() -> FavoritesStore {
    let store = FavoritesStore.ephemeral()
    if [.favorites, .favoritesOnMap, .favoritesInList].contains(DemoMode.screen) {
        store.toggle(Favorite(kind: .callsign, value: "AFR3EF"))
        store.toggle(Favorite(kind: .aircraft, value: "demo05", seenAs: "DLH5IJ"))
        store.toggle(Favorite(kind: .callsign, value: "SAS7XY"))
    }
    return store
}

@MainActor
private func demoPlaces() -> PlacesStore {
    let store = PlacesStore.ephemeral()
    if DemoMode.screen == .places || DemoMode.screen == .place {
        let airport = SavedPlace(name: "Hamburg Airport", latitude: 53.630, longitude: 9.988)
        store.add(airport)
        store.add(SavedPlace(name: "Munich Airport", latitude: 48.354, longitude: 11.786))
        store.select(airport)
    }
    return store
}

/// Always reports the location of `DemoData`
@Observable
@MainActor
final class DemoLocationService: LocationProviding {
    let currentLocation: CLLocation? = DemoData.location
    let authorizationStatus = CLAuthorizationStatus.authorizedAlways
    
    func requestPermission() {}
    func startUpdating() {}
    func stopUpdating() {}
}
#endif

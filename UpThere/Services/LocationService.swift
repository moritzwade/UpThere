import Foundation
import CoreLocation
import Observation
import os
#if canImport(AppKit)
import AppKit
#endif

/// Source of the user's location, replaceable in tests.
/// Implementations are `@Observable`, so that views follow changes.
@MainActor
protocol LocationProviding: AnyObject {
    var currentLocation: CLLocation? { get }
    var authorizationStatus: CLAuthorizationStatus { get }
    
    func requestPermission()
    func startUpdating()
    func stopUpdating()
}

/// Observable service for location updates
@Observable
@MainActor
class LocationService: NSObject, LocationProviding {
    var currentLocation: CLLocation?
    var authorizationStatus: CLAuthorizationStatus = .notDetermined
    var locationError: Error?
    
    private let locationManager: CLLocationManager
    
    override init() {
        locationManager = CLLocationManager()
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        // Every update redraws the map, so skip those below the accuracy
        locationManager.distanceFilter = kCLLocationAccuracyHundredMeters
        
        #if os(macOS)
        authorizationStatus = CLLocationManager.authorizationStatus()
        #else
        authorizationStatus = locationManager.authorizationStatus
        #endif
    }
    
    /// Request location permission
    func requestPermission() {
        AppLogger.locationService.info("Requesting location permission")
        #if os(macOS)
        locationManager.requestAlwaysAuthorization()
        #else
        locationManager.requestWhenInUseAuthorization()
        #endif
    }
    
    /// Start updating location
    func startUpdating() {
        #if os(macOS)
        let isAuthorized = authorizationStatus == .authorizedAlways
        #else
        let isAuthorized = authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways
        #endif
        
        guard isAuthorized else {
            AppLogger.locationService.warning("Location not authorized, requesting permission")
            requestPermission()
            return
        }
        AppLogger.locationService.debug("Starting location updates")
        locationManager.startUpdatingLocation()
    }
    
    /// Stop updating location
    func stopUpdating() {
        AppLogger.locationService.debug("Stopping location updates")
        locationManager.stopUpdatingLocation()
    }
}

extension LocationService: CLLocationManagerDelegate {
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        Task { @MainActor in
            self.currentLocation = locations.last
            self.locationError = nil
        }
        if let location = locations.last {
            AppLogger.locationService.debug("Location update: \(location.coordinate.latitude, privacy: .public), \(location.coordinate.longitude, privacy: .public)")
        }
    }
    
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        AppLogger.locationService.error("Location update failed: \(error.localizedDescription, privacy: .public)")
        Task { @MainActor in
            self.locationError = error
        }
    }
    
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            #if os(macOS)
            self.authorizationStatus = CLLocationManager.authorizationStatus()
            if self.authorizationStatus == .authorizedAlways {
                AppLogger.locationService.info("Location authorization granted (always)")
                self.startUpdating()
            } else {
                AppLogger.locationService.warning("Location authorization changed to: \(self.authorizationStatus.displayName, privacy: .public)")
            }
            #else
            self.authorizationStatus = manager.authorizationStatus
            if self.authorizationStatus == .authorizedWhenInUse ||
               self.authorizationStatus == .authorizedAlways {
                AppLogger.locationService.info("Location authorization granted")
                self.startUpdating()
            } else {
                AppLogger.locationService.warning("Location authorization changed to: \(self.authorizationStatus.displayName, privacy: .public)")
            }
            #endif
        }
    }
}

/// Extension for checking if location services are available
extension CLAuthorizationStatus {
    var isAuthorized: Bool {
        #if os(macOS)
        return self == .authorizedAlways
        #else
        return self == .authorizedWhenInUse || self == .authorizedAlways
        #endif
    }
    
    var displayName: String {
        switch self {
        case .notDetermined:
            return "Not Determined"
        case .restricted:
            return "Restricted"
        case .denied:
            return "Denied"
        case .authorizedAlways:
            return "Always"
        case .authorizedWhenInUse:
            return "When In Use"
        @unknown default:
            return "Unknown"
        }
    }
}

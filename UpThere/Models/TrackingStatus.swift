import Foundation

/// What the app is doing, or why it shows no flights
enum TrackingStatus: Equatable {
    case findingLocation
    case locationDenied
    case locationUnavailable
    case loadingFlights
    case failed(message: String)
    case noFlights
    case showingFlights
    
    /// Once flights are shown, later refreshes no longer change the status.
    init(
        hasLocation: Bool,
        isLocationDenied: Bool,
        hasLocationTimedOut: Bool,
        hasFlights: Bool,
        hasLoadedOnce: Bool,
        errorMessage: String?
    ) {
        if hasFlights {
            self = .showingFlights
        } else if !hasLocation {
            if isLocationDenied {
                self = .locationDenied
            } else {
                self = hasLocationTimedOut ? .locationUnavailable : .findingLocation
            }
        } else if let errorMessage {
            self = .failed(message: errorMessage)
        } else {
            self = hasLoadedOnce ? .noFlights : .loadingFlights
        }
    }
    
    var title: String {
        switch self {
        case .findingLocation: return "Finding Your Location…"
        case .locationDenied: return "No Location Access"
        case .locationUnavailable: return "Location Not Found"
        case .loadingFlights: return "Loading Flights…"
        case .failed: return "Could Not Load Flights"
        case .noFlights: return "No Flights"
        case .showingFlights: return ""
        }
    }
    
    var message: String? {
        switch self {
        case .findingLocation, .loadingFlights, .showingFlights:
            return nil
        case .locationDenied:
            return "UpThere needs your location to show flights near you. Allow access in the system settings, or choose a place on the map."
        case .locationUnavailable:
            return "Flights are loaded as soon as your location is known. Check the location settings if this takes long."
        case .failed(let message):
            return message
        case .noFlights:
            return "No flights detected in this area"
        }
    }
    
    var systemImage: String {
        switch self {
        case .findingLocation: return "location"
        case .locationDenied, .locationUnavailable: return "location.slash"
        case .loadingFlights, .noFlights, .showingFlights: return "airplane.circle"
        case .failed: return "exclamationmark.triangle"
        }
    }
    
    /// Whether the app is working on it and the user only has to wait
    var isInProgress: Bool {
        self == .findingLocation || self == .loadingFlights
    }
    
    var offersLocationSettings: Bool {
        self == .locationDenied || self == .locationUnavailable
    }
}

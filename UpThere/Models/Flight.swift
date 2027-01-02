import Foundation
import CoreLocation

/// Represents a flight detected by OpenSky Network
struct Flight: Identifiable, Hashable, Codable {
    /// Unique identifier (ICAO24)
    let id: String
    
    /// Flight callsign (e.g., "UAL1234")
    let callsign: String
    
    /// Country where the aircraft is registered
    let originCountry: String
    
    /// Time of the last signal from the aircraft
    let lastContact: Date
    
    /// Time of the last position, or nil if it is not reported
    let positionTime: Date?
    
    /// Current longitude (-180 to 180)
    let longitude: Double?
    
    /// Current latitude (-90 to 90)
    let latitude: Double?
    
    /// Barometric altitude in meters
    let baroAltitude: Double?
    
    /// Whether aircraft is on ground
    let onGround: Bool
    
    /// Ground speed in m/s
    let velocity: Double?
    
    /// True track angle (0-360 degrees)
    let trueTrack: Double?
    
    /// Vertical speed in m/s
    let verticalRate: Double?
    
    /// Squawk code
    let squawk: String?
    
    /// Coordinate if available
    var coordinate: CLLocationCoordinate2D? {
        guard let lat = latitude, let lon = longitude else { return nil }
        return CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }
    
    /// Altitude in feet (converted from meters)
    var altitudeFeet: Double? {
        guard let alt = baroAltitude else { return nil }
        return alt * 3.28084
    }
    
    /// Speed in knots (converted from m/s)
    var speedKnots: Double? {
        guard let speed = velocity else { return nil }
        return speed * 1.94384
    }
    
    /// Speed in km/h (converted from m/s)
    var speedKmh: Double? {
        guard let speed = velocity else { return nil }
        return speed * 3.6
    }
    
    /// Vertical rate in feet per minute (converted from m/s)
    var verticalRateFPM: Double? {
        guard let rate = verticalRate else { return nil }
        return rate * 196.85
    }
    
    /// Rotation that points the `airplane` SF Symbol along the flight's track.
    /// The symbol points east by default, while `trueTrack` is measured clockwise from north.
    var iconRotationDegrees: Double {
        (trueTrack ?? 0) - 90
    }
    
    /// Formatted callsign (trimmed and uppercased)
    var formattedCallsign: String {
        callsign.trimmingCharacters(in: .whitespaces).uppercased()
    }
    
    /// ICAO airline designator extracted from callsign (first 3 characters, e.g., "UAL" from "UAL1234")
    var airlineDesignator: String? {
        let trimmed = formattedCallsign
        guard trimmed.count >= 3 else { return nil }
        let designator = String(trimmed.prefix(3))
        // Validate it looks like an ICAO code (letters only)
        guard designator.range(of: "^[A-Z]{3}$", options: .regularExpression) != nil else { return nil }
        return designator
    }
}

// MARK: - Search

extension Flight {
    /// Airline name from the local airline database, if the callsign belongs to a known airline
    var airlineName: String? {
        airlineDesignator.flatMap { AirlineDatabase.lookup(icao: $0)?.name }
    }
    
    /// Whether the callsign or airline name contains the search text (ignoring case and diacritics).
    /// Spaces are ignored when comparing callsigns, so "DLH 441" finds "DLH441".
    /// An empty search text matches every flight.
    func matches(searchText: String) -> Bool {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return true }
        
        let callsignQuery = query.replacingOccurrences(of: " ", with: "")
        return formattedCallsign.localizedStandardContains(callsignQuery)
            || airlineName?.localizedStandardContains(query) == true
    }
}

/// Extension for creating Flight from OpenSky state array
extension Flight {
    /// Create a Flight from OpenSky state array
    /// States array: [icao24, callsign, origin_country, time_position, last_contact,
    ///                longitude, latitude, baro_altitude, on_ground, velocity,
    ///                true_track, vertical_rate, sensors, geo_altitude, squawk, spi, position_source]
    init?(from state: [Any], lastUpdate: Date) {
        guard state.count >= 17,
              let icao24 = state[0] as? String,
              let callsign = state[1] as? String,
              let originCountry = state[2] as? String else {
            return nil
        }
        
        self.id = icao24
        self.callsign = callsign
        self.originCountry = originCountry
        self.longitude = state[5] as? Double
        self.latitude = state[6] as? Double
        self.baroAltitude = state[7] as? Double
        self.onGround = (state[8] as? Bool) ?? false
        self.velocity = state[9] as? Double
        self.trueTrack = state[10] as? Double
        self.verticalRate = state[11] as? Double
        self.squawk = state[14] as? String
        
        self.positionTime = Self.date(from: state[3])
        self.lastContact = Self.date(from: state[4]) ?? lastUpdate
    }
    
    private static func date(from value: Any) -> Date? {
        let seconds = (value as? Double) ?? (value as? Int).map(Double.init)
        return seconds.map { Date(timeIntervalSince1970: $0) }
    }
}

import Foundation

/// Response from OpenSky Network states/all endpoint (also used for historical queries)
/// Note: We parse this manually since the states array contains mixed types
struct OpenSkyResponse {
    /// Unix timestamp of the request
    let time: Int
    
    /// Raw states array from JSON
    let states: [[Any]]?
    
    /// Convert to Flight objects
    func toFlights() -> [Flight] {
        guard let states = states else { return [] }
        
        let lastUpdate = Date(timeIntervalSince1970: TimeInterval(time))
        
        return states.compactMap { state in
            // Convert NSNumber to Double where needed
            let convertedState = state.map { value -> Any in
                guard let nsNumber = value as? NSNumber else { return value }
                // Booleans from JSON are numbers as well, they have to stay Booleans
                if CFGetTypeID(nsNumber) == CFBooleanGetTypeID() {
                    return nsNumber.boolValue
                }
                return nsNumber.doubleValue
            }
            return Flight(from: convertedState, lastUpdate: lastUpdate)
        }
    }
    
    /// Parse from JSON data
    static func parse(from data: Data) throws -> OpenSkyResponse {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let time = json["time"] as? Int else {
            throw OpenSkyError.invalidResponse
        }
        
        var states: [[Any]]? = nil
        if let rawStates = json["states"] as? [[Any]] {
            states = rawStates
        }
        
        return OpenSkyResponse(time: time, states: states)
    }
}

/// OpenSky API errors
enum OpenSkyError: Error, LocalizedError {
    case invalidResponse
    case networkError(Error)
    case unauthorized
    case rateLimited
    
    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "Invalid response from OpenSky API"
        case .networkError(let error):
            return "Network error: \(error.localizedDescription)"
        case .unauthorized:
            return "Invalid OpenSky credentials"
        case .rateLimited:
            return "OpenSky rate limit exceeded"
        }
    }
}

/// Response from the OpenSky Network `/tracks/all` endpoint
/// `path` holds waypoints: [time, latitude, longitude, baro_altitude, true_track, on_ground]
struct OpenSkyTrackResponse {
    /// Raw waypoints from JSON
    let path: [[Any]]
    
    /// Convert to array of (date, longitude, latitude) tuples, skipping waypoints without a position
    func toPositions() -> [(date: Date, longitude: Double, latitude: Double)] {
        path.compactMap { waypoint in
            guard waypoint.count >= 3,
                  let time = waypoint[0] as? Double,
                  let latitude = waypoint[1] as? Double,
                  let longitude = waypoint[2] as? Double else {
                return nil
            }
            return (
                date: Date(timeIntervalSince1970: time),
                longitude: longitude,
                latitude: latitude
            )
        }
    }
    
    /// Parse from JSON data
    static func parse(from data: Data) throws -> OpenSkyTrackResponse {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              json["icao24"] is String else {
            throw OpenSkyError.invalidResponse
        }
        return OpenSkyTrackResponse(path: json["path"] as? [[Any]] ?? [])
    }
}

/// Bounding box for OpenSky API requests
struct BoundingBox {
    let minLatitude: Double
    let maxLatitude: Double
    let minLongitude: Double
    let maxLongitude: Double
    
    /// Create a bounding box centered on a location with a radius
    /// - Parameters:
    ///   - latitude: Center latitude
    ///   - longitude: Center longitude
    ///   - radiusKm: Radius in kilometers (default 200km)
    static func around(latitude: Double, longitude: Double, radiusKm: Double = 200) -> BoundingBox {
        // Approximate degrees per km
        let latDegPerKm = 1.0 / 111.0
        let lonDegPerKm = 1.0 / (111.0 * cos(latitude * .pi / 180))
        
        let latDelta = radiusKm * latDegPerKm
        let lonDelta = radiusKm * lonDegPerKm
        
        return BoundingBox(
            minLatitude: latitude - latDelta,
            maxLatitude: latitude + latDelta,
            minLongitude: longitude - lonDelta,
            maxLongitude: longitude + lonDelta
        )
    }
    
    /// Radius in kilometers, for logs. Says nothing about where the box is.
    var approximateRadiusKm: Int {
        Int(((maxLatitude - minLatitude) / 2 * 111).rounded())
    }
    
    /// Query parameters for OpenSky API
    var queryItems: [URLQueryItem] {
        [
            URLQueryItem(name: "lamin", value: String(minLatitude)),
            URLQueryItem(name: "lamax", value: String(maxLatitude)),
            URLQueryItem(name: "lomin", value: String(minLongitude)),
            URLQueryItem(name: "lomax", value: String(maxLongitude))
        ]
    }
}

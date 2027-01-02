import Foundation

/// The text that is shared for a flight. It contains only data about the aircraft,
/// neither the location of the user nor the distance to it.
enum FlightShareText {
    static func text(
        for flight: Flight,
        route: FlightRouteInfo? = nil,
        altitudeUnit: AltitudeUnit,
        speedUnit: SpeedUnit,
        locale: Locale = .current,
        timeZone: TimeZone = .current
    ) -> String {
        let name = flight.formattedCallsign.isEmpty ? "Aircraft \(flight.id.uppercased())" : flight.formattedCallsign
        let title = [name, route?.airlineName ?? flight.airlineName].compactMap { $0 }.joined(separator: ", ")
        
        let altitude = flight.altitudeText(in: altitudeUnit).map { flight.onGround ? $0 : "Altitude \($0)" }
        let speed = flight.speedText(in: speedUnit).map { "speed \($0)" }
        let values = [altitude, speed].compactMap { $0 }.joined(separator: ", ")
        
        var position = flight.positionText.map { "Position \($0)" }
        if let text = position, let time = flight.positionTime {
            var format = Date.FormatStyle(date: .abbreviated, time: .shortened, locale: locale, timeZone: timeZone)
            format = format.timeZone()
            position = "\(text) (\(time.formatted(format)))"
        }
        
        return [title, route?.formattedRoute, values, position, mapURL(for: flight)?.absoluteString]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }
    
    /// Opens the position of the aircraft in Apple Maps, or on the web on other systems
    static func mapURL(for flight: Flight) -> URL? {
        guard let latitude = flight.latitude, let longitude = flight.longitude else { return nil }
        var components = URLComponents(string: "https://maps.apple.com/")
        components?.queryItems = [
            URLQueryItem(name: "ll", value: String(format: "%.4f,%.4f", locale: Locale(identifier: "en_US_POSIX"), latitude, longitude)),
            URLQueryItem(name: "q", value: flight.formattedCallsign.isEmpty ? flight.id.uppercased() : flight.formattedCallsign)
        ]
        return components?.url
    }
}

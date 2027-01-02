import Foundation

/// The scale of the bar that shows the altitude next to a plane on the map
enum AltitudeScale {
    /// Top of the bar. Airliners cruise at 10 to 12 km.
    static let maximum = 12_000.0
    
    /// Position on the bar from 0 (ground) to 1 (`maximum` or higher), or nil if the altitude is not reported
    static func position(of flight: Flight) -> Double? {
        if flight.onGround { return 0 }
        guard let altitude = flight.baroAltitude else { return nil }
        return min(max(altitude / maximum, 0), 1)
    }
    
    /// Text for the top of the bar, rounded because the bar is small
    static func maximumText(in unit: AltitudeUnit) -> String {
        switch unit {
        case .meters: "12\u{00A0}km"
        case .feet: "\(40_000.formatted())\u{00A0}ft"
        }
    }
}

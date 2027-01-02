import Foundation

/// Rough altitude of a flight, shown as a color on the map
enum AltitudeBand: CaseIterable, Identifiable {
    case high
    case medium
    case low
    /// On the ground, or the altitude is not reported
    case groundOrUnknown
    
    var id: Self { self }
    
    /// The limits are round numbers in the chosen unit, so that the legend is easy to read
    static func limits(in unit: AltitudeUnit) -> (low: Double, high: Double) {
        switch unit {
        case .meters: (3_000, 9_000)
        case .feet: (10_000, 30_000)
        }
    }
    
    init(flight: Flight, unit: AltitudeUnit) {
        let value = unit == .meters ? flight.baroAltitude : flight.altitudeFeet
        guard !flight.onGround, let value else {
            self = .groundOrUnknown
            return
        }
        let limits = Self.limits(in: unit)
        self = value < limits.low ? .low : (value < limits.high ? .medium : .high)
    }
    
    /// Text for the legend
    func title(in unit: AltitudeUnit) -> String {
        let limits = Self.limits(in: unit)
        let low = Int(limits.low).formatted(), high = Int(limits.high).formatted()
        switch self {
        case .high: return "Above \(high)\u{00A0}\(unit.symbol)"
        case .medium: return "\(low)–\(high)\u{00A0}\(unit.symbol)"
        case .low: return "Below \(low)\u{00A0}\(unit.symbol)"
        case .groundOrUnknown: return "Ground or unknown"
        }
    }
}

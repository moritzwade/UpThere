import Foundation

/// Rough altitude of a flight, shown as a color on the map
enum AltitudeBand: CaseIterable, Identifiable {
    case veryHigh
    case high
    case medium
    case low
    case veryLow
    /// On the ground, or the altitude is not reported
    case groundOrUnknown
    
    var id: Self { self }
    
    /// Upper limits of `veryLow`, `low`, `medium` and `high`. They are round numbers in the chosen unit,
    /// so that the legend is easy to read.
    private static func limits(in unit: AltitudeUnit) -> [Double] {
        switch unit {
        case .meters: [1_500, 3_000, 6_000, 9_000]
        case .feet: [5_000, 10_000, 20_000, 30_000]
        }
    }
    
    init(flight: Flight, unit: AltitudeUnit) {
        let value = unit == .meters ? flight.baroAltitude : flight.altitudeFeet
        guard !flight.onGround, let value else {
            self = .groundOrUnknown
            return
        }
        let limits = Self.limits(in: unit)
        switch value {
        case ..<limits[0]: self = .veryLow
        case ..<limits[1]: self = .low
        case ..<limits[2]: self = .medium
        case ..<limits[3]: self = .high
        default: self = .veryHigh
        }
    }
    
    /// Text for the legend
    func title(in unit: AltitudeUnit) -> String {
        let limits = Self.limits(in: unit).map { Int($0).formatted() }
        switch self {
        case .veryHigh: return "Above \(limits[3])\u{00A0}\(unit.symbol)"
        case .high: return "\(limits[2])–\(limits[3])\u{00A0}\(unit.symbol)"
        case .medium: return "\(limits[1])–\(limits[2])\u{00A0}\(unit.symbol)"
        case .low: return "\(limits[0])–\(limits[1])\u{00A0}\(unit.symbol)"
        case .veryLow: return "Below \(limits[0])\u{00A0}\(unit.symbol)"
        case .groundOrUnknown: return "Ground or unknown"
        }
    }
}

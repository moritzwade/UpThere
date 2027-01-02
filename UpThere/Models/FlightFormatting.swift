import Foundation

/// Values as text in the units of the settings. The space before the unit does not break.
extension Flight {
    func altitudeText(in unit: AltitudeUnit) -> String? {
        if onGround { return "On ground" }
        let value = unit == .meters ? baroAltitude : altitudeFeet
        return value.map { "\(Int($0).formatted())\u{00A0}\(unit.symbol)" }
    }
    
    func speedText(in unit: SpeedUnit) -> String? {
        let value = unit == .kmh ? speedKmh : speedKnots
        return value.map { "\(Int($0).formatted())\u{00A0}\(unit.symbol)" }
    }
    
    /// Whether the aircraft climbs or descends, or nil if it is not known or on the ground
    var verticalTrend: VerticalTrend? {
        guard !onGround, let verticalRate else { return nil }
        if verticalRate > 1 { return .climbing }
        return verticalRate < -1 ? .descending : .level
    }
    
    /// Three decimals are about 100 m, more would only suggest a precision that is gone after a second
    var positionText: String? {
        guard let latitude, let longitude else { return nil }
        let format = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(3))
        return "\(abs(latitude).formatted(format))°\u{00A0}\(latitude < 0 ? "S" : "N"), "
            + "\(abs(longitude).formatted(format))°\u{00A0}\(longitude < 0 ? "W" : "E")"
    }
    
    /// What VoiceOver says for a flight. Missing values are left out.
    func accessibilityText(
        altitudeUnit: AltitudeUnit,
        speedUnit: SpeedUnit,
        distanceKm: Double? = nil,
        isFavorite: Bool = false
    ) -> String {
        [
            formattedCallsign.isEmpty ? "Unknown callsign" : formattedCallsign,
            isFavorite ? "favorite" : nil,
            altitudeText(in: altitudeUnit).map { onGround ? "on the ground" : "altitude \($0)" },
            speedText(in: speedUnit).map { "speed \($0)" },
            distanceKm.map { "\(Int($0))\u{00A0}km away" }
        ]
        .compactMap { $0 }
        .joined(separator: ", ")
    }
}

enum VerticalTrend {
    case climbing
    case level
    case descending
    
    var title: String {
        switch self {
        case .climbing: "Climbing"
        case .level: "Level flight"
        case .descending: "Descending"
        }
    }
    
    var systemImage: String {
        switch self {
        case .climbing: "arrow.up.right"
        case .level: "arrow.right"
        case .descending: "arrow.down.right"
        }
    }
}

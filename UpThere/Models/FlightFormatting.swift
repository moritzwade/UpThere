import Foundation

/// Values as text in the units of the settings. The space before the unit does not break.
extension Flight {
    func altitudeText(in unit: AltitudeUnit) -> String? {
        let value = unit == .meters ? baroAltitude : altitudeFeet
        return value.map { "\(Int($0).formatted())\u{00A0}\(unit.symbol)" }
    }
    
    func speedText(in unit: SpeedUnit) -> String? {
        let value = unit == .kmh ? speedKmh : speedKnots
        return value.map { "\(Int($0).formatted())\u{00A0}\(unit.symbol)" }
    }
    
    /// What VoiceOver says for a flight. Missing values are left out.
    func accessibilityText(altitudeUnit: AltitudeUnit, speedUnit: SpeedUnit, distanceKm: Double? = nil) -> String {
        [
            formattedCallsign.isEmpty ? "Unknown callsign" : formattedCallsign,
            altitudeText(in: altitudeUnit).map { "altitude \($0)" },
            speedText(in: speedUnit).map { "speed \($0)" },
            distanceKm.map { "\(Int($0))\u{00A0}km away" }
        ]
        .compactMap { $0 }
        .joined(separator: ", ")
    }
}

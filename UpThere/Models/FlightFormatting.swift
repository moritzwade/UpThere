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
}

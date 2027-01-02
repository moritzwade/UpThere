import SwiftUI

extension AltitudeBand {
    /// A scale from blue to yellow that also gets brighter with the altitude, so that it does not
    /// depend on telling red from green. Orange is not used, `Color.highlight`
    /// marks the selection.
    var color: Color {
        switch self {
        case .veryHigh: Color(red: 0.99, green: 0.87, blue: 0.15)
        case .high: Color(red: 0.52, green: 0.78, blue: 0.30)
        case .medium: Color(red: 0.05, green: 0.62, blue: 0.62)
        case .low: Color(red: 0.13, green: 0.42, blue: 0.78)
        case .veryLow: Color(red: 0.18, green: 0.18, blue: 0.58)
        case .groundOrUnknown: Color(red: 0.35, green: 0.38, blue: 0.43)
        }
    }
    
    /// Color of the plane on top of `color`, with a contrast of at least 4.5:1
    var symbolColor: Color {
        switch self {
        case .veryHigh, .high, .medium: .black
        case .low, .veryLow, .groundOrUnknown: .white
        }
    }
}

/// A plane that points in the direction of the flight, in the color of its altitude
struct FlightMarker: View {
    let flight: Flight
    let altitudeUnit: AltitudeUnit
    var font: Font = .title3
    var isSelected = false
    var isFavorite = false
    
    private var band: AltitudeBand { AltitudeBand(flight: flight, unit: altitudeUnit) }
    
    var body: some View {
        Image(systemName: "airplane")
            .font(font)
            .foregroundStyle(band.symbolColor)
            .rotationEffect(.degrees(flight.iconRotationDegrees))
            .padding(6)
            .background(band.color, in: Circle())
            .overlay { Circle().stroke(.white, lineWidth: 1.5) }
            .overlay {
                if isSelected {
                    Circle()
                        .stroke(Color.highlight, lineWidth: 4)
                        .padding(-3)
                }
            }
            .overlay(alignment: .topTrailing) {
                if isFavorite {
                    Image(systemName: "star.fill")
                        .font(.caption2)
                        .foregroundStyle(.black)
                        .padding(3)
                        .background(.yellow, in: Circle())
                        .overlay { Circle().stroke(.white, lineWidth: 1) }
                        .offset(x: 7, y: -7)
                }
            }
            .accessibilityHidden(true)
    }
}

/// Explains the colors of the markers
struct AltitudeLegend: View {
    let unit: AltitudeUnit
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(AltitudeBand.allCases) { band in
                HStack(spacing: 6) {
                    Circle()
                        .fill(band.color)
                        .overlay { Circle().stroke(.white, lineWidth: 1) }
                        .frame(width: 11, height: 11)
                    Text(band.title(in: unit))
                }
            }
        }
        .font(.caption2)
        .padding(8)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
        // Larger text would cover the map, and the exact altitude is in the list and in the details
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

import SwiftUI

extension AltitudeBand {
    /// Dark enough for a white symbol (contrast of at least 4.5:1), in light and in dark mode.
    /// Orange is not used, `Color.highlight` marks the selection.
    var color: Color {
        switch self {
        case .high: Color(red: 0.43, green: 0.16, blue: 0.85)
        case .medium: Color(red: 0.06, green: 0.46, blue: 0.43)
        case .low: Color(red: 0.60, green: 0.36, blue: 0.02)
        case .groundOrUnknown: Color(red: 0.35, green: 0.38, blue: 0.43)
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
    
    var body: some View {
        Image(systemName: "airplane")
            .font(font)
            .foregroundStyle(.white)
            .rotationEffect(.degrees(flight.iconRotationDegrees))
            .padding(6)
            .background(AltitudeBand(flight: flight, unit: altitudeUnit).color, in: Circle())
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

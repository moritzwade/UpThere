import SwiftUI

/// A plane that points in the direction of the flight
struct FlightMarker: View {
    let flight: Flight
    var font: Font = .title2
    
    var body: some View {
        Image(systemName: "airplane")
            .font(font)
            .foregroundStyle(.orange)
            .rotationEffect(.degrees(flight.iconRotationDegrees))
            .accessibilityHidden(true)
    }
}

/// The plane on a circle that is visible on every map, with its altitude next to it
struct FlightMapMarker: View {
    let flight: Flight
    var isSelected = false
    var isFavorite = false
    var showsAltitude = true
    
    var body: some View {
        FlightMarker(flight: flight, font: .title3)
            .padding(7)
            .background(isSelected ? Color(red: 1, green: 0.87, blue: 0.70) : .white, in: Circle())
            .overlay {
                Circle()
                    .stroke(isSelected ? Color.highlight : Color.gray.opacity(0.3), lineWidth: isSelected ? 3 : 1)
            }
            // An overlay, so that the plane stays exactly at its position
            .overlay(alignment: .trailing) {
                if showsAltitude, let position = AltitudeScale.position(of: flight) {
                    AltitudeBar(position: position)
                        .offset(x: 12)
                }
            }
            .favoriteStar(isFavorite)
            .accessibilityHidden(true)
    }
}

extension View {
    /// Marks a favorite at the left, because the altitude is at the right
    func favoriteStar(_ isFavorite: Bool) -> some View {
        overlay(alignment: .topLeading) {
            if isFavorite {
                Image(systemName: "star.fill")
                    .font(.caption2)
                    .foregroundStyle(.black)
                    .padding(3)
                    .background(.yellow, in: Circle())
                    .overlay { Circle().stroke(.white, lineWidth: 1) }
                    .offset(x: -7, y: -7)
            }
        }
    }
}

/// A vertical scale from the ground (blue) to the maximum (yellow), with an arrow at the altitude
struct AltitudeBar: View {
    /// From 0 to 1
    let position: Double
    
    @Environment(\.colorScheme) private var colorScheme
    
    private static let height = 34.0
    private static let arrow = CGSize(width: 8, height: 10)
    
    var body: some View {
        Capsule()
            .fill(LinearGradient(
                colors: [
                    Color(red: 0.99, green: 0.86, blue: 0.15),
                    Color(red: 0.09, green: 0.64, blue: 0.60),
                    Color(red: 0.17, green: 0.25, blue: 0.77)
                ],
                startPoint: .top,
                endPoint: .bottom
            ))
            .frame(width: 6, height: Self.height)
            .background { Capsule().fill(.white).padding(-1.5) }
            .overlay(alignment: .topLeading) {
                // Fixed colors, because the material of the legend would make `.primary` pale
                LeftArrow()
                    .fill(colorScheme == .dark ? .white : .black)
                    .background { LeftArrow().stroke(colorScheme == .dark ? .black : .white, lineWidth: 2) }
                    .frame(width: Self.arrow.width, height: Self.arrow.height)
                    .offset(x: 4, y: Self.height * (1 - position) - Self.arrow.height / 2)
            }
    }
}

private struct LeftArrow: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

/// Explains the bar next to the planes
struct AltitudeLegend: View {
    let unit: AltitudeUnit
    
    var body: some View {
        HStack(spacing: 14) {
            AltitudeBar(position: 0.6)
            VStack(alignment: .leading, spacing: 1) {
                Text(AltitudeScale.maximumText(in: unit))
                Text("Altitude").fontWeight(.semibold)
                Text("0")
            }
            .font(.caption2)
        }
        .padding(8)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
        // Larger text would cover the map, and the exact altitude is in the list and in the details
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

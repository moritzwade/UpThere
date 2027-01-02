import SwiftUI
import MapKit

/// Detail view shown when a flight is selected
struct FlightDetailView: View {
    let flight: Flight
    @Bindable var viewModel: UpThereViewModel
    @Bindable var settings: AppSettings
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    
    @State private var cameraPosition: MapCameraPosition = .automatic
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    headerView
                    
                    if viewModel.isSelectedFlightOutdated {
                        outdatedNotice
                    }
                    
                    valueTiles
                    
                    if let trail = viewModel.selectedFlightTrail, trail.isValid {
                        trailMapView(trail: trail)
                    } else if viewModel.isLoadingTrail {
                        ProgressView("Loading flight trail...")
                            .frame(maxWidth: .infinity)
                            .padding()
                    }
                    
                    routeSection
                    aircraftSection
                    favoritesSection
                }
                .padding(.horizontal)
                .padding(.top, 8)
                .padding(.bottom, 40)
            }
            .navigationTitle("Flight Details")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .automatic) {
                    ShareLink(item: shareText) {
                        Label("Share", systemImage: "square.and.arrow.up")
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
    
    private var shareText: String {
        FlightShareText.text(
            for: flight,
            route: viewModel.selectedFlightRoute,
            altitudeUnit: settings.altitudeUnit,
            speedUnit: settings.speedUnit
        )
    }
    
    /// Explains why the values no longer change
    private var outdatedNotice: some View {
        Label {
            Text("No longer received. Last position at \(flight.lastContact, style: .time)")
        } icon: {
            Image(systemName: "antenna.radiowaves.left.and.right.slash")
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
    }
    
    // MARK: - Airline Info Helpers
    
    /// Airline info from local database (always available if callsign matches)
    private var localAirlineInfo: AirlineInfo? {
        guard let designator = flight.airlineDesignator else { return nil }
        return AirlineDatabase.lookup(icao: designator)
    }
    
    /// Logo URL — prefer API data, fall back to local database
    private var logoURL: URL? {
        // First try from API route data
        if let url = viewModel.selectedFlightRoute?.logoURL {
            return url
        }
        // Fall back to local database
        if let info = localAirlineInfo {
            return URL(string: "https://images.kiwi.com/airlines/64/\(info.iata).png")
        }
        return nil
    }
    
    /// Airline display name — prefer API data, fall back to local database
    private var airlineDisplayName: String? {
        if let name = viewModel.selectedFlightRoute?.formattedAirline {
            return name
        }
        if let info = localAirlineInfo {
            return "\(info.name) (\(info.icao))"
        }
        return nil
    }
    
    // MARK: - Header View
    
    private var headerView: some View {
        HStack(spacing: 12) {
            airlineLogo
            VStack(alignment: .leading, spacing: 2) {
                Text(flight.formattedCallsign)
                    .font(.title2)
                    .fontWeight(.bold)
                if let airline = airlineDisplayName {
                    Text(airline)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                if let route = viewModel.selectedFlightRoute?.formattedRoute {
                    Text(route)
                        .font(.headline)
                }
            }
            Spacer(minLength: 0)
            if let status = viewModel.selectedFlightRoute?.displayStatus {
                // The text has the normal color, colored text would be hard to read in light mode
                HStack(spacing: 6) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 8, height: 8)
                    Text(status)
                        .fontWeight(.semibold)
                }
                .font(.caption)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(statusColor.opacity(0.15), in: Capsule())
            }
        }
    }
    
    /// From the API or the local database
    @ViewBuilder
    private var airlineLogo: some View {
        if let url = logoURL {
            AsyncImage(url: url) { phase in
                if case .success(let image) = phase {
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 40, height: 40)
                } else {
                    airlineDesignatorBadge
                }
            }
            .accessibilityHidden(true)
        } else {
            airlineDesignatorBadge
                .accessibilityHidden(true)
        }
    }
    
    // MARK: - Altitude and Speed
    
    private var valueTiles: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 12))
            : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            ValueTile(
                title: "Altitude",
                value: flight.altitudeText(in: settings.altitudeUnit),
                note: flight.verticalTrend?.title,
                noteImage: flight.verticalTrend?.systemImage,
                color: AltitudeBand(flight: flight, unit: settings.altitudeUnit).color
            )
            ValueTile(
                title: "Speed",
                value: flight.speedText(in: settings.speedUnit),
                note: flight.trueTrack.map { "Heading \(Int($0))°" },
                noteImage: "safari",
                color: nil
            )
        }
        .fixedSize(horizontal: false, vertical: true)
    }
    
    // MARK: - Aircraft
    
    private var aircraftSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Aircraft").font(.headline)
            DetailRow(title: "Country of registration", value: flight.originCountry)
            DetailRow(title: "ICAO 24-bit address", value: flight.id.uppercased())
            if let position = flight.positionText {
                DetailRow(title: "Position", value: position)
            }
        }
    }
    
    // MARK: - Favorites
    
    private var favoritesSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Favorites").font(.headline)
            if let callsign = Favorite.callsign(of: flight) {
                FavoriteButton(store: viewModel.favorites, favorite: callsign)
            }
            FavoriteButton(store: viewModel.favorites, favorite: .aircraft(of: flight))
        }
    }
    
    /// Airline designator badge when logo is unavailable
    private var airlineDesignatorBadge: some View {
        Group {
            if let designator = flight.airlineDesignator {
                Text(designator)
                    .font(.system(size: 16, weight: .bold, design: .monospaced))
                    .foregroundStyle(Color.highlight)
                    .frame(width: 40, height: 40)
                    .background(Color.highlight.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            } else {
                Image(systemName: "airplane.circle.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(.secondary)
            }
        }
    }
    
    /// Status color based on route info
    private var statusColor: Color {
        guard let status = viewModel.selectedFlightRoute?.flightStatus?.lowercased() else { return .gray }
        switch status {
        case "active", "en-route", "en route":
            return .green
        case "landed":
            return .blue
        case "cancelled":
            return .red
        case "diverted":
            return .orange
        default:
            return .gray
        }
    }
    
    // MARK: - Route Section
    
    @ViewBuilder
    private var routeSection: some View {
        let route = viewModel.selectedFlightRoute
        let hasAirportData = route?.departureAirportIata != nil || route?.arrivalAirportIata != nil
        
        if hasAirportData {
            VStack(alignment: .leading, spacing: 12) {
                Text("Route").font(.headline)
                if let code = route?.departureAirportIata {
                    DetailRow(title: "Origin", value: code, note: route?.departureAirportName)
                }
                if let code = route?.arrivalAirportIata {
                    DetailRow(title: "Destination", value: code, note: route?.arrivalAirportName)
                }
                if let arrival = route?.estimatedArrival {
                    DetailRow(title: "Estimated arrival", value: arrival.formatted(date: .omitted, time: .shortened))
                } else if let arrival = route?.scheduledArrival {
                    DetailRow(title: "Scheduled arrival", value: arrival.formatted(date: .omitted, time: .shortened))
                }
            }
        } else if viewModel.isLoadingRoute {
            ProgressView("Loading route info...")
                .frame(maxWidth: .infinity)
        }
    }
    
    // MARK: - Trail Map View
    
    @ViewBuilder
    private func trailMapView(trail: FlightTrail) -> some View {
        Group {
            Map(position: $cameraPosition) {
                // Trail polyline
                MapPolyline(coordinates: trail.coordinates)
                    .stroke(.white.opacity(0.8), lineWidth: 6)
                MapPolyline(coordinates: trail.coordinates)
                    .stroke(Color.highlight, lineWidth: 3)
                
                // Current position marker
                if let currentCoord = flight.coordinate {
                    Annotation("Current position", coordinate: currentCoord) {
                        FlightMarker(flight: flight, altitudeUnit: settings.altitudeUnit, isSelected: true)
                    }
                    .annotationTitles(.hidden)
                }
                
                // Trail start marker
                if let startCoord = trail.positions.first?.coordinate {
                    Annotation("Start", coordinate: startCoord) {
                        Circle()
                            .fill(.green)
                            .frame(width: 10, height: 10)
                    }
                }
            }
            .frame(height: 200)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .onAppear {
                // Set camera to show the full trail
                if let coordinateRegion = trail.coordinateRegion {
                    cameraPosition = .region(coordinateRegion)
                }
            }
        }
    }
}

/// One of the values that people look for first
private struct ValueTile: View {
    let title: String
    /// Nil if the aircraft does not report it
    let value: String?
    let note: String?
    let noteImage: String?
    /// Color of the altitude on the map
    let color: Color?
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                if let color {
                    Circle()
                        .fill(color)
                        .frame(width: 10, height: 10)
                }
                Text(title)
                    .foregroundStyle(.secondary)
            }
            .font(.subheadline)
            Text(value ?? "Unknown")
                .font(.title2)
                .fontWeight(.semibold)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            if let note {
                HStack(spacing: 4) {
                    if let noteImage {
                        Image(systemName: noteImage)
                            .accessibilityHidden(true)
                    }
                    Text(note)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .combine)
    }
}

/// Title and value side by side, or below each other if they don't fit
private struct DetailRow: View {
    let title: String
    let value: String
    var note: String?
    
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 16) {
                titleText
                Spacer(minLength: 0)
                VStack(alignment: .trailing) { valueTexts }
            }
            .lineLimit(1)
            VStack(alignment: .leading, spacing: 2) {
                titleText
                valueTexts
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
    
    private var titleText: some View {
        Text(title)
            .foregroundStyle(.secondary)
    }
    
    @ViewBuilder
    private var valueTexts: some View {
        Text(value)
            .fontWeight(.medium)
        if let note {
            Text(note)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

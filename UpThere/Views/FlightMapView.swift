import SwiftUI
import MapKit

/// Flight selection callback type
typealias FlightSelectionHandler = (Flight) -> Void

/// Map view showing flights as annotations
struct FlightMapView: View {
    @Bindable var viewModel: UpThereViewModel
    @Bindable var settings: AppSettings
    var onFlightTapped: FlightSelectionHandler?
    @Binding var showDetail: Bool
    var onShowPlaces: () -> Void = {}
    
    @State private var cameraPosition: MapCameraPosition = .automatic
    /// What the camera was last centered on, so that it only moves when that changes
    @State private var centeredArea: Area?
    
    private struct Area: Equatable {
        let placeID: SavedPlace.ID?
    }
    @Namespace private var mapScope
    
    var body: some View {
        ZStack {
            Map(position: $cameraPosition, scope: mapScope) {
                // User location
                if let location = viewModel.userLocation {
                    Annotation("You", coordinate: location.coordinate) {
                        Circle()
                            .fill(.blue)
                            .frame(width: 12, height: 12)
                            .overlay {
                                Circle()
                                    .stroke(.white, lineWidth: 2)
                            }
                    }
                }
                
                // Chosen place
                if let place = viewModel.places.selected {
                    Marker(place.name, systemImage: "mappin", coordinate: place.location.coordinate)
                        .tint(Color.accentColor)
                }
                
                // Flight trails (polylines) - accumulated 5-minute trails
                ForEach(viewModel.filteredTrails) { trail in
                    if trail.isValid {
                        let isSelected = viewModel.isSelected(trail.id)
                        MapPolyline(coordinates: trail.coordinates)
                            .stroke(isSelected ? Color.highlight : Color.highlight.opacity(0.5), lineWidth: isSelected ? 2.5 : 1.5)
                    }
                }
                
                // Selected flight complete trail (from API)
                if let selectedTrail = viewModel.selectedFlightTrail, selectedTrail.isValid {
                    MapPolyline(coordinates: selectedTrail.coordinates)
                        .stroke(.white.opacity(0.8), lineWidth: 6)
                    MapPolyline(coordinates: selectedTrail.coordinates)
                        .stroke(Color.highlight, lineWidth: 3)
                }
                
                // Flight markers
                ForEach(viewModel.filteredFlights) { flight in
                    if let coordinate = flight.coordinate {
                        Annotation(flight.formattedCallsign, coordinate: coordinate) {
                            FlightAnnotationView(flight: flight, viewModel: viewModel, settings: settings) {
                                onFlightTapped?(flight)
                            }
                        }
                    }
                }
            }
            .onTapGesture {
                // Tap on empty map area → deselect
                viewModel.selectFlight(nil)
            }
            .mapStyle(settings.mapStyle.mapStyle)
            .mapControls {
                MapScaleView()
            }
            
            // All buttons share one stack, so the native map buttons can't overlap the custom ones.
            // Nothing is added to it while the app is used, so that no button moves.
            VStack(spacing: 12) {
                HStack(alignment: .top) {
                    AltitudeLegend(unit: settings.altitudeUnit)
                    Spacer()
                    VStack(spacing: 12) {
                        refreshButton
                        placesButton
                        MapUserLocationButton(scope: mapScope)
                        MapCompass(scope: mapScope)
                    }
                    .buttonBorderShape(.circle)
                }
                Spacer()
                if let flight = viewModel.selectedFlight {
                    SelectedFlightCard(
                        flight: flight,
                        settings: settings,
                        isOutdated: viewModel.isSelectedFlightOutdated
                    ) {
                        showDetail = true
                    }
                }
                if let error = viewModel.errorMessage {
                    errorBanner(message: error)
                } else if viewModel.trackingStatus != .showingFlights {
                    TrackingStatusBanner(status: viewModel.trackingStatus)
                }
            }
            .padding()
            .padding(.bottom, Self.legalLinkHeight)
        }
        .mapScope(mapScope)
        .navigationTitle("Map")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .task(id: viewModel.searchCenter) {
            // Center when the location is first available, and when another place is chosen
            let area = Area(placeID: viewModel.places.selected?.id)
            if centeredArea != area, let location = viewModel.searchCenter {
                cameraPosition = .region(MKCoordinateRegion(
                    center: location.coordinate,
                    latitudinalMeters: 150_000,
                    longitudinalMeters: 150_000
                ))
                centeredArea = area
            }
        }
    }
    
    /// Kept free at the bottom for the Apple Maps logo and legal link
    private static let legalLinkHeight: CGFloat = 16
    
    private var refreshButton: some View {
        Button {
            Task {
                await viewModel.refreshFlights()
            }
        } label: {
            // Both are always there, so that the size stays the same
            ZStack {
                Image(systemName: "arrow.clockwise")
                    .font(.title2)
                    .opacity(viewModel.isLoading ? 0 : 1)
                ProgressView()
                    .controlSize(.small)
                    .opacity(viewModel.isLoading ? 1 : 0)
            }
            .frame(width: 44, height: 44)
            .background(.regularMaterial, in: Circle())
        }
        // The button has a fixed size, like the map buttons of the system
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityLabel("Refresh flights")
        .disabled(viewModel.searchCenter == nil)
    }
    
    private var placesButton: some View {
        Button(action: onShowPlaces) {
            Image(systemName: viewModel.places.selected == nil ? "mappin.and.ellipse" : "mappin.circle.fill")
                .font(.title2)
                .frame(width: 44, height: 44)
                .background(.regularMaterial, in: Circle())
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityLabel("Places")
        .accessibilityValue(viewModel.places.selected?.name ?? "Current location")
    }
    
    private func errorBanner(message: String) -> some View {
        HStack {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Color.highlight)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(message)
                if viewModel.isShowingOldFlights, let date = viewModel.lastUpdateTime {
                    OldFlightsText(date: date)
                        .fontWeight(.semibold)
                }
            }
            .font(.subheadline)
            Spacer()
        }
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
    }
}

/// Custom annotation view for flights.
/// Reads the selection itself instead of getting it as a value: MapKit decides when it redraws the
/// content of an annotation, and a marker with an old value would look selected when it is not.
struct FlightAnnotationView: View {
    let flight: Flight
    let viewModel: UpThereViewModel
    let settings: AppSettings
    let onTapped: () -> Void
    
    private var isSelected: Bool {
        viewModel.isSelected(flight.id)
    }
    
    private var isFavorite: Bool {
        viewModel.favorites.isFavorite(flight)
    }
    
    var body: some View {
        Button(action: onTapped) {
            FlightMarker(flight: flight, altitudeUnit: settings.altitudeUnit, isSelected: isSelected, isFavorite: isFavorite)
                // Flights from an earlier request are no longer where they are shown
                .opacity(viewModel.isShowingOldFlights ? 0.6 : 1)
                .shadow(radius: 2)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        // The marker has to fit on the map, the values are also in the list and in the card
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityLabel(flight.accessibilityText(
            altitudeUnit: settings.altitudeUnit,
            speedUnit: settings.speedUnit,
            isFavorite: isFavorite
        ))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("marker-\(flight.id)")
    }
}

/// Shows at the bottom of the map which flight is selected, and opens its details
struct SelectedFlightCard: View {
    let flight: Flight
    @Bindable var settings: AppSettings
    let isOutdated: Bool
    let onShowDetails: () -> Void
    
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    
    var body: some View {
        Button(action: onShowDetails) {
            HStack(spacing: 12) {
                // Large text needs the whole width
                if !dynamicTypeSize.isAccessibilitySize {
                    FlightMarker(flight: flight, altitudeUnit: settings.altitudeUnit)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(flight.formattedCallsign)
                        .font(.headline)
                        .lineLimit(1)
                    if let values {
                        Text(values)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
                if !dynamicTypeSize.isAccessibilitySize {
                    Text("Details")
                        .font(.subheadline)
                }
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
        .frame(maxWidth: 420)
        // The map has to stay visible. At this size, every value still fits on one line.
        .dynamicTypeSize(...DynamicTypeSize.accessibility3)
        .accessibilityHint("Shows the details")
        .accessibilityIdentifier("selectedFlightCard")
    }
    
    private var values: String? {
        if isOutdated { return "No longer received" }
        let values = [
            flight.altitudeText(in: settings.altitudeUnit),
            flight.speedText(in: settings.speedUnit)
        ].compactMap { $0 }
        return values.isEmpty ? nil : values.joined(separator: " · ")
    }
}

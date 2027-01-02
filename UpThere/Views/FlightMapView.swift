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
    
    @State private var cameraPosition: MapCameraPosition = .automatic
    @State private var hasInitialLocationSet = false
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
                
                // Flight trails (polylines) - accumulated 5-minute trails
                ForEach(viewModel.filteredTrails) { trail in
                    if trail.isValid {
                        let isSelected = viewModel.isSelected(trail.id)
                        MapPolyline(coordinates: trail.coordinates)
                            .stroke(isSelected ? Color.orange : Color.orange.opacity(0.35), lineWidth: isSelected ? 2.5 : 1.5)
                    }
                }
                
                // Selected flight complete trail (from API)
                if let selectedTrail = viewModel.selectedFlightTrail, selectedTrail.isValid {
                    MapPolyline(coordinates: selectedTrail.coordinates)
                        .stroke(Color.orange, lineWidth: 3)
                }
                
                // Flight markers
                ForEach(viewModel.filteredFlights) { flight in
                    if let coordinate = flight.coordinate {
                        Annotation(flight.formattedCallsign, coordinate: coordinate) {
                            FlightAnnotationView(flight: flight, viewModel: viewModel)
                                .onTapGesture {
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
            
            // All buttons share one stack, so the native map buttons can't overlap the custom ones
            VStack {
                HStack {
                    Spacer()
                    VStack(spacing: 12) {
                        // Details button - shown when a flight is selected
                        if viewModel.selectedFlight != nil {
                            detailsButton
                        }
                        refreshButton
                        MapUserLocationButton(scope: mapScope)
                        MapCompass(scope: mapScope)
                    }
                    .buttonBorderShape(.circle)
                }
                Spacer()
                if let error = viewModel.errorMessage {
                    errorBanner(message: error)
                } else if viewModel.trackingStatus != .showingFlights {
                    TrackingStatusBanner(status: viewModel.trackingStatus)
                }
            }
            .padding()
        }
        .mapScope(mapScope)
        .navigationTitle("Flights")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .task(id: viewModel.userLocation) {
            // Center on user location when first available
            if !hasInitialLocationSet, let location = viewModel.userLocation {
                cameraPosition = .region(MKCoordinateRegion(
                    center: location.coordinate,
                    latitudinalMeters: 150_000,
                    longitudinalMeters: 150_000
                ))
                hasInitialLocationSet = true
            }
        }
    }
    
    private var detailsButton: some View {
        Button {
            showDetail = true
        } label: {
            Image(systemName: "info.circle")
                .font(.title2)
                .padding(10)
                .background(.regularMaterial, in: Circle())
        }
    }
    
    private var refreshButton: some View {
        Button {
            Task {
                await viewModel.refreshFlights()
            }
        } label: {
            if viewModel.isLoading {
                ProgressView()
                    .frame(width: 44, height: 44)
            } else {
                Image(systemName: "arrow.clockwise")
                    .font(.title2)
                    .padding(10)
                    .background(.regularMaterial, in: Circle())
            }
        }
        .disabled(viewModel.userLocation == nil)
    }
    
    private func errorBanner(message: String) -> some View {
        HStack {
            Image(systemName: "exclamationmark.triangle.fill")
            Text(message)
                .font(.caption)
            Spacer()
        }
        .padding()
        .background(.orange.opacity(0.9))
        .foregroundColor(.white)
        .cornerRadius(10)
    }
}

/// Custom annotation view for flights.
/// Reads the selection itself instead of getting it as a value: MapKit decides when it redraws the
/// content of an annotation, and a marker with an old value would look selected when it is not.
struct FlightAnnotationView: View {
    let flight: Flight
    let viewModel: UpThereViewModel
    
    private var isSelected: Bool {
        viewModel.isSelected(flight.id)
    }
    
    var body: some View {
        Image(systemName: "airplane")
            .font(.title2)
            .foregroundColor(.orange)
            .rotationEffect(.degrees(flight.iconRotationDegrees))
            .padding(8)
            .background(isSelected ? Color.orange.opacity(0.3) : Color.white.opacity(0.9), in: Circle())
            .overlay {
                Circle()
                    .stroke(isSelected ? Color.orange : Color.gray.opacity(0.3), lineWidth: isSelected ? 3 : 1)
            }
            .shadow(radius: 2)
    }
}

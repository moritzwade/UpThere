import SwiftUI
import CoreLocation

/// List view showing all flights
struct FlightListView: View {
    @Bindable var viewModel: UpThereViewModel
    @Bindable var settings: AppSettings
    var onFlightTapped: FlightSelectionHandler?
    @Binding var showDetail: Bool
    @State private var sortOrder = SortOrder.distance
    
    /// Whether the sidebar is visible in a split view context
    var isSidebarVisible: Bool = true
    
    enum SortOrder: String, CaseIterable {
        case callsign = "Callsign"
        case altitude = "Altitude"
        case distance = "Distance"
    }
    
    var sortedFlights: [Flight] {
        let location = viewModel.userLocation ?? LocationService.defaultLocation
        
        switch sortOrder {
        case .callsign:
            return viewModel.filteredFlights.sorted { $0.callsign < $1.callsign }
        case .altitude:
            return viewModel.filteredFlights.sorted { ($0.baroAltitude ?? 0) > ($1.baroAltitude ?? 0) }
        case .distance:
            return viewModel.filteredFlights.sorted {
                ($0.distanceKm(from: location) ?? .infinity) < ($1.distanceKm(from: location) ?? .infinity)
            }
        }
    }
    
    var body: some View {
        List(sortedFlights) { flight in
            FlightRowView(
                flight: flight,
                userLocation: viewModel.userLocation,
                settings: settings,
                isSelected: viewModel.selectedFlight?.id == flight.id,
                onTapped: { onFlightTapped?(flight) },
                showDetail: $showDetail
            )
            .listRowBackground(
                viewModel.selectedFlight?.id == flight.id
                    ? Color.orange.opacity(0.1)
                    : Color.clear
            )
        }
        .listStyle(.plain)
        .refreshable {
            await viewModel.refreshFlights()
        }
        .navigationTitle("Flights (\(viewModel.filteredFlights.count))")
        .toolbar {
            if isSidebarVisible {
                ToolbarItem(placement: .primaryAction) {
                    sortMenu
                }
            }
        }
        .overlay {
            if viewModel.flights.isEmpty {
                if !viewModel.isLoading {
                    emptyStateView
                }
            } else if viewModel.filteredFlights.isEmpty {
                ContentUnavailableView.search(text: viewModel.searchText)
            }
        }
    }
    
    private var sortMenu: some View {
        Menu {
            ForEach(SortOrder.allCases, id: \.self) { order in
                Button {
                    sortOrder = order
                } label: {
                    HStack {
                        Text(order.rawValue)
                        if sortOrder == order {
                            Image(systemName: "checkmark")
                        }
                    }
                }
            }
        } label: {
            Image(systemName: "arrow.up.arrow.down")
        }
    }
    
    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "airplane.circle")
                .font(.system(size: 60))
                .foregroundColor(.secondary)
            Text("No Flights")
                .font(.title2)
                .fontWeight(.semibold)
            Text("No flights detected in your area")
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }
}

/// Row view for a single flight in the list
struct FlightRowView: View {
    let flight: Flight
    let userLocation: CLLocation?
    @Bindable var settings: AppSettings
    let isSelected: Bool
    let onTapped: () -> Void
    @Binding var showDetail: Bool
    
    var body: some View {
        HStack(spacing: 12) {
            // Flight icon with rotation (always first, aligned for all rows)
            Image(systemName: "airplane")
                .font(.title2)
                .foregroundColor(.orange)
                .rotationEffect(.degrees(flight.iconRotationDegrees))
                .frame(width: 40)
            
            // Selection indicator (info button for selected flights)
            if isSelected {
                Button {
                    showDetail = true
                } label: {
                    Image(systemName: "info.circle")
                        .foregroundColor(.orange)
                        .font(.title3)
                }
                .buttonStyle(.plain)
            }
            
            VStack(alignment: .leading, spacing: 4) {
                Text(flight.formattedCallsign)
                    .font(.headline)
                    .fontWeight(.bold)
                
                HStack(spacing: 8) {
                    if let altitude = settings.altitudeUnit == .meters ? flight.baroAltitude : flight.altitudeFeet {
                        Label("\(Int(altitude).formatted()) \(settings.altitudeUnit.symbol)", systemImage: "arrow.up.and.down")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    if let speed = settings.speedUnit == .kmh ? flight.speedKmh : flight.speedKnots {
                        Label("\(Int(speed)) \(settings.speedUnit.symbol)", systemImage: "speedometer")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 4) {
                if let distance = flight.distanceKm(from: userLocation ?? LocationService.defaultLocation) {
                    Text("\(Int(distance)) km")
                        .font(.subheadline)
                        .fontWeight(.medium)
                }
                
                Text(flight.originCountry)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture {
            onTapped()
        }
    }
}

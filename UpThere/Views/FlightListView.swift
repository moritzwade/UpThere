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
        switch sortOrder {
        case .callsign:
            return viewModel.filteredFlights.sorted { $0.callsign < $1.callsign }
        case .altitude:
            return viewModel.filteredFlights.sorted { ($0.baroAltitude ?? 0) > ($1.baroAltitude ?? 0) }
        case .distance:
            guard let location = viewModel.userLocation else { return viewModel.filteredFlights }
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
                isSelected: viewModel.isSelected(flight.id),
                onTapped: { onFlightTapped?(flight) },
                showDetail: $showDetail
            )
            .listRowBackground(
                viewModel.isSelected(flight.id)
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
                TrackingStatusPlaceholder(status: viewModel.trackingStatus)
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
            
            VStack(alignment: .leading, spacing: 4) {
                Text(flight.formattedCallsign)
                    .font(.headline)
                    .fontWeight(.bold)
                
                HStack(spacing: 8) {
                    if let altitude = flight.altitudeText(in: settings.altitudeUnit) {
                        valueLabel(altitude, systemImage: "arrow.up.and.down")
                    }
                    
                    if let speed = flight.speedText(in: settings.speedUnit) {
                        valueLabel(speed, systemImage: "speedometer")
                    }
                }
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 4) {
                if let userLocation, let distance = flight.distanceKm(from: userLocation) {
                    Text("\(Int(distance)) km")
                        .font(.subheadline)
                        .fontWeight(.medium)
                }
                
                Text(flight.originCountry)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            // The place is always reserved, so that the text doesn't move with the selection
            ZStack {
                if isSelected {
                    Button {
                        showDetail = true
                    } label: {
                        Image(systemName: "info.circle")
                            .foregroundColor(.orange)
                            .font(.title3)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Details")
                    .accessibilityIdentifier("flightDetails")
                }
            }
            .frame(width: 32)
            .frame(minHeight: 32)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture {
            onTapped()
        }
    }
    
    /// Not a `Label`, because a list adds wide spacing to it and breaks the unit into the next line
    private func valueLabel(_ text: String, systemImage: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: systemImage)
            Text(text)
                .lineLimit(1)
        }
        .font(.caption)
        .foregroundColor(.secondary)
    }
}

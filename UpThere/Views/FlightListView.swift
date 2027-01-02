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
            guard let location = viewModel.searchCenter else { return viewModel.filteredFlights }
            return viewModel.filteredFlights.sorted {
                ($0.distanceKm(from: location) ?? .infinity) < ($1.distanceKm(from: location) ?? .infinity)
            }
        }
    }
    
    var body: some View {
        List {
            if viewModel.isShowingOldFlights, let date = viewModel.lastUpdateTime {
                HStack(spacing: 8) {
                    Image(systemName: "clock.arrow.circlepath")
                        .foregroundStyle(Color.highlight)
                        .accessibilityHidden(true)
                    OldFlightsText(date: date)
                }
                .font(.subheadline)
            }
            ForEach(sortedFlights) { flight in
                FlightRowView(
                    flight: flight,
                    center: viewModel.searchCenter,
                    settings: settings,
                    isSelected: viewModel.isSelected(flight.id),
                    isFavorite: viewModel.favorites.isFavorite(flight),
                    onTapped: { onFlightTapped?(flight) },
                    showDetail: $showDetail
                )
                .listRowBackground(
                    viewModel.isSelected(flight.id)
                        ? Color.highlight.opacity(0.12)
                        : Color.clear
                )
            }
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
            Label("Sort", systemImage: "arrow.up.arrow.down")
        }
    }
}

/// Row view for a single flight in the list
struct FlightRowView: View {
    let flight: Flight
    /// The user or the chosen place
    let center: CLLocation?
    @Bindable var settings: AppSettings
    let isSelected: Bool
    let isFavorite: Bool
    let onTapped: () -> Void
    @Binding var showDetail: Bool
    
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    
    private var distanceKm: Double? {
        center.flatMap { flight.distanceKm(from: $0) }
    }
    
    var body: some View {
        HStack(spacing: 12) {
            Button(action: onTapped) {
                content
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(flight.accessibilityText(
                altitudeUnit: settings.altitudeUnit,
                speedUnit: settings.speedUnit,
                distanceKm: distanceKm,
                isFavorite: isFavorite
            ))
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .accessibilityIdentifier("row-\(flight.id)")
            
            // The place is always reserved, so that the text doesn't move with the selection
            ZStack {
                if isSelected {
                    Button {
                        showDetail = true
                    } label: {
                        Image(systemName: "info.circle")
                            .foregroundStyle(Color.highlight)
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
    }
    
    /// Side by side, or stacked when the text is so large that it would not fit
    @ViewBuilder
    private var content: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 4) {
                icon
                callsign
                values
                distance
                country
            }
        } else {
            HStack(spacing: 12) {
                icon
                    .frame(width: 40)
                VStack(alignment: .leading, spacing: 4) {
                    callsign
                    values
                }
                // A long country name wraps, the values don't
                .layoutPriority(1)
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 4) {
                    distance
                    country
                        .multilineTextAlignment(.trailing)
                }
            }
        }
    }
    
    private var icon: some View {
        FlightMarker(flight: flight, altitudeUnit: settings.altitudeUnit, font: .subheadline, isFavorite: isFavorite)
    }
    
    private var callsign: some View {
        Text(flight.formattedCallsign)
            .font(.headline)
            .fontWeight(.bold)
    }
    
    /// A number and its unit always stay on one line
    private var values: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) { valueLabels }
            VStack(alignment: .leading, spacing: 4) { valueLabels }
        }
        .font(.caption)
        .foregroundColor(.secondary)
        .lineLimit(1)
    }
    
    @ViewBuilder
    private var valueLabels: some View {
        if let altitude = flight.altitudeText(in: settings.altitudeUnit) {
            valueLabel(altitude, systemImage: "arrow.up.and.down")
        }
        if let speed = flight.speedText(in: settings.speedUnit) {
            valueLabel(speed, systemImage: "speedometer")
        }
    }
    
    /// Not a `Label`, because a list adds wide spacing to it
    private func valueLabel(_ text: String, systemImage: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: systemImage)
            Text(text)
        }
    }
    
    @ViewBuilder
    private var distance: some View {
        if let distanceKm {
            Text("\(Int(distanceKm))\u{00A0}km")
                .font(.subheadline)
                .fontWeight(.medium)
                .lineLimit(1)
        }
    }
    
    /// The country of registration, which says nothing about where the flight started
    private var country: some View {
        Text("Reg. \(flight.originCountry)")
            .font(.caption)
            .foregroundColor(.secondary)
    }
}

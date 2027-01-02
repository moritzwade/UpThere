import SwiftUI

/// All favorites, and whether each one is among the loaded flights
struct FavoritesView: View {
    let viewModel: UpThereViewModel
    @Bindable var settings: AppSettings
    /// Called with the flight when a favorite that is loaded is tapped
    let onShow: (Flight) -> Void
    
    var body: some View {
        List {
            ForEach(viewModel.favorites.favorites) { favorite in
                row(favorite)
                    .contextMenu {
                        Button("Remove", systemImage: "trash", role: .destructive) {
                            viewModel.favorites.remove(favorite)
                        }
                    }
            }
            .onDelete { offsets in
                offsets.map { viewModel.favorites.favorites[$0] }.forEach(viewModel.favorites.remove)
            }
        }
        .overlay {
            if viewModel.favorites.favorites.isEmpty {
                ContentUnavailableView(
                    "No Favorites",
                    systemImage: "star",
                    description: Text("Add a callsign or an aircraft in the details of a flight.")
                )
            }
        }
        .navigationTitle("Favorites")
    }
    
    /// A favorite that is not loaded is no button. A disabled one would be too pale to read.
    @ViewBuilder
    private func row(_ favorite: Favorite) -> some View {
        let flight = viewModel.flights.first { favorite.matches($0) }
        Group {
            if let flight {
                Button {
                    onShow(flight)
                } label: {
                    content(favorite, flight: flight)
                }
                .buttonStyle(.plain)
            } else {
                content(favorite, flight: nil)
                    .accessibilityElement(children: .combine)
            }
        }
        .accessibilityIdentifier("favorite-\(favorite.id)")
    }
    
    private func content(_ favorite: Favorite, flight: Flight?) -> some View {
        HStack(spacing: 12) {
            Group {
                if let flight {
                    FlightMarker(flight: flight, altitudeUnit: settings.altitudeUnit, font: .subheadline)
                } else {
                    Image(systemName: "star")
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
            }
            .frame(minWidth: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(favorite.title)
                    .font(.headline)
                Text(favorite.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(flight.map(values) ?? "Not among the loaded flights")
                    .font(.caption)
            }
            Spacer(minLength: 0)
            if flight != nil {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
        }
        .contentShape(Rectangle())
    }
    
    private func values(_ flight: Flight) -> String {
        let values = [
            flight.altitudeText(in: settings.altitudeUnit),
            flight.speedText(in: settings.speedUnit)
        ].compactMap { $0 }
        return (["Loaded now"] + values).joined(separator: " · ")
    }
}

/// Adds or removes one favorite
struct FavoriteButton: View {
    let store: FavoritesStore
    let favorite: Favorite
    
    private var isOn: Bool { store.contains(favorite) }
    
    var body: some View {
        Button {
            store.toggle(favorite)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: isOn ? "star.fill" : "star")
                    .foregroundStyle(Color.highlight)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(favorite.kind == .callsign ? "Callsign \(favorite.title)" : "Aircraft \(favorite.title)")
                    Text(favorite.kind == .callsign ? "This flight, with any aircraft" : "This aircraft, on any flight")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityHint(isOn ? "Removes it from the favorites" : "Adds it to the favorites")
        .accessibilityIdentifier("toggle-\(favorite.kind.rawValue)")
    }
}

import SwiftUI

/// Switches between the current location and saved places, and manages the places
struct PlacesView: View {
    let viewModel: UpThereViewModel
    
    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""
    @State private var results: [PlaceResult] = []
    @State private var searchState = SearchState.idle
    @State private var renamedPlace: SavedPlace?
    @State private var newName = ""
    
    private enum SearchState: Equatable {
        case idle, searching, finished, failed
    }
    
    var body: some View {
        NavigationStack {
            List {
                Section("Show flights around") {
                    row(title: "Current location", systemImage: "location", isSelected: viewModel.places.selected == nil) {
                        choose(nil)
                    }
                    .accessibilityIdentifier("place-current")
                    ForEach(viewModel.places.places) { place in
                        savedRow(place)
                    }
                    .onDelete { offsets in
                        offsets.map { viewModel.places.places[$0] }.forEach(viewModel.removePlace)
                    }
                }
                Section("Add a place") {
                    searchField
                    searchResults
                }
            }
            .navigationTitle("Places")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .alert("Rename Place", isPresented: isRenaming, presenting: renamedPlace) { place in
                TextField("Name", text: $newName)
                Button("Cancel", role: .cancel) {}
                Button("Rename") { viewModel.places.rename(place, to: newName) }
            }
        }
        #if os(macOS)
        .frame(minWidth: 400, minHeight: 460)
        #endif
    }
    
    private var isRenaming: Binding<Bool> {
        Binding { renamedPlace != nil } set: { if !$0 { renamedPlace = nil } }
    }
    
    // MARK: - Saved Places
    
    private func savedRow(_ place: SavedPlace) -> some View {
        HStack {
            row(title: place.name, systemImage: "mappin.and.ellipse", isSelected: viewModel.places.selected?.id == place.id) {
                choose(place)
            }
            .accessibilityIdentifier("place-\(place.name)")
            Menu {
                Button("Rename", systemImage: "pencil") {
                    newName = place.name
                    renamedPlace = place
                }
                Button("Delete", systemImage: "trash", role: .destructive) {
                    viewModel.removePlace(place)
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .frame(minWidth: 32, minHeight: 32)
            }
            .fixedSize()
            .accessibilityLabel("Edit \(place.name)")
        }
    }
    
    private func row(title: String, systemImage: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: systemImage)
                    .foregroundStyle(.tint)
                    .frame(minWidth: 28)
                    .accessibilityHidden(true)
                Text(title)
                Spacer(minLength: 0)
                if isSelected {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.tint)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
    
    private func choose(_ place: SavedPlace?) {
        viewModel.selectPlace(place)
        dismiss()
    }
    
    // MARK: - Search
    
    private var searchField: some View {
        TextField("Name or airport", text: $searchText)
            .submitLabel(.search)
            .autocorrectionDisabled()
            .onSubmit { Task { await search() } }
            .accessibilityIdentifier("placeSearch")
    }
    
    @ViewBuilder
    private var searchResults: some View {
        switch searchState {
        case .idle:
            EmptyView()
        case .searching:
            ProgressView()
                .frame(maxWidth: .infinity)
        case .failed:
            Text("The search failed. Check the connection and try again.")
                .foregroundStyle(.secondary)
        case .finished where results.isEmpty:
            Text("Nothing found")
                .foregroundStyle(.secondary)
        case .finished:
            ForEach(results) { result in
                Button {
                    add(result)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "plus.circle")
                            .foregroundStyle(.tint)
                            .frame(minWidth: 28)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(result.name)
                            if let detail = result.detail, detail != result.name {
                                Text(detail)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Saves the place and shows its flights")
            }
        }
    }
    
    private func search() async {
        let text = searchText.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        searchState = .searching
        do {
            results = try await viewModel.placeSearch.places(matching: text)
            searchState = .finished
        } catch {
            // Logged by the search
            searchState = .failed
        }
    }
    
    private func add(_ result: PlaceResult) {
        let place = SavedPlace(name: result.name, latitude: result.latitude, longitude: result.longitude)
        viewModel.places.add(place)
        choose(place)
    }
}

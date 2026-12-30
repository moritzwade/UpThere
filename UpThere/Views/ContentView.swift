import SwiftUI

/// Adaptive content view - split view on iPad, tab view on iPhone
struct ContentView: View {
    @State private var viewModel: UpThereViewModel
    @State private var settings: AppSettings
    @State private var showDetail = false
    @State private var columnVisibility = NavigationSplitViewVisibility.automatic
    @State private var isShowingSettings = false
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    
    init(settings: AppSettings = .shared) {
        self.settings = settings
        self._viewModel = State(initialValue: UpThereViewModel(settings: settings))
    }
    
    var body: some View {
        Group {
            if horizontalSizeClass == .regular {
                // iPad: Split view with list and map
                NavigationSplitView(columnVisibility: $columnVisibility) {
                    FlightListView(
                        viewModel: viewModel,
                        settings: settings,
                        onFlightTapped: { viewModel.selectFlight($0) },
                        showDetail: $showDetail,
                        isSidebarVisible: columnVisibility != .detailOnly
                    )
                    .navigationSplitViewColumnWidth(min: 300, ideal: 350, max: 400)
                    .searchable(text: $viewModel.searchText, prompt: searchPrompt)
                } detail: {
                    FlightMapView(
                        viewModel: viewModel,
                        settings: settings,
                        onFlightTapped: { viewModel.selectFlight($0) },
                        showDetail: $showDetail
                    )
                    #if os(iOS)
                    .toolbar { settingsToolbarItem }
                    #endif
                }
            } else {
                // iPhone: Tab-based navigation
                TabView {
                    NavigationStack {
                        // The divider keeps the map from extending under the search field, which would be unreadable
                        VStack(spacing: 0) {
                            Divider()
                            FlightMapView(
                                viewModel: viewModel,
                                settings: settings,
                                onFlightTapped: { viewModel.selectFlight($0) },
                                showDetail: $showDetail
                            )
                        }
                        .searchable(text: $viewModel.searchText, prompt: searchPrompt)
                        #if os(iOS)
                        .toolbar { settingsToolbarItem }
                        #endif
                    }
                    .tabItem {
                        Label("Map", systemImage: "map")
                    }
                    
                    NavigationStack {
                        FlightListView(
                            viewModel: viewModel,
                            settings: settings,
                            onFlightTapped: { viewModel.selectFlight($0) },
                            showDetail: $showDetail
                        )
                        .searchable(text: $viewModel.searchText, prompt: searchPrompt)
                        #if os(iOS)
                        .toolbar { settingsToolbarItem }
                        #endif
                    }
                    .tabItem {
                        Label("Flights", systemImage: "airplane")
                    }
                }
            }
        }
        .onAppear {
            viewModel.startTracking()
        }
        .onDisappear {
            viewModel.stopTracking()
        }
        .sheet(isPresented: $showDetail) {
            if let flight = viewModel.selectedFlight {
                FlightDetailView(flight: flight, viewModel: viewModel, settings: settings)
            }
        }
        .sheet(isPresented: $isShowingSettings) {
            SettingsView(settings: settings)
        }
        #if os(macOS)
        .toolbar { settingsToolbarItem }
        #endif
    }
    
    private let searchPrompt = "Callsign or airline"
    
    // On iOS, toolbar items only show up inside a navigation container
    private var settingsToolbarItem: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Button {
                isShowingSettings = true
            } label: {
                Label("Settings", systemImage: "gearshape")
            }
        }
    }
}

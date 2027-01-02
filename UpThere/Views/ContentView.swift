import SwiftUI

/// Adaptive content view - split view on iPad, tab view on iPhone
struct ContentView: View {
    @State private var viewModel: UpThereViewModel
    @State private var settings: AppSettings
    @State private var showDetail = false
    @State private var columnVisibility = NavigationSplitViewVisibility.automatic
    @State private var isShowingSettings = false
    @State private var isShowingFavorites = false
    @State private var isShowingPlaces = false
    @State private var selectedTab = AppTab.map
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    
    init(settings: AppSettings = .shared, viewModel: UpThereViewModel? = nil) {
        self.settings = settings
        self._viewModel = State(initialValue: viewModel ?? UpThereViewModel(settings: settings))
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
                    .toolbar { favoritesToolbarItem }
                } detail: {
                    FlightMapView(
                        viewModel: viewModel,
                        settings: settings,
                        onFlightTapped: { viewModel.selectFlight($0) },
                        showDetail: $showDetail,
                        onShowPlaces: { isShowingPlaces = true }
                    )
                    #if os(iOS)
                    .toolbar { settingsToolbarItem }
                    #endif
                }
            } else {
                // iPhone: Tab-based navigation
                TabView(selection: $selectedTab) {
                    NavigationStack {
                        FlightMapView(
                            viewModel: viewModel,
                            settings: settings,
                            onFlightTapped: { viewModel.selectFlight($0) },
                            showDetail: $showDetail,
                            onShowPlaces: { isShowingPlaces = true }
                        )
                        #if os(iOS)
                        .safeAreaInset(edge: .top, spacing: 0) {
                            MapSearchBar(text: $viewModel.searchText, prompt: searchPrompt) {
                                isShowingSettings = true
                            }
                        }
                        // Keeps the status bar readable above the map
                        .overlay(alignment: .top) {
                            Color.clear
                                .frame(height: 0)
                                .background(.regularMaterial)
                        }
                        .toolbar(.hidden, for: .navigationBar)
                        #endif
                    }
                    .tabItem {
                        Label("Map", systemImage: "map")
                    }
                    .tag(AppTab.map)
                    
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
                    .tag(AppTab.list)
                    
                    NavigationStack {
                        FavoritesView(viewModel: viewModel, settings: settings, onShow: showOnMap)
                            #if os(iOS)
                            .toolbar { settingsToolbarItem }
                            #endif
                    }
                    .tabItem {
                        Label("Favorites", systemImage: "star")
                    }
                    .tag(AppTab.favorites)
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
        .sheet(isPresented: $isShowingFavorites) {
            NavigationStack {
                FavoritesView(viewModel: viewModel, settings: settings, onShow: showOnMap)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { isShowingFavorites = false }
                        }
                    }
            }
            #if os(macOS)
            .frame(minWidth: 360, minHeight: 400)
            #endif
        }
        .sheet(isPresented: $isShowingPlaces) {
            PlacesView(viewModel: viewModel)
        }
        .sheet(isPresented: $isShowingSettings) {
            SettingsView(settings: settings)
        }
        #if os(macOS)
        .toolbar { settingsToolbarItem }
        #endif
        #if DEBUG
        .task { await openDemoScreen() }
        #endif
    }
    
    #if DEBUG
    private func openDemoScreen() async {
        guard let screen = DemoMode.screen else { return }
        switch screen {
        case .list, .favoritesInList:
            selectedTab = .list
        case .settings:
            isShowingSettings = true
        case .offline, .favoritesOnMap, .place:
            break
        case .places:
            isShowingPlaces = true
        case .favorites:
            selectedTab = .favorites
            isShowingFavorites = horizontalSizeClass == .regular
        case .selected, .selectedInList, .details, .lost:
            while viewModel.flights.isEmpty, !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
            }
            viewModel.selectFlight(viewModel.flights.first)
            if screen == .selectedInList { selectedTab = .list }
            if screen == .details || screen == .lost { showDetail = true }
        }
    }
    #endif
    
    private func showOnMap(_ flight: Flight) {
        // Selecting a selected flight would deselect it
        if !viewModel.isSelected(flight.id) {
            viewModel.selectFlight(flight)
        }
        isShowingFavorites = false
        selectedTab = .map
    }
    
    private var favoritesToolbarItem: some ToolbarContent {
        ToolbarItem(placement: .automatic) {
            Button {
                isShowingFavorites = true
            } label: {
                Label("Favorites", systemImage: "star")
            }
        }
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

/// Tabs of the compact layout
private enum AppTab {
    case map
    case list
    case favorites
}

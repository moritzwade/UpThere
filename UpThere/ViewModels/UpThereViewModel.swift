import Foundation
import CoreLocation
import Observation
import os

/// Main ViewModel for flight tracking
@Observable
@MainActor
class UpThereViewModel {
    // MARK: - Published State
    private(set) var flights: [Flight] = []
    
    /// The selected flight with its latest known values
    private(set) var selectedFlight: Flight?
    
    /// The one place that decides which flight looks selected
    func isSelected(_ id: Flight.ID) -> Bool {
        selectedFlight?.id == id
    }
    
    /// Whether the selected flight is missing in the latest results, so its values are no longer updated
    var isSelectedFlightOutdated: Bool {
        guard let selectedFlight else { return false }
        return !flights.contains { $0.id == selectedFlight.id }
    }
    
    /// Text to filter flights by callsign or airline name
    var searchText = ""
    
    /// Flights matching the search text
    var filteredFlights: [Flight] {
        flights.filter { $0.matches(searchText: searchText) }
    }
    
    /// Trails of the flights matching the search text
    var filteredTrails: [FlightTrail] {
        guard !searchText.trimmingCharacters(in: .whitespaces).isEmpty else {
            return Array(trails.values)
        }
        return filteredFlights.compactMap { trails[$0.id] }
    }
    
    var isLoading = false
    var errorMessage: String?
    
    /// When the shown flights were loaded
    private(set) var lastUpdateTime: Date?
    
    /// Whether the last request failed and the shown flights are from an earlier one
    private(set) var isShowingOldFlights = false
    
    /// Flight trails keyed by ICAO24
    var trails: [String: FlightTrail] = [:]
    
    /// Complete historical trail for the selected flight (fetched from API)
    var selectedFlightTrail: FlightTrail?
    
    /// Whether we're currently fetching historical data for the selected flight
    var isLoadingTrail = false
    
    /// Route information for the selected flight (from AviationStack)
    var selectedFlightRoute: FlightRouteInfo?
    
    /// Whether we're currently fetching route info for the selected flight
    var isLoadingRoute = false
    
    /// Favorites of the user, stored on the device
    let favorites: FavoritesStore
    
    /// Saved places and the chosen one, stored on the device
    let places: PlacesStore
    let placeSearch: any PlaceSearching
    
    // MARK: - Services
    private let flightService: FlightService
    private let locationService: any LocationProviding
    private let routeService: FlightRouteService
    private let settings: AppSettings
    private let flightCache: FlightCache?
    private let now: () -> Date
    
    // MARK: - Configuration
    /// Search radius in kilometers (default 200km)
    var searchRadiusKm: Double = 200
    
    /// Auto-refresh interval in seconds (default 5 seconds)
    var refreshInterval: TimeInterval = 5
    
    /// Current user location
    var userLocation: CLLocation? {
        locationService.currentLocation
    }
    
    /// Flights are loaded around the chosen place, or else around the current location
    var searchCenter: CLLocation? {
        places.selected?.location ?? userLocation
    }
    
    /// Authorization status for location
    var locationAuthorized: Bool {
        locationService.authorizationStatus.isAuthorized
    }
    
    /// Location authorization status
    var locationStatus: CLAuthorizationStatus {
        locationService.authorizationStatus
    }
    
    /// What to tell the user while no flights are shown
    var trackingStatus: TrackingStatus {
        TrackingStatus(
            hasLocation: searchCenter != nil,
            isLocationDenied: locationStatus != .notDetermined && !locationAuthorized,
            hasLocationTimedOut: hasLocationTimedOut,
            hasFlights: !flights.isEmpty,
            hasLoadedOnce: lastUpdateTime != nil,
            errorMessage: errorMessage
        )
    }
    
    // MARK: - Private
    private var startTask: Task<Void, Never>?
    private var refreshTask: Task<Void, Never>?
    
    /// Whether the first request is still held back because the location is unknown
    private var isWaitingForLocation = false
    
    private var isTracking = false
    
    /// Changes with the area, so that results of a request for the previous area can be told apart
    private var areaVersion = 0
    
    /// Whether access is granted, but no location arrived in time
    private var hasLocationTimedOut = false
    private var settingsObserverTask: Task<Void, Never>?
    
    /// Removes old flights when they reach the age limit, also if no refresh happens
    private var expiryTask: Task<Void, Never>?
    
    // MARK: - Initialization
    init(
        settings: AppSettings = .shared,
        flightService: FlightService? = nil,
        locationService: (any LocationProviding)? = nil,
        routeService: FlightRouteService? = nil,
        flightCache: FlightCache? = .shared,
        favorites: FavoritesStore? = nil,
        places: PlacesStore? = nil,
        placeSearch: any PlaceSearching = MapPlaceSearch(),
        now: @escaping () -> Date = Date.init
    ) {
        self.settings = settings
        self.flightCache = flightCache
        self.now = now
        self.favorites = favorites ?? .shared
        self.places = places ?? .shared
        self.placeSearch = placeSearch
        self.flightService = flightService
            ?? FlightService(credentials: ResolvedCredentials.resolve(from: settings))
        self.locationService = locationService ?? LocationService()
        self.routeService = routeService ?? FlightRouteService(apiKey: settings.resolvedAviationStackKey)
    }
    
    // MARK: - Public Methods
    
    /// Start tracking flights
    func startTracking() {
        AppLogger.viewModel.info("Starting flight tracking")
        locationService.startUpdating()
        observeSettingsChanges()
        isTracking = true
        loadWhenLocationIsKnown()
    }
    
    /// Flights are only loaded around the user or a chosen place, so nothing is requested before
    /// the location is known
    private func loadWhenLocationIsKnown() {
        startTask?.cancel()
        stopAutoRefresh()
        isWaitingForLocation = true
        hasLocationTimedOut = false
        startTask = Task {
            await Self.waitForLocation(
                location: { self.searchCenter },
                status: { self.locationStatus },
                onTimeoutChange: { self.hasLocationTimedOut = $0 }
            )
            guard !Task.isCancelled else { return }
            isWaitingForLocation = false
            startAutoRefresh()
            Task {
                await refreshFlights()
            }
        }
    }
    
    /// Stop tracking flights
    func stopTracking() {
        AppLogger.viewModel.info("Stopping flight tracking")
        startTask?.cancel()
        startTask = nil
        isTracking = false
        isWaitingForLocation = false
        stopAutoRefresh()
        settingsObserverTask?.cancel()
        settingsObserverTask = nil
        expiryTask?.cancel()
        expiryTask = nil
        locationService.stopUpdating()
        trails.removeAll()
        selectedFlightTrail = nil
        selectedFlightRoute = nil
    }
    
    /// Manual refresh
    func refreshFlights() async {
        guard !isLoading else { return }
        guard let location = searchCenter else {
            AppLogger.viewModel.info("Refresh skipped, the location is unknown")
            return
        }
        
        isLoading = true
        let version = areaVersion
        
        do {
            let boundingBox = BoundingBox.around(
                latitude: location.coordinate.latitude,
                longitude: location.coordinate.longitude,
                radiusKm: settings.searchRadius.rawValue
            )
            AppLogger.viewModel.debug("Fetching flights in bounding box")
            
            let newFlights = try await flightService.fetchFlights(in: boundingBox)
            guard version == areaVersion else {
                await reloadForNewArea()
                return
            }
            let fetchTime = now()
            
            show(newFlights, at: fetchTime)
            // Kept until now, so that the message doesn't flicker with every automatic retry
            errorMessage = nil
            await flightCache?.save(CachedFlights(date: fetchTime, flights: newFlights))
            AppLogger.viewModel.debug("Refresh complete: \(self.flights.count, privacy: .public) flights, \(self.trails.count, privacy: .public) trails")
        } catch {
            guard version == areaVersion else {
                await reloadForNewArea()
                return
            }
            errorMessage = RefreshErrorMessage.text(for: error)
            AppLogger.viewModel.error("Refresh failed: \(error.localizedDescription, privacy: .public)")
            await showOldFlights(near: location)
        }
        
        isLoading = false
    }
    
    private func reloadForNewArea() async {
        AppLogger.viewModel.info("Discarded a response, the area has changed")
        isLoading = false
        await refreshFlights()
    }
    
    /// Show flights around a saved place, or around the current location for nil
    func selectPlace(_ place: SavedPlace?) {
        guard place?.id != places.selected?.id else { return }
        places.select(place)
        areaDidChange()
    }
    
    func removePlace(_ place: SavedPlace) {
        let wasSelected = places.selected?.id == place.id
        places.remove(place)
        if wasSelected { areaDidChange() }
    }
    
    /// Nothing of the previous area may look as if it was in the new one
    private func areaDidChange() {
        let target = places.selected == nil ? "the current location" : "a saved place"
        AppLogger.viewModel.info("Switched to \(target, privacy: .public)")
        areaVersion += 1
        selectFlight(nil)
        flights = []
        trails.removeAll()
        lastUpdateTime = nil
        errorMessage = nil
        isShowingOldFlights = false
        expiryTask?.cancel()
        if isTracking { loadWhenLocationIsKnown() }
    }
    
    /// Replace the shown flights with new results, and update what belongs to them
    func show(_ newFlights: [Flight], at date: Date) {
        updateTrails(with: newFlights, at: date)
        updateSelection(with: newFlights, at: date)
        flights = newFlights
        lastUpdateTime = date
        isShowingOldFlights = false
        expiryTask?.cancel()
    }
    
    /// Keep the loaded flights after a failed request, or use the stored ones, up to the age limit
    private func showOldFlights(near location: CLLocation) async {
        let version = areaVersion
        if flights.isEmpty, let cached = await flightCache?.load(now: now()), version == areaVersion {
            let radius = settings.searchRadius.rawValue
            let nearby = cached.flights.filter { ($0.distanceKm(from: location) ?? .infinity) <= radius }
            AppLogger.viewModel.info("\(nearby.count, privacy: .public) of the stored flights are in the area")
            if !nearby.isEmpty {
                flights = nearby
                lastUpdateTime = cached.date
            }
        }
        guard !flights.isEmpty, let date = lastUpdateTime else { return }
        guard CachedFlights.isUsable(date: date, now: now()) else {
            removeOldFlights()
            return
        }
        isShowingOldFlights = true
        
        let remaining = CachedFlights.maximumAge - now().timeIntervalSince(date)
        expiryTask?.cancel()
        expiryTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(remaining))
            guard !Task.isCancelled else { return }
            self?.removeOldFlights()
        }
    }
    
    private func removeOldFlights() {
        AppLogger.viewModel.info("Removed flights that are too old")
        flights = []
        trails.removeAll()
        isShowingOldFlights = false
    }
    
    /// Update the selected flight and continue its trail.
    /// A flight that is missing in the results stays selected with its last known values.
    private func updateSelection(with newFlights: [Flight], at date: Date) {
        guard let selected = selectedFlight else { return }
        guard let updated = newFlights.first(where: { $0.id == selected.id }) else {
            if !isSelectedFlightOutdated {
                AppLogger.viewModel.info("Selected flight \(selected.id, privacy: .public) is no longer in the results")
            }
            return
        }
        selectedFlight = updated
        if let coordinate = updated.coordinate {
            selectedFlightTrail?.append(date: date, coordinate: coordinate)
        }
    }
    
    /// Update trails with new flight positions
    private func updateTrails(with flights: [Flight], at date: Date) {
        // Track which ICAO24s are still active
        let activeIcao24s = Set(flights.map(\.id))
        
        for flight in flights {
            guard let coordinate = flight.coordinate else { continue }
            
            if var trail = trails[flight.id] {
                // Append new position to existing trail
                trail.append(date: date, coordinate: coordinate)
                trails[flight.id] = trail
            } else {
                // Create new trail
                var trail = FlightTrail(icao24: flight.id)
                trail.append(date: date, coordinate: coordinate)
                trails[flight.id] = trail
            }
        }
        
        // Remove trails for flights that are no longer active AND older than max trail age
        let cutoff = date.addingTimeInterval(-FlightTrail.maxTrailAge)
        trails = trails.filter { icao24, trail in
            if activeIcao24s.contains(icao24) { return true }
            return trail.positions.contains { $0.date >= cutoff }
        }
    }
    
    /// Fetch complete historical trail for the selected flight
    func fetchSelectedFlightTrail() async {
        guard let flight = selectedFlight else {
            selectedFlightTrail = nil
            return
        }
        
        isLoadingTrail = true
        defer { isLoadingTrail = false }
        AppLogger.viewModel.debug("Fetching complete trail for \(flight.id, privacy: .public)")
        
        do {
            let positions = try await flightService.fetchFlightHistory(icao24: flight.id)
            
            // The selection may have changed while waiting for the response
            guard selectedFlight?.id == flight.id else { return }
            
            let trailPositions = positions.compactMap { pos -> (date: Date, coordinate: CLLocationCoordinate2D)? in
                guard pos.latitude >= -90 && pos.latitude <= 90,
                      pos.longitude >= -180 && pos.longitude <= 180 else {
                    return nil
                }
                return (
                    date: pos.date,
                    coordinate: CLLocationCoordinate2D(latitude: pos.latitude, longitude: pos.longitude)
                )
            }
            
            var trail = FlightTrail(icao24: flight.id)
            trail.setCompleteHistory(positions: trailPositions)
            // Without a usable track, fall back to the accumulated trail
            selectedFlightTrail = trail.isValid ? trail : trails[flight.id]
            
            AppLogger.viewModel.debug("Fetched \(trailPositions.count, privacy: .public) positions for selected flight trail")
        } catch {
            AppLogger.viewModel.error("Failed to fetch flight trail: \(error.localizedDescription, privacy: .public)")
            guard selectedFlight?.id == flight.id else { return }
            // Fall back to accumulated trail
            if let accumulatedTrail = trails[flight.id] {
                selectedFlightTrail = accumulatedTrail
            }
        }
    }
    
    /// Select a flight to show details (toggle: tap same flight to deselect)
    func selectFlight(_ flight: Flight?) {
        if let flight = flight, flight.id == selectedFlight?.id {
            // Tapping the same flight → deselect
            selectedFlight = nil
            selectedFlightTrail = nil
            selectedFlightRoute = nil
            AppLogger.viewModel.debug("Deselected flight \(flight.id, privacy: .public)")
        } else if let flight = flight {
            // Selecting a new flight
            selectedFlight = flight
            selectedFlightTrail = nil
            selectedFlightRoute = nil
            Task {
                await fetchSelectedFlightTrail()
                await fetchSelectedFlightRoute(flight: flight)
            }
            AppLogger.viewModel.debug("Selected flight \(flight.id, privacy: .public)")
        } else {
            // Deselecting (e.g., tapping empty space)
            selectedFlight = nil
            selectedFlightTrail = nil
            selectedFlightRoute = nil
        }
    }
    
    /// Fetch route information for the selected flight
    private func fetchSelectedFlightRoute(flight: Flight) async {
        isLoadingRoute = true
        AppLogger.viewModel.debug("Fetching route info for \(flight.id, privacy: .public)")
        
        do {
            selectedFlightRoute = try await routeService.fetchRoute(for: flight)
            if selectedFlightRoute != nil {
                AppLogger.viewModel.info("Route info fetched for \(flight.id, privacy: .public)")
            } else {
                AppLogger.viewModel.debug("No route data available for \(flight.id, privacy: .public)")
            }
        } catch {
            AppLogger.viewModel.error("Failed to fetch route info: \(error.localizedDescription, privacy: .public)")
            selectedFlightRoute = nil
        }
        
        isLoadingRoute = false
    }
    
    /// Request location permission
    func requestLocationPermission() {
        locationService.requestPermission()
    }
    
    // MARK: - Private Methods
    
    /// Observe settings changes and react accordingly
    private func observeSettingsChanges() {
        settingsObserverTask?.cancel()
        settingsObserverTask = Task { [weak self] in
            guard let self = self else { return }
            var lastRefreshOption = self.settings.refreshOption
            var lastCredentials = ResolvedCredentials.resolve(from: self.settings)
            var lastAviationStackKey = self.settings.resolvedAviationStackKey
            
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 500_000_000) // poll every 500ms
                guard !Task.isCancelled else { return }
                
                let currentRefreshOption = self.settings.refreshOption
                let currentCredentials = ResolvedCredentials.resolve(from: self.settings)
                let currentAviationStackKey = self.settings.resolvedAviationStackKey
                
                // Restart auto-refresh if interval option changed
                if currentRefreshOption != lastRefreshOption {
                    lastRefreshOption = currentRefreshOption
                    self.startAutoRefresh()
                }
                
                // Update FlightService credentials if they changed
                if currentCredentials != lastCredentials {
                    lastCredentials = currentCredentials
                    await self.flightService.updateCredentials(currentCredentials)
                }
                
                // Update AviationStack API key if it changed
                if currentAviationStackKey != lastAviationStackKey {
                    lastAviationStackKey = currentAviationStackKey
                    await self.routeService.updateApiKey(currentAviationStackKey)
                }
            }
        }
    }
    
    /// Anonymous OpenSky data has a 10 s resolution, so shorter intervals only use up the daily limit
    static let minimumAnonymousRefreshInterval: TimeInterval = 10
    
    /// The interval between automatic refreshes, or nil in manual mode
    static func autoRefreshInterval(configured: TimeInterval?, isAuthenticated: Bool) -> TimeInterval? {
        guard let configured else { return nil }
        return isAuthenticated ? configured : max(configured, minimumAnonymousRefreshInterval)
    }
    
    private var autoRefreshInterval: TimeInterval? {
        Self.autoRefreshInterval(
            configured: settings.effectiveRefreshInterval,
            isAuthenticated: ResolvedCredentials.resolve(from: settings).isConfigured
        )
    }
    
    /// Wait until the location is known, however long it takes, since access can be granted later.
    /// Reports when no location arrived within the timeout after access was granted.
    /// The time the user takes to answer the permission dialog does not count.
    static func waitForLocation(
        timeout: Duration = .seconds(10),
        pollInterval: Duration = .milliseconds(100),
        idlePollInterval: Duration = .seconds(1),
        location: () -> CLLocation?,
        status: () -> CLAuthorizationStatus,
        onTimeoutChange: (Bool) -> Void
    ) async {
        let clock = ContinuousClock()
        var deadline = clock.now + timeout
        var lastStatus: CLAuthorizationStatus?
        var hasTimedOut = false
        
        while !Task.isCancelled, location() == nil {
            let currentStatus = status()
            if currentStatus != lastStatus {
                AppLogger.viewModel.info("Waiting for the location, access: \(currentStatus.displayName, privacy: .public)")
                lastStatus = currentStatus
                deadline = clock.now + timeout
                if hasTimedOut {
                    hasTimedOut = false
                    onTimeoutChange(false)
                }
            }
            if currentStatus.isAuthorized, !hasTimedOut, clock.now >= deadline {
                AppLogger.viewModel.warning("No location received in time, still waiting")
                hasTimedOut = true
                onTimeoutChange(true)
            }
            
            // Nothing is expected soon without access or after the timeout
            let isDenied = currentStatus != .notDetermined && !currentStatus.isAuthorized
            try? await Task.sleep(for: isDenied || hasTimedOut ? idlePollInterval : pollInterval)
        }
    }
    
    private func startAutoRefresh() {
        stopAutoRefresh()
        
        // Started once the location is known
        guard !isWaitingForLocation else { return }
        
        // Manual mode: no auto-refresh
        guard let interval = autoRefreshInterval else {
            AppLogger.viewModel.info("Auto-refresh disabled (manual mode)")
            return
        }
        
        refreshTask = Task { [weak self] in
            guard let self = self else { return }
            // Re-read the interval each time, since it depends on the credentials
            while !Task.isCancelled, let interval = self.autoRefreshInterval {
                try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
                if !Task.isCancelled {
                    await self.refreshFlights()
                }
            }
        }
        AppLogger.viewModel.debug("Auto-refresh started with interval: \(interval, privacy: .public)s")
    }
    
    private func stopAutoRefresh() {
        refreshTask?.cancel()
        refreshTask = nil
    }
}

// MARK: - Flight Distance Helpers

extension Flight {
    /// Calculate distance from a reference location
    func distance(from location: CLLocation) -> CLLocationDistance? {
        guard let coord = coordinate else { return nil }
        let flightLocation = CLLocation(latitude: coord.latitude, longitude: coord.longitude)
        return location.distance(from: flightLocation)
    }
    
    /// Distance in kilometers
    func distanceKm(from location: CLLocation) -> Double? {
        guard let distance = distance(from: location) else { return nil }
        return distance / 1000
    }
}

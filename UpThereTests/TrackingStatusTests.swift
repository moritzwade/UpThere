import CoreLocation
import Foundation
import Observation
import Testing

@testable import UpThere

struct TrackingStatusTests {
    
    private func status(
        hasLocation: Bool = true,
        denied: Bool = false,
        timedOut: Bool = false,
        hasFlights: Bool = false,
        loadedOnce: Bool = false,
        error: String? = nil
    ) -> TrackingStatus {
        TrackingStatus(
            hasLocation: hasLocation,
            isLocationDenied: denied,
            hasLocationTimedOut: timedOut,
            hasFlights: hasFlights,
            hasLoadedOnce: loadedOnce,
            errorMessage: error
        )
    }
    
    @Test
    func testLocationStates() {
        #expect(status(hasLocation: false) == .findingLocation)
        #expect(status(hasLocation: false, denied: true) == .locationDenied)
        #expect(status(hasLocation: false, timedOut: true) == .locationUnavailable)
    }
    
    @Test
    func testLoadingFailureAndNoFlightsAreDistinct() {
        #expect(status() == .loadingFlights)
        #expect(status(error: "Offline") == .failed(message: "Offline"))
        #expect(status(loadedOnce: true) == .noFlights)
    }
    
    @Test
    func testShownFlightsHideEveryOtherState() {
        #expect(status(hasFlights: true, loadedOnce: true, error: "Offline") == .showingFlights)
        #expect(status(hasLocation: false, denied: true, hasFlights: true) == .showingFlights)
    }
    
    @Test
    func testOnlyLocationProblemsOfferSettings() {
        #expect(TrackingStatus.locationDenied.offersLocationSettings)
        #expect(TrackingStatus.locationUnavailable.offersLocationSettings)
        #expect(!TrackingStatus.noFlights.offersLocationSettings)
        #expect(!TrackingStatus.failed(message: "Offline").offersLocationSettings)
    }
}

/// Serialized because all tests share the static `FirstRequestURLProtocol` state
@Suite(.serialized)
@MainActor
struct FirstRequestTests {
    
    private static let frankfurt = CLLocation(latitude: 50.03, longitude: 8.57)
    private let location = MockLocationProvider()
    
    private func makeViewModel(_ result: Result<Data, URLError>) -> UpThereViewModel {
        FirstRequestURLProtocol.reset(result)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [FirstRequestURLProtocol.self]
        let credentials = ResolvedCredentials(clientId: nil, clientSecret: nil, sourceDescription: "test")
        
        let settings = AppSettings.ephemeral()
        settings.refreshOption = .manual
        return UpThereViewModel(
            settings: settings,
            flightService: FlightService(credentials: credentials, session: URLSession(configuration: configuration)),
            locationService: location
        )
    }
    
    /// Wait for a status, for at most five seconds
    private func wait(for status: TrackingStatus, in viewModel: UpThereViewModel) async {
        for _ in 0..<500 where viewModel.trackingStatus != status {
            try? await Task.sleep(for: .milliseconds(10))
        }
        #expect(viewModel.trackingStatus == status)
    }
    
    @Test
    func testFirstRequestInManualModeWaitsForLocation() async throws {
        let viewModel = makeViewModel(.success(TestData.validResponseWithMultipleFlights))
        viewModel.startTracking()
        defer { viewModel.stopTracking() }
        
        try await Task.sleep(for: .milliseconds(300))
        await viewModel.refreshFlights()
        #expect(viewModel.trackingStatus == .findingLocation)
        #expect(FirstRequestURLProtocol.requests.isEmpty)
        
        location.currentLocation = Self.frankfurt
        await wait(for: .showingFlights, in: viewModel)
        
        let url = try #require(FirstRequestURLProtocol.requests.first?.url)
        let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
        let south = try #require(query?.first { $0.name == "lamin" }?.value.flatMap(Double.init))
        let north = try #require(query?.first { $0.name == "lamax" }?.value.flatMap(Double.init))
        #expect(south < 50.03 && north > 50.03)
        #expect(FirstRequestURLProtocol.requests.count == 1)
    }
    
    @Test
    func testDeniedLocationSendsNoRequest() async {
        location.authorizationStatus = .denied
        let viewModel = makeViewModel(.success(TestData.validResponseWithMultipleFlights))
        viewModel.startTracking()
        defer { viewModel.stopTracking() }
        
        await viewModel.refreshFlights()
        #expect(viewModel.trackingStatus == .locationDenied)
        #expect(FirstRequestURLProtocol.requests.isEmpty)
    }
    
    @Test
    func testNoFlightsFound() async {
        location.currentLocation = Self.frankfurt
        let viewModel = makeViewModel(.success(TestData.validResponseWithNoFlights))
        #expect(viewModel.trackingStatus == .loadingFlights)
        await viewModel.refreshFlights()
        #expect(viewModel.trackingStatus == .noFlights)
    }
    
    @Test
    func testErrorIsShownUntilARefreshSucceeds() async {
        location.currentLocation = Self.frankfurt
        let viewModel = makeViewModel(.failure(URLError(.notConnectedToInternet)))
        await viewModel.refreshFlights()
        #expect(viewModel.errorMessage == RefreshErrorMessage.offline)
        #expect(viewModel.trackingStatus == .failed(message: RefreshErrorMessage.offline))
        
        FirstRequestURLProtocol.reset(.success(TestData.validResponseWithMultipleFlights))
        await viewModel.refreshFlights()
        #expect(viewModel.errorMessage == nil)
        #expect(viewModel.trackingStatus == .showingFlights)
    }
}

@Observable
@MainActor
private final class MockLocationProvider: LocationProviding {
    var currentLocation: CLLocation?
    var authorizationStatus: CLAuthorizationStatus = .authorizedAlways
    
    func requestPermission() {}
    func startUpdating() {}
    func stopUpdating() {}
}

/// Separate from `MockURLProtocol`, whose handler is used by suites that run in parallel
private final class FirstRequestURLProtocol: URLProtocol {
    private static let lock = NSLock()
    private static var result: Result<Data, URLError> = .failure(URLError(.unknown))
    private static var recorded: [URLRequest] = []
    
    static var requests: [URLRequest] { lock.withLock { recorded } }
    
    static func reset(_ newResult: Result<Data, URLError>) {
        lock.withLock {
            result = newResult
            recorded = []
        }
    }
    
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}
    
    override func startLoading() {
        let result = Self.lock.withLock {
            Self.recorded.append(request)
            return Self.result
        }
        switch result {
        case .success(let data):
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        case .failure(let error):
            client?.urlProtocol(self, didFailWithError: error)
        }
    }
}

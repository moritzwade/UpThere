#if DEBUG
import CoreLocation
import Foundation
import os

/// Answers every request with synthetic data, so that nothing reaches the network
final class DemoURLProtocol: URLProtocol {
    private static let start = Date()
    
    /// Center of the last request for flights. Tracks are requested without an area.
    private static let center = OSAllocatedUnfairLock(initialState: DemoData.location.coordinate)
    
    override class func canInit(with request: URLRequest) -> Bool {
        true
    }
    
    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }
    
    override func startLoading() {
        guard let url = request.url else { return }
        if DemoMode.screen == .offline, Date().timeIntervalSince(Self.start) > 5 {
            client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
            return
        }
        let body = Self.responseBody(for: url, now: Date(), start: Self.start)
        let response = HTTPURLResponse(
            url: url,
            statusCode: body == nil ? 404 : 200,
            httpVersion: nil,
            headerFields: ["Content-Type": "application/json"]
        )!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: body ?? Data())
        client?.urlProtocolDidFinishLoading(self)
    }
    
    override func stopLoading() {}
    
    /// The synthetic response, or nil for "not found"
    static func responseBody(for url: URL, now: Date, start: Date) -> Data? {
        let json: [String: Any]?
        if url.path.hasSuffix("/states/all") {
            let center = Self.center(of: url) ?? DemoData.location.coordinate
            Self.center.withLock { $0 = center }
            let isLost = DemoMode.screen == .lost && now.timeIntervalSince(start) > 5
            json = DemoData.states(at: now, since: start, without: isLost ? DemoData.aircraft[0].icao24 : nil, around: center)
        } else if url.path.hasSuffix("/tracks/all") {
            let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
            let icao24 = items?.first { $0.name == "icao24" }?.value ?? ""
            json = DemoData.track(icao24: icao24, at: now, since: start, around: Self.center.withLock { $0 })
        } else {
            json = nil
        }
        return json.flatMap { try? JSONSerialization.data(withJSONObject: $0) }
    }
}

extension DemoURLProtocol {
    /// Center of the requested area, so that the synthetic flights follow a chosen place
    static func center(of url: URL) -> CLLocationCoordinate2D? {
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> Double? {
            items.first { $0.name == name }?.value.flatMap(Double.init)
        }
        guard let south = value("lamin"), let north = value("lamax"),
              let west = value("lomin"), let east = value("lomax") else { return nil }
        return CLLocationCoordinate2D(latitude: (south + north) / 2, longitude: (west + east) / 2)
    }
}

/// Finds the same public airports for every text
struct DemoPlaceSearch: PlaceSearching {
    func places(matching text: String) async throws -> [PlaceResult] {
        [
            PlaceResult(name: "Hamburg Airport", detail: "Hamburg, Germany", latitude: 53.630, longitude: 9.988),
            PlaceResult(name: "Munich Airport", detail: "Munich, Germany", latitude: 48.354, longitude: 11.786)
        ]
    }
}

/// Keeps images that are loaded through the shared session, such as airline logos, off the network
final class DemoImageURLProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool {
        request.url?.host() == "images.kiwi.com"
    }
    
    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }
    
    override func startLoading() {
        client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
    }
    
    override func stopLoading() {}
}
#endif

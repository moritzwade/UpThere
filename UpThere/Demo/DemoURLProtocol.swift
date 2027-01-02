#if DEBUG
import Foundation

/// Answers every request with synthetic data, so that nothing reaches the network
final class DemoURLProtocol: URLProtocol {
    private static let start = Date()
    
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
            let isLost = DemoMode.screen == .lost && now.timeIntervalSince(start) > 5
            json = DemoData.states(at: now, since: start, without: isLost ? DemoData.aircraft[0].icao24 : nil)
        } else if url.path.hasSuffix("/tracks/all") {
            let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
            let icao24 = items?.first { $0.name == "icao24" }?.value ?? ""
            json = DemoData.track(icao24: icao24, at: now, since: start)
        } else {
            json = nil
        }
        return json.flatMap { try? JSONSerialization.data(withJSONObject: $0) }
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

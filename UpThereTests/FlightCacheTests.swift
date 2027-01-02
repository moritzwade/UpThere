import CoreLocation
import Foundation
import Testing

@testable import UpThere

@MainActor
struct FlightCacheTests {
    private let start = Date(timeIntervalSince1970: 1_704_067_200)
    private let file = FileManager.default.temporaryDirectory.appending(path: "flights-\(UUID().uuidString).json")
    
    /// A clock that tests can move
    private final class Clock: @unchecked Sendable {
        var now: Date
        init(_ now: Date) { self.now = now }
    }
    
    /// 50.03, 8.57 is the location of the demo mode
    private func flight(_ id: String, latitude: Double = 50.1) throws -> Flight {
        try #require(Flight(
            from: [
                id, "TEST1", "Germany", 0, 0, 8.57, latitude, 1000.0,
                false, 200.0, 90.0, 0.0, NSNull(), 1000.0, NSNull(), false, 0
            ] as [Any],
            lastUpdate: start
        ))
    }
    
    private func viewModel(clock: Clock, requestsFail: Bool) -> UpThereViewModel {
        DemoMode.makeViewModel(
            settings: .ephemeral(),
            flightCache: FlightCache(file: file, minimumInterval: 0),
            protocolClass: requestsFail ? FailingURLProtocol.self : DemoURLProtocol.self,
            now: { clock.now }
        )
    }
    
    // MARK: - Storage
    
    @Test
    func testFlightsAreAvailableAfterARestart() async throws {
        let cached = CachedFlights(date: start, flights: [try flight("a"), try flight("b")])
        await FlightCache(file: file).save(cached)
        #expect(await FlightCache(file: file).load(now: start + 60) == cached)
    }
    
    @Test(arguments: [(0, true), (3600, true), (3601, false), (-60, false)])
    func testAgeLimit(age: TimeInterval, isUsed: Bool) async throws {
        let cache = FlightCache(file: file)
        await cache.save(CachedFlights(date: start, flights: [try flight("a")]))
        #expect(await (cache.load(now: start + age) != nil) == isUsed)
    }
    
    @Test
    func testUnreadableFileIsIgnored() async throws {
        try Data("no json".utf8).write(to: file)
        #expect(await FlightCache(file: file).load(now: start) == nil)
    }
    
    @Test
    func testIsNotWrittenWithEveryRefresh() async throws {
        let cache = FlightCache(file: file, minimumInterval: 30)
        await cache.save(CachedFlights(date: start, flights: [try flight("a")]))
        await cache.save(CachedFlights(date: start + 10, flights: [try flight("b")]))
        #expect(await cache.load(now: start + 10)?.flights.first?.id == "a")
        await cache.save(CachedFlights(date: start + 30, flights: [try flight("c")]))
        #expect(await cache.load(now: start + 30)?.flights.first?.id == "c")
    }
    
    // MARK: - Use
    
    @Test
    func testFailedRequestShowsStoredFlightsNearby() async throws {
        await FlightCache(file: file).save(CachedFlights(
            date: start,
            flights: [try flight("near"), try flight("far", latitude: 40)]
        ))
        let viewModel = viewModel(clock: Clock(start + 600), requestsFail: true)
        await viewModel.refreshFlights()
        
        #expect(viewModel.flights.map(\.id) == ["near"])
        #expect(viewModel.isShowingOldFlights)
        #expect(viewModel.lastUpdateTime == start)
        #expect(viewModel.errorMessage != nil)
    }
    
    @Test
    func testStoredFlightsOfAnotherAreaAreNotShown() async throws {
        await FlightCache(file: file).save(CachedFlights(date: start, flights: [try flight("far", latitude: 40)]))
        let viewModel = viewModel(clock: Clock(start + 600), requestsFail: true)
        await viewModel.refreshFlights()
        
        #expect(viewModel.flights.isEmpty)
        #expect(!viewModel.isShowingOldFlights)
    }
    
    @Test
    func testSuccessReplacesAndStoresFlights() async throws {
        await FlightCache(file: file).save(CachedFlights(date: start, flights: [try flight("old")]))
        let clock = Clock(start + 600)
        let failing = viewModel(clock: clock, requestsFail: true)
        await failing.refreshFlights()
        #expect(failing.flights.map(\.id) == ["old"])
        
        let working = viewModel(clock: clock, requestsFail: false)
        await working.refreshFlights()
        #expect(!working.isShowingOldFlights)
        #expect(working.flights.count == DemoData.aircraft.count)
        #expect(await FlightCache(file: file).load(now: clock.now)?.flights.count == DemoData.aircraft.count)
    }
    
    @Test
    func testFlightsInMemoryBecomeOldAndExpire() async throws {
        let clock = Clock(start)
        let viewModel = viewModel(clock: clock, requestsFail: true)
        viewModel.show([try flight("a")], at: start)
        #expect(!viewModel.isShowingOldFlights)
        
        clock.now = start + 60
        await viewModel.refreshFlights()
        #expect(viewModel.flights.count == 1)
        #expect(viewModel.isShowingOldFlights)
        
        clock.now = start + 3601
        await viewModel.refreshFlights()
        #expect(viewModel.flights.isEmpty)
        #expect(!viewModel.isShowingOldFlights)
        
        viewModel.show([try flight("b")], at: clock.now)
        #expect(!viewModel.isShowingOldFlights)
    }
}

/// Fails every request as if there was no network
private final class FailingURLProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
    }
    override func stopLoading() {}
}

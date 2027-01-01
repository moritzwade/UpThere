import CoreLocation
import Foundation
import Testing

@testable import UpThere

@MainActor
struct DemoModeTests {
    
    @Test
    func testStatesAreParsedLikeRealOnes() throws {
        let start = Date(timeIntervalSince1970: 1_704_067_200)
        let url = try #require(URL(string: "https://example.com/api/states/all"))
        let data = try #require(DemoURLProtocol.responseBody(for: url, now: start, start: start))
        let flights = try OpenSkyResponse.parse(from: data).toFlights()
        
        #expect(flights.count == DemoData.aircraft.count)
        let distances = flights.map { $0.distanceKm(from: DemoData.location) ?? .infinity }
        #expect((distances.max() ?? .infinity) < 100)
        #expect(flights.filter { $0.baroAltitude == nil }.count == 1)
    }
    
    @Test
    func testFlightsMoveAlongTheirTrack() {
        let aircraft = DemoData.Aircraft(
            icao24: "demo", callsign: "DEMO", country: "Germany", eastKm: 0, northKm: 0,
            altitude: 1000, speed: 100, track: 0, verticalRate: 0
        )
        let before = DemoData.position(of: aircraft, after: 0)
        let after = DemoData.position(of: aircraft, after: 1110)
        #expect(abs(after.latitude - before.latitude - 1) < 0.0001)
        #expect(abs(after.longitude - before.longitude) < 0.0001)
    }
    
    @Test
    func testUnknownRequestsAreNotFound() throws {
        let url = try #require(URL(string: "https://example.com/other"))
        #expect(DemoURLProtocol.responseBody(for: url, now: Date(), start: Date()) == nil)
    }
    
    @Test
    func testViewModelLoadsDemoFlights() async {
        let viewModel = DemoMode.makeViewModel(settings: .ephemeral())
        await viewModel.refreshFlights()
        #expect(viewModel.flights.count == DemoData.aircraft.count)
        #expect(viewModel.errorMessage == nil)
    }
}

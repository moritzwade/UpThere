import Foundation
import Testing

@testable import UpThere

@MainActor
struct SelectedFlightTests {
    private let viewModel = DemoMode.makeViewModel(settings: .ephemeral())
    private let start = Date(timeIntervalSince1970: 1_704_067_200)
    
    private func flight(_ id: String, altitude: Double, latitude: Double = 50, at date: Date) throws -> Flight {
        try #require(Flight(
            from: [
                id, "TEST1", "Germany", 0, Int(date.timeIntervalSince1970), 8.0, latitude, altitude,
                false, 200.0, 90.0, 0.0, NSNull(), altitude, NSNull(), false, 0
            ],
            lastUpdate: date
        ))
    }
    
    @Test
    func testRefreshUpdatesSelectedFlight() throws {
        let first = try flight("a", altitude: 1000, at: start)
        viewModel.show([first], at: start)
        viewModel.selectFlight(first)
        
        viewModel.show([try flight("a", altitude: 2000, latitude: 51, at: start + 10)], at: start + 10)
        
        #expect(viewModel.selectedFlight?.baroAltitude == 2000)
        #expect(viewModel.selectedFlight?.latitude == 51)
        #expect(!viewModel.isSelectedFlightOutdated)
    }
    
    @Test
    func testRefreshContinuesSelectedTrail() throws {
        let first = try flight("a", altitude: 1000, at: start)
        viewModel.show([first], at: start)
        viewModel.selectFlight(first)
        viewModel.selectedFlightTrail = FlightTrail(icao24: "a")
        
        viewModel.show([try flight("a", altitude: 1000, latitude: 51, at: start + 10)], at: start + 10)
        
        #expect(viewModel.selectedFlightTrail?.coordinates.last?.latitude == 51)
    }
    
    @Test
    func testMissingFlightStaysSelectedAsOutdated() throws {
        let first = try flight("a", altitude: 1000, at: start)
        viewModel.show([first], at: start)
        viewModel.selectFlight(first)
        
        viewModel.show([try flight("b", altitude: 3000, at: start + 10)], at: start + 10)
        #expect(viewModel.selectedFlight?.id == "a")
        #expect(viewModel.selectedFlight?.lastContact == start)
        #expect(viewModel.isSelectedFlightOutdated)
        
        viewModel.show([try flight("a", altitude: 4000, at: start + 20)], at: start + 20)
        #expect(viewModel.selectedFlight?.baroAltitude == 4000)
        #expect(!viewModel.isSelectedFlightOutdated)
    }
    
    @Test
    func testOnlyOneFlightIsSelectedAfterChangesAndRefresh() throws {
        let flights = try ["a", "b", "c"].map { try flight($0, altitude: 1000, at: start) }
        viewModel.show(flights, at: start)
        viewModel.selectFlight(flights[0])
        viewModel.selectFlight(flights[1])
        #expect(flights.map(\.id).filter(viewModel.isSelected) == ["b"])
        
        viewModel.show(flights.reversed(), at: start + 10)
        #expect(flights.map(\.id).filter(viewModel.isSelected) == ["b"])
        
        viewModel.selectFlight(nil)
        #expect(flights.map(\.id).filter(viewModel.isSelected).isEmpty)
    }
    
    @Test
    func testNothingIsOutdatedWithoutSelection() throws {
        viewModel.show([try flight("a", altitude: 1000, at: start)], at: start)
        #expect(viewModel.selectedFlight == nil)
        #expect(!viewModel.isSelectedFlightOutdated)
    }
}

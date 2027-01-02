import Foundation
import Testing

@testable import UpThere

struct FlightSearchTests {
    
    private func makeFlight(id: String = "3c6444", callsign: String) -> Flight {
        let state: [Any] = [
            id, callsign, "Germany", 1704067200, 1704067200, 8.5, 50.0, 10000.0, false,
            250.0, 180.0, 0.0, NSNull(), NSNull(), "1234", false, 0
        ]
        return Flight(from: state, lastUpdate: Date())!
    }
    
    // MARK: - Matching
    
    @Test(arguments: ["", "  ", "DLH", "dlh44", "DLH 441", " 441 ", "lufthansa", "Luft"])
    func testMatches(searchText: String) {
        #expect(makeFlight(callsign: "DLH441  ").matches(searchText: searchText))
    }
    
    @Test(arguments: ["UAL", "442", "United"])
    func testDoesNotMatch(searchText: String) {
        #expect(!makeFlight(callsign: "DLH441  ").matches(searchText: searchText))
    }
    
    @Test
    func testUnknownAirlineIsFoundByCallsignOnly() {
        let flight = makeFlight(callsign: "DEABC")
        #expect(flight.airlineName == nil)
        #expect(flight.matches(searchText: "deabc"))
        #expect(!flight.matches(searchText: "Lufthansa"))
    }
    
    // MARK: - View Model
    
    @Test
    @MainActor
    func testViewModelFiltersFlights() {
        let viewModel = UpThereViewModel()
        viewModel.show([
            makeFlight(id: "a", callsign: "DLH441"),
            makeFlight(id: "b", callsign: "UAL1234")
        ], at: Date())
        #expect(viewModel.filteredFlights.count == 2)
        
        viewModel.searchText = "lufthansa"
        #expect(viewModel.filteredFlights.map(\.id) == ["a"])
        #expect(viewModel.flights.count == 2)
    }
}

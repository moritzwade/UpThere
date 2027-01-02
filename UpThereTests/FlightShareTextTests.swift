import Foundation
import Testing

@testable import UpThere

struct FlightShareTextTests {
    private func flight(callsign: String = "DLH123 ", values: Bool = true) throws -> Flight {
        let missing = NSNull()
        return try #require(Flight(
            from: [
                "abc123", callsign, "Germany", values ? 1_704_067_200 : missing, 1_704_067_205,
                values ? 8.5 : missing, values ? -50.25 : missing, values ? 1000.0 : missing, false,
                values ? 100.0 : missing, 90.0, 0.0, missing, missing, missing, false, 0
            ] as [Any],
            lastUpdate: Date()
        ))
    }
    
    private func text(_ flight: Flight, route: FlightRouteInfo? = nil) throws -> String {
        FlightShareText.text(
            for: flight, route: route, altitudeUnit: .feet, speedUnit: .knots,
            locale: Locale(identifier: "en_US"), timeZone: try #require(TimeZone(identifier: "UTC"))
        )
    }
    
    @Test
    func testCompleteFlight() throws {
        let lines = try text(flight()).components(separatedBy: "\n")
        #expect(lines.count == 4)
        #expect(lines[0] == "DLH123, Lufthansa")
        #expect(lines[1].hasPrefix("Altitude 3"))
        #expect(lines[1].hasSuffix("speed 194\u{00A0}kt"))
        #expect(lines[2].contains("°\u{00A0}S"))
        #expect(lines[2].contains("Jan 1, 2024"))
        #expect(lines[2].contains("12:00"))
        #expect(lines[3] == "https://maps.apple.com/?ll=-50.2500,8.5000&q=DLH123")
    }
    
    @Test
    func testRouteIsIncludedIfKnown() throws {
        let route = FlightRouteInfo(
            airlineName: "Example Air", airlineIata: nil, airlineIcao: nil,
            departureAirportIcao: nil, departureAirportIata: "FRA", departureAirportName: nil,
            arrivalAirportIcao: nil, arrivalAirportIata: "LHR", arrivalAirportName: nil,
            scheduledDeparture: nil, estimatedDeparture: nil, scheduledArrival: nil, estimatedArrival: nil,
            flightStatus: nil
        )
        let lines = try text(flight(), route: route).components(separatedBy: "\n")
        #expect(lines[0] == "DLH123, Example Air")
        #expect(lines[1] == "FRA → LHR")
    }
    
    @Test
    func testMissingValuesAreLeftOut() throws {
        #expect(try text(flight(callsign: "", values: false)) == "Aircraft ABC123")
    }
}

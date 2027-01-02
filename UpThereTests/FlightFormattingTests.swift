import Foundation
import Testing

@testable import UpThere

struct FlightFormattingTests {
    private func flight(altitude: Any, speed: Any) throws -> Flight {
        try #require(Flight(
            from: [
                "a", "TEST1", "Germany", 0, 0, 8.0, 50.0, altitude, false, speed,
                90.0, 0.0, NSNull(), altitude, NSNull(), false, 0
            ],
            lastUpdate: Date()
        ))
    }
    
    @Test
    func testValuesFollowTheUnits() throws {
        let flight = try flight(altitude: 100.0, speed: 100.0)
        #expect(flight.altitudeText(in: .meters) == "100\u{00A0}m")
        #expect(flight.altitudeText(in: .feet) == "328\u{00A0}ft")
        #expect(flight.speedText(in: .kmh) == "360\u{00A0}km/h")
        #expect(flight.speedText(in: .knots) == "194\u{00A0}kt")
    }
    
    @Test
    func testMissingValuesHaveNoText() throws {
        let flight = try flight(altitude: NSNull(), speed: NSNull())
        #expect(flight.altitudeText(in: .meters) == nil)
        #expect(flight.speedText(in: .kmh) == nil)
    }
    
    @Test
    func testAccessibilityTextLeavesOutMissingValues() throws {
        let complete = try flight(altitude: 100.0, speed: 100.0)
        #expect(
            complete.accessibilityText(altitudeUnit: .meters, speedUnit: .kmh, distanceKm: 12.7)
                == "TEST1, altitude 100\u{00A0}m, speed 360\u{00A0}km/h, 12\u{00A0}km away"
        )
        let empty = try flight(altitude: NSNull(), speed: NSNull())
        #expect(empty.accessibilityText(altitudeUnit: .meters, speedUnit: .kmh) == "TEST1")
    }
}

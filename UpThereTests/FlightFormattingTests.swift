import Foundation
import Testing

@testable import UpThere

struct FlightFormattingTests {
    private func flight(altitude: Any, speed: Any, onGround: Bool = false, verticalRate: Any = 0.0) throws -> Flight {
        try #require(Flight(
            from: [
                "a", "TEST1", "Germany", 0, 0, 8.0, 50.0, altitude, onGround, speed,
                90.0, verticalRate, NSNull(), altitude, NSNull(), false, 0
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
    
    @Test
    func testFlightOnTheGroundHasNoAltitude() throws {
        let flight = try flight(altitude: 100.0, speed: 1.0, onGround: true, verticalRate: 5.0)
        #expect(flight.altitudeText(in: .meters) == "On ground")
        #expect(flight.verticalTrend == nil)
        #expect(AltitudeBand(flight: flight, unit: .meters) == .groundOrUnknown)
        #expect(flight.accessibilityText(altitudeUnit: .meters, speedUnit: .kmh).contains("on the ground"))
    }
    
    @Test
    func testVerticalTrend() throws {
        #expect(try flight(altitude: 1.0, speed: 1.0, verticalRate: 5.0).verticalTrend == .climbing)
        #expect(try flight(altitude: 1.0, speed: 1.0, verticalRate: -5.0).verticalTrend == .descending)
        #expect(try flight(altitude: 1.0, speed: 1.0, verticalRate: 0.3).verticalTrend == .level)
        #expect(try flight(altitude: 1.0, speed: 1.0, verticalRate: NSNull()).verticalTrend == nil)
    }
    
    @Test
    func testAltitudeBandsUseTheLimitsOfTheUnit() throws {
        // 3,020 m are 9,908 ft: already medium in meters, still low in feet, as the legend says
        let flight = try flight(altitude: 3_020.0, speed: 1.0)
        #expect(AltitudeBand(flight: flight, unit: .meters) == .medium)
        #expect(AltitudeBand(flight: flight, unit: .feet) == .low)
        #expect(AltitudeBand(flight: try self.flight(altitude: 9_000.0, speed: 1.0), unit: .meters) == .veryHigh)
        #expect(AltitudeBand(flight: try self.flight(altitude: 8_999.0, speed: 1.0), unit: .meters) == .high)
        #expect(AltitudeBand(flight: try self.flight(altitude: 1_500.0, speed: 1.0), unit: .meters) == .low)
        #expect(AltitudeBand(flight: try self.flight(altitude: 1_499.0, speed: 1.0), unit: .meters) == .veryLow)
        #expect(AltitudeBand(flight: try self.flight(altitude: NSNull(), speed: 1.0), unit: .meters) == .groundOrUnknown)
    }
    
    @Test
    func testPositionIsRounded() throws {
        let text = try #require(try flight(altitude: 1.0, speed: 1.0).positionText)
        #expect(text.hasSuffix("°\u{00A0}E"))
        #expect(text.contains("°\u{00A0}N"))
    }
}

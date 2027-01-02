import Foundation
import Testing

@testable import UpThere

struct OpenSkyResponseTests {
    
    // MARK: - Parse Tests
    
    @Test
    func testParseValidResponse() throws {
        let response = try OpenSkyResponse.parse(from: TestData.validResponseWithOneFlight)
        
        #expect(response.time == 1704067200)
        #expect(response.states != nil)
    }
    
    @Test
    func testParseResponseWithMultipleFlights() throws {
        let response = try OpenSkyResponse.parse(from: TestData.validResponseWithMultipleFlights)
        
        #expect(response.time == 1704067200)
        #expect(response.states?.count == 3)
    }
    
    @Test
    func testParseEmptyStatesArray() throws {
        let response = try OpenSkyResponse.parse(from: TestData.validResponseWithNoFlights)
        
        #expect(response.time == 1704067200)
        #expect(response.states?.isEmpty == true)
    }
    
    @Test
    func testParseNullStates() throws {
        let response = try OpenSkyResponse.parse(from: TestData.validResponseWithNullStates)
        
        #expect(response.time == 1704067200)
        #expect(response.states == nil)
    }
    
    @Test
    func testParseInvalidJSON() {
        do {
            _ = try OpenSkyResponse.parse(from: TestData.invalidJSON)
            #expect(Bool(false), "Should have thrown")
        } catch is OpenSkyError {
            // Expected - either OpenSkyError or NSError
        } catch {
            // Also acceptable - could be JSON error
        }
    }
    
    @Test
    func testParseMissingRequiredFields() {
        // Note: Missing states key returns empty array, not an error
        // This is the current behavior of the API response parsing
        do {
            let response = try OpenSkyResponse.parse(from: TestData.missingRequiredFields)
            #expect(response.time == 1704067200)
            #expect(response.states == nil)
        } catch {
            #expect(Bool(false), "Should not throw for missing optional fields")
        }
    }
    
    @Test
    func testParseWrongTimeType() {
        do {
            _ = try OpenSkyResponse.parse(from: TestData.wrongTimeType)
            #expect(Bool(false), "Should have thrown")
        } catch {
            #expect(error is OpenSkyError)
        }
    }
    
    // MARK: - toFlights Tests
    
    @Test
    func testToFlightsWithValidData() throws {
        let response = try OpenSkyResponse.parse(from: TestData.validResponseWithOneFlight)
        let flights = response.toFlights()
        
        #expect(flights.count == 1)
        #expect(flights[0].id == "3c6444")
        #expect(flights[0].callsign == "UAL1234 ")
    }
    
    @Test
    func testToFlightsWithMultipleFlights() throws {
        let response = try OpenSkyResponse.parse(from: TestData.validResponseWithMultipleFlights)
        let flights = response.toFlights()
        
        #expect(flights.count == 3)
    }
    
    @Test
    func testToFlightsWithEmptyStates() throws {
        let response = try OpenSkyResponse.parse(from: TestData.validResponseWithNoFlights)
        let flights = response.toFlights()
        
        #expect(flights.isEmpty)
    }
    
    @Test
    func testToFlightsWithNullStates() throws {
        let response = try OpenSkyResponse.parse(from: TestData.validResponseWithNullStates)
        let flights = response.toFlights()
        
        #expect(flights.isEmpty)
    }
    
    @Test
    func testToFlightsFlightOnGround() throws {
        let response = try OpenSkyResponse.parse(from: TestData.flightOnGround)
        let flights = response.toFlights()
        
        #expect(flights.count == 1)
        #expect(flights[0].onGround)
        #expect(flights[0].baroAltitude == 0.0)
    }
    
    @Test
    func testToFlightsFlightWithPartialData() throws {
        let response = try OpenSkyResponse.parse(from: TestData.flightWithPartialData)
        let flights = response.toFlights()
        
        #expect(flights.count == 1)
        // Flight should be created even with null values
        #expect(flights[0].latitude == nil)
        #expect(flights[0].longitude == nil)
        #expect(flights[0].baroAltitude == nil)
    }
    
    // MARK: - OpenSkyTrackResponse Tests
    
    @Test
    func testTrackToPositions() throws {
        let positions = try OpenSkyTrackResponse.parse(from: TestData.validTrackResponse).toPositions()
        
        // The waypoint without a position is skipped
        #expect(positions.count == 3)
        #expect(positions[0].latitude == 37.7000)
        #expect(positions[0].longitude == -122.5000)
        #expect(positions[0].date == Date(timeIntervalSince1970: 1704063600))
        #expect(positions[1].date == Date(timeIntervalSince1970: 1704065400))
        #expect(positions[2].latitude == 37.7749)
        #expect(positions[2].longitude == -122.4194)
    }
    
    @Test
    func testTrackEmptyPath() throws {
        let positions = try OpenSkyTrackResponse.parse(from: TestData.emptyTrackResponse).toPositions()
        #expect(positions.isEmpty)
    }
    
    @Test
    func testTrackNullPath() throws {
        let data = #"{"icao24": "3c6444", "path": null}"#.data(using: .utf8)!
        let positions = try OpenSkyTrackResponse.parse(from: data).toPositions()
        #expect(positions.isEmpty)
    }
    
    @Test
    func testTrackRejectsUnexpectedJSON() {
        let data = #"{"status": 404}"#.data(using: .utf8)!
        #expect(throws: OpenSkyError.self) {
            try OpenSkyTrackResponse.parse(from: data)
        }
    }
    
    @Test(arguments: [true, false])
    func testOnGroundAndLastContactAreTakenFromTheResponse(onGround: Bool) throws {
        let json = """
        {"time": 1700000000, "states": [["abc123", "TEST1", "Germany", 1699999990, 1699999991,
          8.0, 50.0, 1, \(onGround), 1, 0, 0, null, 1, null, false, 0]]}
        """
        let flight = try #require(OpenSkyResponse.parse(from: Data(json.utf8)).toFlights().first)
        #expect(flight.onGround == onGround)
        #expect(flight.lastContact == Date(timeIntervalSince1970: 1_699_999_991))
        #expect(flight.baroAltitude == 1)
        #expect(flight.velocity == 1)
    }
}

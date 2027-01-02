import XCTest

/// The main flows in the running app, with synthetic flights and a fixed location
final class MainFlowTests: XCTestCase {
    private var app: XCUIApplication!
    
    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-demo"]
        app.launch()
    }
    
    func testMapShowsFlights() {
        XCTAssertTrue(element("DLH1AB").waitForExistence(timeout: 15))
    }
    
    func testListShowsFlightsAndOpensDetails() {
        app.tabBars.buttons["Flights"].tap()
        let row = element("DLH1AB")
        XCTAssertTrue(row.waitForExistence(timeout: 15))
        XCTAssertTrue(app.navigationBars["Flights (9)"].exists)
        
        row.tap()
        let details = app.buttons["flightDetails"].firstMatch
        XCTAssertTrue(details.waitForExistence(timeout: 5))
        details.tap()
        
        XCTAssertTrue(app.navigationBars["Flight Details"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Share"].exists)
        app.buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Flight Details"].waitForNonExistence(timeout: 5))
    }
    
    func testSelectingMovesNoButtonOnTheMap() {
        let refresh = app.buttons["Refresh flights"]
        XCTAssertTrue(element("DLH1AB").waitForExistence(timeout: 15))
        let frame = refresh.frame
        
        element("DLH1AB").tap()
        XCTAssertTrue(app.buttons["selectedFlightCard"].waitForExistence(timeout: 5))
        XCTAssertEqual(refresh.frame, frame)
        refresh.tap()
        XCTAssertEqual(refresh.frame, frame)
        
        app.buttons["selectedFlightCard"].tap()
        XCTAssertTrue(app.navigationBars["Flight Details"].waitForExistence(timeout: 5))
    }
    
    func testOnlyTheSelectedMarkerLooksSelected() {
        let first = app.buttons["marker-demo01"]
        let second = app.buttons["marker-demo03"]
        XCTAssertTrue(first.waitForExistence(timeout: 15))
        XCTAssertFalse(first.isSelected)
        
        first.tap()
        XCTAssertTrue(first.isSelected)
        second.tap()
        XCTAssertTrue(second.isSelected)
        XCTAssertFalse(first.isSelected)
        
        app.buttons["Refresh flights"].tap()
        XCTAssertTrue(second.isSelected)
        XCTAssertFalse(first.isSelected)
    }
    
    func testListIsDescribedForVoiceOver() throws {
        app.tabBars.buttons["Flights"].tap()
        XCTAssertTrue(app.buttons["row-demo01"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["Sort"].exists)
        try app.performAccessibilityAudit(for: [.sufficientElementDescription, .trait])
    }
    
    func testSelectingInTheListIsAnnounced() {
        app.tabBars.buttons["Flights"].tap()
        let row = app.buttons["row-demo01"]
        XCTAssertTrue(row.waitForExistence(timeout: 15))
        XCTAssertFalse(row.isSelected)
        row.tap()
        XCTAssertTrue(app.buttons["flightDetails"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons.matching(identifier: "flightDetails").count, 1)
        XCTAssertTrue(row.isSelected)
    }
    
    func testAddsAFavorite() {
        XCTAssertTrue(app.buttons["marker-demo01"].waitForExistence(timeout: 15))
        app.buttons["marker-demo01"].tap()
        app.buttons["selectedFlightCard"].tap()
        let toggle = app.buttons["toggle-callsign"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        while !toggle.isHittable { app.swipeUp() }
        toggle.tap()
        XCTAssertTrue(toggle.isSelected)
        app.buttons["Done"].tap()
        
        app.tabBars.buttons["Favorites"].tap()
        XCTAssertTrue(app.buttons["favorite-callsign-DLH1AB"].waitForExistence(timeout: 5))
    }
    
    func testOpensSettings() {
        app.buttons["Settings"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
    }
    
    private func element(_ text: String) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", text))
            .firstMatch
    }
}

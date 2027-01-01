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
        app.buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Flight Details"].waitForNonExistence(timeout: 5))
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

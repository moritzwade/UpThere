import CoreLocation
import Foundation
import Testing

@testable import UpThere

@MainActor
struct AutoRefreshTests {
    
    @Test
    func testAnonymousIntervalIsAtLeastTenSeconds() {
        #expect(UpThereViewModel.autoRefreshInterval(configured: 5, isAuthenticated: false) == 10)
        #expect(UpThereViewModel.autoRefreshInterval(configured: 30, isAuthenticated: false) == 30)
    }
    
    @Test
    func testAuthenticatedIntervalIsUnchanged() {
        #expect(UpThereViewModel.autoRefreshInterval(configured: 5, isAuthenticated: true) == 5)
    }
    
    @Test
    func testManualModeHasNoInterval() {
        #expect(UpThereViewModel.autoRefreshInterval(configured: nil, isAuthenticated: false) == nil)
    }
    
    // MARK: - Waiting for the location
    
    private static let frankfurt = CLLocation(latitude: 50.03, longitude: 8.57)
    
    /// Runs the wait with a status and location that depend on how often the status was read
    private func pollsUntilDone(
        timeout: Duration,
        status: (Int) -> CLAuthorizationStatus,
        location: (Int) -> CLLocation?
    ) async -> Int {
        var polls = 0
        await UpThereViewModel.waitForLocation(
            timeout: timeout,
            pollInterval: .milliseconds(1),
            location: { location(polls) },
            status: {
                polls += 1
                return status(polls)
            }
        )
        return polls
    }
    
    @Test
    func testKnownLocationNeedsNoWait() async {
        let polls = await pollsUntilDone(
            timeout: .seconds(60),
            status: { _ in .authorizedAlways },
            location: { _ in Self.frankfurt }
        )
        #expect(polls == 0)
    }
    
    @Test
    func testWaitsUntilLocationArrives() async {
        let polls = await pollsUntilDone(
            timeout: .seconds(60),
            status: { _ in .authorizedAlways },
            location: { $0 >= 5 ? Self.frankfurt : nil }
        )
        #expect(polls == 5)
    }
    
    @Test(arguments: [CLAuthorizationStatus.denied, .restricted])
    func testDoesNotWaitWithoutAccess(status: CLAuthorizationStatus) async {
        let polls = await pollsUntilDone(timeout: .seconds(60), status: { _ in status }, location: { _ in nil })
        #expect(polls == 1)
    }
    
    @Test
    func testPermissionDialogDoesNotCountTowardsTimeout() async {
        // With a timeout of zero, only the undetermined status can keep the wait going
        let polls = await pollsUntilDone(
            timeout: .zero,
            status: { $0 < 5 ? .notDetermined : .denied },
            location: { _ in nil }
        )
        #expect(polls == 5)
    }
    
    @Test
    func testGivesUpAfterTimeout() async {
        let polls = await pollsUntilDone(
            timeout: .milliseconds(20),
            status: { _ in .authorizedAlways },
            location: { _ in nil }
        )
        #expect(polls >= 1)
    }
}

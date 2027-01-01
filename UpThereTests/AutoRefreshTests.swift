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
    ) async -> (polls: Int, timeoutChanges: [Bool]) {
        var polls = 0
        var timeoutChanges: [Bool] = []
        await UpThereViewModel.waitForLocation(
            timeout: timeout,
            pollInterval: .milliseconds(1),
            idlePollInterval: .milliseconds(1),
            location: { location(polls) },
            status: {
                polls += 1
                return status(polls)
            },
            onTimeoutChange: { timeoutChanges.append($0) }
        )
        return (polls, timeoutChanges)
    }
    
    @Test
    func testKnownLocationNeedsNoWait() async {
        let result = await pollsUntilDone(
            timeout: .seconds(60),
            status: { _ in .authorizedAlways },
            location: { _ in Self.frankfurt }
        )
        #expect(result.polls == 0)
    }
    
    @Test
    func testWaitsUntilLocationArrives() async {
        let result = await pollsUntilDone(
            timeout: .seconds(60),
            status: { _ in .authorizedAlways },
            location: { $0 >= 5 ? Self.frankfurt : nil }
        )
        #expect(result.polls == 5)
        #expect(result.timeoutChanges.isEmpty)
    }
    
    @Test(arguments: [CLAuthorizationStatus.denied, .restricted])
    func testKeepsWaitingUntilAccessIsGranted(status: CLAuthorizationStatus) async {
        let result = await pollsUntilDone(
            timeout: .seconds(60),
            status: { $0 < 5 ? status : .authorizedAlways },
            location: { $0 >= 7 ? Self.frankfurt : nil }
        )
        #expect(result.polls == 7)
        #expect(result.timeoutChanges.isEmpty)
    }
    
    @Test
    func testPermissionDialogDoesNotCountTowardsTimeout() async {
        let result = await pollsUntilDone(
            timeout: .zero,
            status: { _ in .notDetermined },
            location: { $0 >= 5 ? Self.frankfurt : nil }
        )
        #expect(result.timeoutChanges.isEmpty)
    }
    
    @Test
    func testReportsTimeoutOnceAndKeepsWaiting() async {
        let result = await pollsUntilDone(
            timeout: .zero,
            status: { _ in .authorizedAlways },
            location: { $0 >= 5 ? Self.frankfurt : nil }
        )
        #expect(result.polls == 5)
        #expect(result.timeoutChanges == [true])
    }
    
    @Test
    func testAccessChangeResetsTimeout() async {
        let result = await pollsUntilDone(
            timeout: .zero,
            status: { $0 < 3 ? .authorizedAlways : .denied },
            location: { $0 >= 5 ? Self.frankfurt : nil }
        )
        #expect(result.timeoutChanges == [true, false])
    }
}

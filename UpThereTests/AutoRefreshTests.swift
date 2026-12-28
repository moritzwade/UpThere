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
}

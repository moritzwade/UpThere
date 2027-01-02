import Foundation
import Testing

@testable import UpThere

struct RefreshErrorMessageTests {
    @Test
    func testReasonsTheUserCanUnderstand() {
        let offline = URLError(.notConnectedToInternet)
        #expect(RefreshErrorMessage.text(for: OpenSkyError.networkError(offline)) == RefreshErrorMessage.offline)
        // Requests for a token don't wrap their errors
        #expect(RefreshErrorMessage.text(for: offline) == RefreshErrorMessage.offline)
        #expect(RefreshErrorMessage.text(for: OpenSkyError.unauthorized) == RefreshErrorMessage.signInFailed)
        #expect(RefreshErrorMessage.text(for: OpenSkyError.rateLimited) == RefreshErrorMessage.rateLimited)
    }
    
    @Test(arguments: [
        OpenSkyError.invalidResponse,
        OpenSkyError.networkError(URLError(.timedOut)),
        OpenSkyError.networkError(URLError(.cannotFindHost)),
        NSError(domain: "Technical", code: -42)
    ] as [Error])
    func testEverythingElseIsNotAvailable(error: Error) {
        #expect(RefreshErrorMessage.text(for: error) == RefreshErrorMessage.unreachable)
    }
}

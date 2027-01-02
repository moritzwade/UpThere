import Foundation

/// Says in plain words why flights could not be loaded. The technical reason is only in the log.
enum RefreshErrorMessage {
    static let offline = "No internet connection."
    static let unreachable = "Flight data is not available right now. UpThere keeps trying."
    static let signInFailed = "Signing in to OpenSky failed. Check your account in the settings."
    static let rateLimited = "The limit for flight data is reached. New flights will follow later."
    
    static func text(for error: Error) -> String {
        switch error {
        case OpenSkyError.networkError(let underlying): return text(for: underlying)
        case OpenSkyError.unauthorized: return signInFailed
        case OpenSkyError.rateLimited: return rateLimited
        case let error as URLError where isOffline(error.code): return offline
        default: return unreachable
        }
    }
    
    private static func isOffline(_ code: URLError.Code) -> Bool {
        [.notConnectedToInternet, .dataNotAllowed, .internationalRoamingOff].contains(code)
    }
}

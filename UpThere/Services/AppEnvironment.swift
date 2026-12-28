import Foundation

/// Information about how the app process was launched
enum AppEnvironment {
    /// Whether the app is running as the host of a test bundle
    static let isRunningTests = ProcessInfo.processInfo.environment.keys.contains { $0.hasPrefix("XCTest") }
}

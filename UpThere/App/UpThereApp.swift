import SwiftUI

@main
struct UpThereApp: App {
    var body: some Scene {
        WindowGroup {
            // As a test host, don't load real settings or start tracking
            if AppEnvironment.isRunningTests {
                Text("Running tests")
            } else {
                ContentView(settings: .shared)
            }
        }
    }
}

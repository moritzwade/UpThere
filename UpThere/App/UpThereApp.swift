import SwiftUI

@main
struct UpThereApp: App {
    var body: some Scene {
        WindowGroup {
            // As a test host, don't load real settings or start tracking
            if AppEnvironment.isRunningTests {
                Text("Running tests")
            } else {
                mainView
            }
        }
    }
    
    private var mainView: some View {
        #if DEBUG
        if DemoMode.isActive {
            return ContentView(settings: DemoMode.settings, viewModel: DemoMode.viewModel)
        }
        #endif
        return ContentView(settings: .shared)
    }
}

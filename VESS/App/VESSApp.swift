import SwiftUI

@main
struct VESSApp: App {
    init() {
        LaunchTiming.appInit()
        CaptureBoxAhead.start()
    }

    var body: some Scene {
        WindowGroup {
            AppRootView()
        }
    }
}

import SwiftUI

@main
struct VESSApp: App {
    init() {
        LaunchTiming.appInit()
        CaptureBoxAhead.start()
        NotificationResponder.shared.install()
    }

    var body: some Scene {
        WindowGroup {
            AppRootView()
        }
    }
}

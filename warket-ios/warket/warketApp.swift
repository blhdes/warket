import SwiftUI

@main
struct WarketApp: App {
    init() {
        // Neither is in the App Store build: the log for the test runs, and the test app's invented data.
        #if DEBUG || APP_SANDBOX
        DeviceTestLog.start()
        #endif
        #if APP_SANDBOX
        SandboxStart.run()
        #endif
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                #if APP_SANDBOX
                .statusBarHidden(SandboxStart.isForTheStore)
                #endif
        }
    }
}

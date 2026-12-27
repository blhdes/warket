#if APP_SANDBOX
import Foundation
import UIKit

/// Gets the test app ready before the app reads anything: `SandboxStart.run()`
/// goes first in the app's `init()`, before its database opens.
///
/// The robot says how it wants to find the app through the launch environment.
/// Opened by hand there's none of that: it's as the last time left it.
///
/// - `SANDBOX_TEST`: the check's name, for the log.
/// - `SANDBOX_START_OVER`: the recipe to start from (`normal`, `empty`…), as if just installed.
/// - `SANDBOX_LOOK`: `light` or `dark`, without touching the iPhone's own setting.
/// - `SANDBOX_BOLD`: iOS's bold text, only in this app.
/// - `SANDBOX_AWAY`: what happened outside the app while it was in the background.
/// - `SANDBOX_SLOW`: what takes long in real life takes long here too.
/// - The app's own ones, if it needs more: `SandboxWorld.start` reads them.
@MainActor
enum SandboxStart {
    static let bundleIdentifier = "com.blhdes.warket.pruebas"

    /// Real photos for the App Store screenshots, if the app shows any. They aren't in
    /// the repo: `device-test.sh shots` copies them here from this app's `store.photos`.
    static let storePhotos = URL.documentsDirectory.appendingPathComponent("StorePhotos")
    /// The App Store pictures go inside an iPhone, without its hour, its signal or its battery.
    static var isForTheStore: Bool { ProcessInfo.processInfo.environment["SANDBOX_START_OVER"]?.hasPrefix("store") == true }

    static func run() {
        // Starting over erases the app's own data: never in the real app.
        guard Bundle.main.bundleIdentifier == bundleIdentifier else {
            fatalError("[sandbox] the invented data is only for \(bundleIdentifier)")
        }
        let wanted = ProcessInfo.processInfo.environment
        if let test = wanted["SANDBOX_TEST"] { print("[sandbox] ── \(test) ──") }
        let recipe = wanted["SANDBOX_START_OVER"]
        if recipe != nil { forgetEverything() }
        do {
            // iOS doesn't make this folder: SwiftData does, but later.
            try FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
        } catch {
            print("[sandbox] couldn't make the folder for the app's data: \(error)")
        }
        SandboxWorld.start(from: recipe, isSlow: wanted["SANDBOX_SLOW"] != nil, orders: wanted)
        SandboxScreen.start(look: wanted["SANDBOX_LOOK"], isBold: wanted["SANDBOX_BOLD"] != nil)

        if let whileAway = wanted["SANDBOX_AWAY"] { once(whileAway) }
    }

    /// Does what the robot asked for the first time the app comes back from the background.
    private static func once(_ whileAway: String) {
        var hasLeft = false, isPending = true
        NotificationCenter.default.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { hasLeft = true }
        }
        // iOS can also send this one when it opens, so it only counts after leaving.
        NotificationCenter.default.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated {
                guard isPending, hasLeft else { return }
                isPending = false
                print("[sandbox] while the app was away: \(whileAway)")
                SandboxWorld.meanwhile(whileAway)
            }
        }
    }

    /// Erases the test app's own data: database, settings, files and caches. The
    /// robot's log stays, or each check would erase the last one's. And the photos
    /// for the App Store, which are copied before the robot opens anything.
    private static func forgetEverything() {
        UserDefaults.standard.removePersistentDomain(forName: bundleIdentifier)
        for folder in [URL.applicationSupportDirectory, .cachesDirectory, .documentsDirectory, .temporaryDirectory] {
            for name in (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
            where name != DeviceTestLog.fileName && name != storePhotos.lastPathComponent {
                do {
                    try FileManager.default.removeItem(at: folder.appendingPathComponent(name))
                } catch {
                    // iOS keeps a few files of its own in there.
                    print("[sandbox] couldn't erase \(name): \(error.localizedDescription)")
                }
            }
        }
    }
}
#endif

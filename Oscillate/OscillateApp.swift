import SwiftUI

@main
struct OscillateApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        // The UI lives in a floating panel at the notch, not in a normal window.
        // Settings is the only conventional scene.
        Settings {
            SettingsView()
        }
        .windowResizability(.contentSize)
    }
}

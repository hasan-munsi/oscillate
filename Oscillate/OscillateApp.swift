import AppKit

/// Plain AppKit entry point rather than a SwiftUI `App`.
///
/// The only SwiftUI scene this app could have had was `Settings`, and opening that scene
/// from a menu item relies on the private `showSettingsWindow:` selector, whose name and
/// behaviour have shifted between macOS releases. Owning the window outright removes that
/// dependency — and removes the two empty 0x0 windows the `Settings` scene kept alive,
/// which made diagnosing the island's own windows harder than it needed to be.
@main
enum OscillateMain {
    /// `NSApplication.delegate` is a weak reference, so the delegate needs an owner.
    private static let delegate = AppDelegate()

    static func main() {
        let application = NSApplication.shared
        application.delegate = delegate
        // Background agent: no Dock icon, no menu bar of its own.
        application.setActivationPolicy(.accessory)
        application.run()
    }
}

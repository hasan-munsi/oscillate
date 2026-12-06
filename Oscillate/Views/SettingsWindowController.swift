import AppKit
import SwiftUI

/// Hosts the settings UI in a window this app controls.
///
/// A background agent has no Dock icon, so bringing the window forward takes an explicit
/// activation; without it the window can open behind whatever the user is working in. The
/// same activation is what lets permission dialogs raised from here actually appear.
@MainActor
final class SettingsWindowController {
    static let shared = SettingsWindowController()

    private var window: NSWindow?

    private init() {}

    func show() {
        if window == nil { window = makeWindow() }
        guard let window else { return }

        NSApp.activate(ignoringOtherApps: true)
        if !window.isVisible {
            window.center()
        }
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
    }

    private func makeWindow() -> NSWindow {
        let hosting = NSHostingController(rootView: SettingsView())
        let window = NSWindow(contentViewController: hosting)
        window.title = "Oscillate Settings"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 480, height: 600))
        window.center()
        return window
    }
}

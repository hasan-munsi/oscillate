import AppKit
import CoreGraphics
import OSLog
import SwiftUI
import UserNotifications

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var menuBarController: MenuBarController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NotchManager.shared.start()
        menuBarController = MenuBarController()

        // Always-on, permission-free features.
        NowPlayingCenter.shared.start()
        ClipboardHistory.shared.start()
        BatteryMonitor.shared.start()

        // Opt-in features start only if the user previously turned them on, so a fresh
        // install triggers no permission prompts at all.
        if CalendarFeed.shared.access == .granted {
            CalendarFeed.shared.start()
        }
        if DictationEngine.shared.isEnabled {
            DictationEngine.shared.attach()
        }
        if Watchers.isEnabled {
            Watchers.setEnabled(true)
        }
        if NotificationFeed.shared.isEnabled {
            NotificationFeed.shared.start()
        }

        // Used only by the focus timer when a session ends.
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    /// Launching the app again while it is already running opens Settings. With no Dock
    /// icon that is the usual way back into a background agent, and it gives the menu bar
    /// item a second, more discoverable route.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        SettingsWindowController.shared.show()
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        NotchManager.shared.stop()
        NowPlayingCenter.shared.stop()
        ClipboardHistory.shared.stop()
        BatteryMonitor.shared.stop()
        CalendarFeed.shared.stop()
        DictationEngine.shared.detach()
        NotificationFeed.shared.stop()
        Watchers.downloads.stop()
        Watchers.screenshots.stop()
    }
}

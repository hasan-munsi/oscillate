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

}

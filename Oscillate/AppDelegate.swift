import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var menuBarController: MenuBarController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NotchManager.shared.start()
        menuBarController = MenuBarController()
    }

    func applicationWillTerminate(_ notification: Notification) {
        NotchManager.shared.stop()
    }
}

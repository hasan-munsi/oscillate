import AppKit
import OSLog

/// Creates one island per screen and drives hover by sampling the pointer.
///
/// Hover is tracked by polling `NSEvent.mouseLocation` rather than by SwiftUI's `onHover`,
/// an `NSTrackingArea`, or `NSEvent` monitors. The panel is mostly transparent and passes
/// clicks through, which makes view-level hover unreliable at the edges; and global event
/// monitors are a permission-sensitive path we would rather not depend on for something as
/// basic as showing the island. Reading the pointer position needs no permission at all.
///
/// Sampling is adaptive: slow while the pointer is far from the top of the screen, fast once
/// it is close enough to matter, so the cost is negligible but the island still feels instant.
@MainActor
final class NotchManager {
    static let shared = NotchManager()

    /// How near the top of a screen the pointer must be before sampling speeds up.
    private static let attentionBand: CGFloat = 220
    private static let idleInterval: TimeInterval = 0.20
    private static let activeInterval: TimeInterval = 0.04

    /// How long the pointer must rest on the island before it opens.
    ///
    /// Opening on contact made the island fire constantly while reaching for the menu bar
    /// or the traffic lights. Requiring a deliberate pause means it only appears when asked
    /// for. Adjustable in Settings; this is the default.
    static let defaultOpenDelay: TimeInterval = 0.9
    /// Leaving is forgiving but quick: enough to survive a wobble at the edge, not enough
    /// to feel sticky.
    private static let closeDelay: TimeInterval = 0.25

    static var openDelay: TimeInterval {
        let stored = UserDefaults.standard.double(forKey: "islandOpenDelay")
        return stored > 0 ? stored : defaultOpenDelay
    }

    private var controllers: [CGDirectDisplayID: NotchController] = [:]
    private var timer: DispatchSourceTimer?
    private var isSamplingFast = false
    private let queue = DispatchQueue(label: "com.hasanmunsi.oscillate.hover", qos: .userInteractive)

    /// Which island the pointer is resting on, and since when. Cleared the moment it moves
    /// away, so the dwell has to be continuous rather than cumulative.
    private var dwellTarget: CGDirectDisplayID?
    private var dwellStarted: Date?
    /// When the pointer left an open island; used to delay the close slightly.
    private var leftAt: Date?

    private init() {}

    func start() {
        rebuildScreens()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
        startHoverTracking(fast: false)
    }

    func stop() {
        timer?.cancel()
        timer = nil
        controllers.values.forEach { $0.close() }
        controllers.removeAll()
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - Screens

    @objc private func screensChanged() {
        // Screen parameter changes arrive in bursts while displays settle.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            self?.rebuildScreens()
        }
    }

    private func rebuildScreens() {
        var seen: Set<CGDirectDisplayID> = []
        for screen in NSScreen.screens {
            guard let geometry = NotchGeometry(screen: screen) else { continue }
            seen.insert(geometry.screenID)
            if let existing = controllers[geometry.screenID] {
                existing.update(geometry: geometry)
            } else {
                controllers[geometry.screenID] = NotchController(geometry: geometry)
                Logger.notch.info(
                    """
                    island on screen \(geometry.screenID, privacy: .public)                     notch=\(geometry.hasPhysicalNotch, privacy: .public)                     collapsed=\(NSStringFromRect(geometry.collapsedRect), privacy: .public)
                    """
                )
            }
        }
        // Drop panels for displays that went away.
        for (id, controller) in controllers where !seen.contains(id) {
            controller.close()
            controllers.removeValue(forKey: id)
        }
    }

    // MARK: - Hover

    private func startHoverTracking(fast: Bool) {
        timer?.cancel()
        isSamplingFast = fast
        let interval = fast ? Self.activeInterval : Self.idleInterval
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now(), repeating: interval, leeway: .milliseconds(5))
        timer.setEventHandler {
            let mouse = NSEvent.mouseLocation
            DispatchQueue.main.async { self.sample(mouse: mouse) }
        }
        self.timer = timer
        timer.resume()
    }

    private func sample(mouse: CGPoint) {
        // Speed sampling up only when the pointer is plausibly heading for an island.
        let nearTop = controllers.values.contains { controller in
            mouse.y > controller.state.geometry.panelRect.maxY - Self.attentionBand
        }
        if nearTop != isSamplingFast {
            startHoverTracking(fast: nearTop)
        }

        let hovered = controllers.first { $0.value.activeScreenRect.contains(mouse) }?.key
        let anyExpanded = controllers.values.contains { $0.state.isExpanded }

        guard let hovered else {
            dwellTarget = nil
            dwellStarted = nil
            guard anyExpanded else {
                // Nothing open, so there is no pending close. Clearing this matters: a
                // stale timestamp would make the *next* close fire instantly.
                leftAt = nil
                return
            }
            // Grace period so a wobble at the boundary does not snap it shut.
            let leftAt = leftAt ?? Date()
            self.leftAt = leftAt
            if Date().timeIntervalSince(leftAt) >= Self.closeDelay {
                self.leftAt = nil
                controllers.values.forEach { $0.setExpanded(false) }
            }
            return
        }

        leftAt = nil

        // Already open on this screen: nothing to decide.
        if controllers[hovered]?.state.isExpanded == true {
            dwellTarget = nil
            dwellStarted = nil
            return
        }

        // Start, or continue, the dwell. Moving to a different island restarts it.
        if dwellTarget != hovered {
            dwellTarget = hovered
            dwellStarted = Date()
            return
        }
        guard let started = dwellStarted,
              Date().timeIntervalSince(started) >= Self.openDelay else { return }

        dwellTarget = nil
        dwellStarted = nil
        for (id, controller) in controllers {
            controller.setExpanded(id == hovered)
        }
    }
}

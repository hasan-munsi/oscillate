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

    private var controllers: [CGDirectDisplayID: NotchController] = [:]
    private var timer: DispatchSourceTimer?
    private var isSamplingFast = false
    private let queue = DispatchQueue(label: "com.hasanmunsi.oscillate.hover", qos: .userInteractive)
    /// Pointer must stay outside for this many consecutive samples before collapsing, so a
    /// fast graze along the edge does not make the island flicker.
    private var outsideSamples = 0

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
            let panel = controller.state.geometry.panelRect
            return mouse.y > panel.maxY - Self.attentionBand
        }
        if nearTop != isSamplingFast {
            startHoverTracking(fast: nearTop)
        }

        let hovered = controllers.first { $0.value.activeScreenRect.contains(mouse) }?.key

        if let hovered {
            outsideSamples = 0
            for (id, controller) in controllers {
                controller.setExpanded(id == hovered)
            }
            return
        }

        guard controllers.values.contains(where: { $0.state.isExpanded }) else {
            outsideSamples = 0
            return
        }
        outsideSamples += 1
        // Roughly 120ms of continuous absence at the fast rate.
        guard outsideSamples >= 3 else { return }
        outsideSamples = 0
        controllers.values.forEach { $0.setExpanded(false) }
    }
}

import AppKit
import OSLog
import SwiftUI

/// Owns one panel on one screen and keeps it in step with the island's state.
@MainActor
final class NotchController {
    let state: NotchState
    private let panel: NotchPanel
    private let contentView: PassthroughContentView

    init(geometry: NotchGeometry) {
        state = NotchState(geometry: geometry)
        panel = NotchPanel(contentRect: geometry.panelRect)

        let hosting = NSHostingView(rootView: NotchRootView(state: state))
        hosting.translatesAutoresizingMaskIntoConstraints = false

        let container = PassthroughContentView(frame: CGRect(origin: .zero, size: geometry.panelRect.size))
        container.addSubview(hosting)
        NSLayoutConstraint.activate([
            hosting.topAnchor.constraint(equalTo: container.topAnchor),
            hosting.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            hosting.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            hosting.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])
        contentView = container
        panel.contentView = container

        refreshInteractiveRegion()
        panel.orderFrontRegardless()
    }

    var screenID: CGDirectDisplayID { state.geometry.screenID }

    func update(geometry: NotchGeometry) {
        state.update(geometry: geometry)
        panel.setFrame(geometry.panelRect, display: true)
        contentView.frame = CGRect(origin: .zero, size: geometry.panelRect.size)
        refreshInteractiveRegion()
    }

    /// The area the mouse must be inside for the island to count as hovered, in global
    /// screen coordinates. Expands with the island so moving into it doesn't collapse it.
    var activeScreenRect: CGRect {
        let geometry = state.geometry
        if state.isExpanded {
            let size = NotchGeometry.expandedSize
            let width = size.width - 40
            let height = size.height - 40
            return CGRect(
                x: geometry.panelRect.midX - width / 2,
                y: geometry.panelRect.maxY - height,
                width: width,
                height: height
            )
        }
        return geometry.collapsedRect
    }

    func setExpanded(_ expanded: Bool) {
        let target: NotchState.Mode = expanded ? .expanded : .collapsed
        guard state.mode != target else { return }
        state.mode = target
        refreshInteractiveRegion()
        Logger.hover.info(
            "screen \(self.screenID, privacy: .public) -> \(expanded ? "expanded" : "collapsed", privacy: .public)"
        )
    }

    func close() {
        panel.orderOut(nil)
    }

    private func refreshInteractiveRegion() {
        let rect = activeScreenRect
        contentView.interactiveRect = CGRect(
            x: rect.minX - state.geometry.panelRect.minX,
            y: rect.minY - state.geometry.panelRect.minY,
            width: rect.width,
            height: rect.height
        )
    }
}

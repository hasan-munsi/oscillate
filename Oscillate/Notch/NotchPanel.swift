import AppKit
import SwiftUI

/// Content view that only accepts clicks inside the island.
///
/// The panel spans a large rectangle so the island has room to expand into, but most of
/// that rectangle is transparent. Without this, the panel would swallow clicks meant for
/// whatever is underneath it.
final class PassthroughContentView: NSView {
    /// The region, in this view's coordinates, that should receive mouse events.
    var interactiveRect: CGRect = .zero

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard interactiveRect.contains(point) else { return nil }
        return super.hitTest(point)
    }
}

/// A borderless, always-on-top panel pinned to the top of one screen.
///
/// `.nonactivatingPanel` matters: clicking the island must not steal focus from whatever
/// the user is typing in.
final class NotchPanel: NSPanel {
    init(contentRect: CGRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        // Above the menu bar, so the island can sit over the notch.
        level = .init(Int(CGWindowLevelForKey(.statusWindow)) + 1)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        ignoresMouseEvents = false
        hidesOnDeactivate = false
        isMovable = false
        isReleasedWhenClosed = false
        animationBehavior = .none
    }

    // A borderless panel refuses key status by default, which would break text fields later.
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

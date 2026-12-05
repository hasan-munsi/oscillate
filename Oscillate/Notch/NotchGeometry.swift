import AppKit

/// Where the island sits on a given screen, in global screen coordinates.
///
/// On a MacBook with a notch the collapsed rect is the notch itself, measured from the
/// screen's safe area rather than hardcoded — notch width differs between models. On any
/// other display there is no notch to borrow, so an island of the same proportions is
/// drawn at the top centre instead.
struct NotchGeometry: Equatable {
    /// A notch-less screen gets an island this size.
    static let syntheticSize = CGSize(width: 190, height: 32)
    /// How much room the expanded panel needs. The window is always this big; the visible
    /// island is drawn inside it, which keeps hit-testing and animation simple.
    ///
    /// Kept deliberately compact: the island should feel like the notch growing a little,
    /// not a dialog landing on top of the screen.
    static let expandedSize = CGSize(width: 500, height: 258)

    /// Inset of the drawn island inside the panel, leaving room for the shadow and the
    /// concave shoulders.
    static let islandInset: CGFloat = 24

    static var expandedIslandSize: CGSize {
        CGSize(width: expandedSize.width - islandInset * 2,
               height: expandedSize.height - islandInset * 2)
    }

    let screenID: CGDirectDisplayID
    let hasPhysicalNotch: Bool
    /// The notch, or the synthetic island, in global screen coordinates.
    let collapsedRect: CGRect
    /// The full area the panel occupies, anchored to the top of the screen.
    let panelRect: CGRect

    init?(screen: NSScreen) {
        guard let number = screen.deviceDescription[.init("NSScreenNumber")] as? NSNumber else {
            return nil
        }
        screenID = CGDirectDisplayID(number.uint32Value)

        let frame = screen.frame
        let insets = screen.safeAreaInsets

        if insets.top > 0,
           let left = screen.auxiliaryTopLeftArea,
           let right = screen.auxiliaryTopRightArea {
            // The notch is the gap the menu bar cannot use, between the two auxiliary areas.
            let width = frame.width - left.width - right.width
            hasPhysicalNotch = width > 1
            collapsedRect = CGRect(
                x: frame.minX + left.width,
                y: frame.maxY - insets.top,
                width: hasPhysicalNotch ? width : Self.syntheticSize.width,
                height: insets.top
            )
        } else {
            hasPhysicalNotch = false
            collapsedRect = CGRect(
                x: frame.midX - Self.syntheticSize.width / 2,
                y: frame.maxY - Self.syntheticSize.height,
                width: Self.syntheticSize.width,
                height: Self.syntheticSize.height
            )
        }

        let width = max(Self.expandedSize.width, collapsedRect.width + 80)
        let height = Self.expandedSize.height
        // Keep the panel centred on the island but fully on screen.
        let x = min(max(collapsedRect.midX - width / 2, frame.minX), frame.maxX - width)
        panelRect = CGRect(x: x, y: frame.maxY - height, width: width, height: height)
    }

    /// The collapsed island expressed in the panel's own coordinate space.
    var collapsedRectInPanel: CGRect {
        CGRect(
            x: collapsedRect.minX - panelRect.minX,
            y: collapsedRect.minY - panelRect.minY,
            width: collapsedRect.width,
            height: collapsedRect.height
        )
    }
}

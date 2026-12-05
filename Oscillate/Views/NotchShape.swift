import SwiftUI

/// The island outline: flush with the top edge of the screen, rounded along the bottom,
/// with small concave shoulders where it meets the menu bar so it reads as part of the
/// hardware rather than a floating rectangle.
struct NotchShape: Shape {
    var bottomRadius: CGFloat
    var shoulderRadius: CGFloat

    /// Lets SwiftUI interpolate the corner radii while the island resizes.
    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(bottomRadius, shoulderRadius) }
        set {
            bottomRadius = newValue.first
            shoulderRadius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let bottom = min(bottomRadius, rect.height / 2, rect.width / 2)
        let shoulder = min(shoulderRadius, rect.width / 2, rect.height / 2)
        var path = Path()

        path.move(to: CGPoint(x: rect.minX - shoulder, y: rect.minY))
        // Concave curve sweeping in from the menu bar on the left.
        path.addQuadCurve(
            to: CGPoint(x: rect.minX, y: rect.minY + shoulder),
            control: CGPoint(x: rect.minX, y: rect.minY)
        )
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - bottom))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + bottom, y: rect.maxY),
            control: CGPoint(x: rect.minX, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.maxX - bottom, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.maxY - bottom),
            control: CGPoint(x: rect.maxX, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + shoulder))
        // Mirror of the left shoulder.
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX + shoulder, y: rect.minY),
            control: CGPoint(x: rect.maxX, y: rect.minY)
        )
        path.closeSubpath()
        return path
    }
}

import SwiftUI

/// Everything drawn inside the panel, top-aligned so the island grows downward from the
/// screen edge the way the hardware notch does.
///
/// The content is laid out once at its full expanded size and then *clipped by the island
/// shape*. Growing the shape therefore unveils content that is already in place, rather
/// than resizing and re-laying-out a view tree mid-animation. That is what makes the
/// transition read as one continuous movement instead of a pop.
struct NotchRootView: View {
    @ObservedObject var state: NotchState

    private var collapsed: CGRect { state.geometry.collapsedRectInPanel }
    private var expanded: CGSize { NotchGeometry.expandedIslandSize }

    private var size: CGSize {
        state.isExpanded ? expanded : CGSize(width: collapsed.width, height: collapsed.height)
    }

    private var shape: NotchShape {
        NotchShape(
            bottomRadius: state.isExpanded ? 20 : 10,
            shoulderRadius: state.isExpanded ? 11 : 7
        )
    }

    /// One spring drives size and corner radii together. Slightly over-damped so it settles
    /// without a visible wobble.
    private var geometryAnimation: Animation {
        .spring(response: 0.36, dampingFraction: 0.86)
    }

    /// Content fades a touch after the shape starts opening and leaves immediately on close,
    /// so text never appears to spill out of an island that is still too small for it.
    private var contentAnimation: Animation {
        state.isExpanded
            ? .easeOut(duration: 0.20).delay(0.08)
            : .easeIn(duration: 0.10)
    }

    var body: some View {
        VStack(spacing: 0) {
            island
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var island: some View {
        shape
            .fill(.black)
            .frame(width: size.width, height: size.height)
            .overlay(alignment: .top) {
                IslandContentView()
                    // Bottom inset clears the 20pt corner radius: content laid out flush to
                    // the frame would be clipped by the rounded corners of the shape.
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 18)
                    .frame(width: expanded.width, height: expanded.height, alignment: .top)
                    .opacity(state.isExpanded ? 1 : 0)
                    .allowsHitTesting(state.isExpanded)
                    .animation(contentAnimation, value: state.mode)
            }
            .clipShape(shape)
            .animation(geometryAnimation, value: state.mode)
    }
}

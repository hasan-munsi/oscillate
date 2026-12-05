import SwiftUI

/// Everything drawn inside the panel. Top-aligned so the island grows downward from the
/// screen edge, the way the hardware notch does.
struct NotchRootView: View {
    @ObservedObject var state: NotchState

    private var collapsed: CGRect { state.geometry.collapsedRectInPanel }

    private var islandSize: CGSize {
        state.isExpanded
            ? CGSize(width: NotchGeometry.expandedSize.width - 40,
                     height: NotchGeometry.expandedSize.height - 40)
            : CGSize(width: collapsed.width, height: collapsed.height)
    }

    var body: some View {
        VStack(spacing: 0) {
            island
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var island: some View {
        ZStack {
            NotchShape(
                bottomRadius: state.isExpanded ? 22 : 10,
                shoulderRadius: state.isExpanded ? 12 : 7
            )
            .fill(.black)

            if state.isExpanded {
                IslandContentView()
                    .padding(.horizontal, 18)
                    .padding(.vertical, 14)
                    .transition(.opacity.combined(with: .scale(scale: 0.97, anchor: .top)))
            }
        }
        .frame(width: islandSize.width, height: islandSize.height)
        // Only the island itself is clickable; the rest of the panel is see-through.
        .animation(.spring(response: 0.32, dampingFraction: 0.78), value: state.mode)
    }
}

/// The expanded island's contents live in `IslandContentView`.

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
                NotchContentView()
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

/// Placeholder for the feature panes. Each one lands here in a later phase.
struct NotchContentView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "waveform")
                    .font(.system(size: 13, weight: .medium))
                Text("Oscillate")
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Text("v\(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?")")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            Divider().opacity(0.25)
            Text("Shelf, now playing, clipboard and the rest arrive here.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

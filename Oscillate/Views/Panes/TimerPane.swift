import SwiftUI

/// A focus/break timer driven off a wall-clock deadline, so sleep cannot drift it.
struct TimerPane: View {
    @ObservedObject var timer = FocusTimer.shared

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: timer.phase.symbolName)
                    .font(.system(size: 15))
                    .foregroundStyle(.white.opacity(0.7))
                Text(timer.phase.rawValue)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.8))
                Spacer()
                Text(timer.formattedRemaining)
                    .font(.system(size: 26, weight: .light, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white)
            }

            ProgressView(value: timer.progress)
                .progressViewStyle(.linear)
                .tint(timer.phase == .focus ? .orange : .green)
                .frame(height: 3)

            HStack(spacing: 8) {
                control(timer.isRunning ? "Pause" : "Start",
                        symbol: timer.isRunning ? "pause.fill" : "play.fill",
                        prominent: true) { timer.toggle() }
                control("Reset", symbol: "arrow.counterclockwise") { timer.reset() }
                control(timer.phase == .focus ? "Break" : "Focus",
                        symbol: "arrow.left.arrow.right") { timer.switchPhase() }
                Spacer()
                if timer.completedFocusSessions > 0 {
                    Text("\(timer.completedFocusSessions) done today")
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.4))
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func control(_ title: String, symbol: String, prominent: Bool = false,
                         action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: symbol).font(.system(size: 9))
                Text(title).font(.system(size: 10, weight: prominent ? .semibold : .regular))
            }
            .foregroundStyle(.white.opacity(prominent ? 0.95 : 0.7))
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(Capsule().fill(.white.opacity(prominent ? 0.18 : 0.08)))
        }
        .buttonStyle(.plain)
    }
}

import SwiftUI

/// The expanded island: now playing on top, a row of panes below, status along the bottom.
struct IslandContentView: View {
    @State private var tab: IslandTab = .shelf
    @ObservedObject private var battery = BatteryMonitor.shared
    @ObservedObject private var timer = FocusTimer.shared
    @ObservedObject private var dictation = DictationEngine.shared

    var body: some View {
        VStack(spacing: 8) {
            NowPlayingView()
            tabBar
            pane
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            statusStrip
        }
        .foregroundStyle(.white)
    }

    private var tabBar: some View {
        HStack(spacing: 4) {
            ForEach(IslandTab.allCases) { item in
                Button { tab = item } label: {
                    HStack(spacing: 4) {
                        Image(systemName: item.symbolName).font(.system(size: 10))
                        if tab == item {
                            Text(item.title).font(.system(size: 10, weight: .medium))
                        }
                    }
                    .foregroundStyle(.white.opacity(tab == item ? 0.95 : 0.5))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        Capsule().fill(.white.opacity(tab == item ? 0.16 : 0.0))
                    )
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(item.title))
            }
            Spacer()
        }
        .animation(.easeOut(duration: 0.15), value: tab)
    }

    @ViewBuilder
    private var pane: some View {
        switch tab {
        case .shelf: ShelfPane()
        case .clipboard: ClipboardPane()
        case .calendar: CalendarPane()
        case .timer: TimerPane()
        case .notifications: NotificationsPane()
        case .display: DisplayPane()
        }
    }

    private var statusStrip: some View {
        HStack(spacing: 12) {
            if let state = battery.state {
                HStack(spacing: 4) {
                    Image(systemName: state.symbolName).font(.system(size: 10))
                    Text("\(state.percentage)%").font(.system(size: 10))
                    if let time = state.timeDescription {
                        Text("· \(time)")
                            .font(.system(size: 9))
                            .foregroundStyle(.white.opacity(0.4))
                    }
                }
                .foregroundStyle(.white.opacity(0.6))
            }

            if timer.isRunning {
                HStack(spacing: 4) {
                    Image(systemName: timer.phase.symbolName).font(.system(size: 10))
                    Text(timer.formattedRemaining)
                        .font(.system(size: 10).monospacedDigit())
                }
                .foregroundStyle(.white.opacity(0.6))
            }

            Spacer()

            if case .listening = dictation.state {
                HStack(spacing: 4) {
                    Image(systemName: "mic.fill").font(.system(size: 10))
                    Text(dictation.partialText.isEmpty ? "Listening…" : dictation.partialText)
                        .font(.system(size: 10))
                        .lineLimit(1)
                }
                .foregroundStyle(.red.opacity(0.9))
            }
        }
    }
}

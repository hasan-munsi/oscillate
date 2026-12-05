import SwiftUI

/// The expanded island. Laid out as a compact header, a row of icon tabs, and the pane.
///
/// Sizing is deliberately tight. An island that fills a third of the screen stops feeling
/// like part of the hardware, so the header folds status (battery, timer, dictation) into
/// its trailing edge rather than taking a row of its own.
struct IslandContentView: View {
    @State private var tab: IslandTab = .shelf
    @ObservedObject private var battery = BatteryMonitor.shared
    @ObservedObject private var timer = FocusTimer.shared
    @ObservedObject private var dictation = DictationEngine.shared

    var body: some View {
        VStack(spacing: 6) {
            header
            tabBar
            pane
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                // Crossfade rather than snap, so switching panes reads as one surface
                // changing contents instead of two views swapping places.
                .id(tab)
                .transition(.opacity)
                .animation(.easeInOut(duration: 0.14), value: tab)
        }
        .foregroundStyle(.white)
    }

    private var header: some View {
        HStack(spacing: 8) {
            NowPlayingView()
            status
        }
        .frame(height: 36)
    }

    @ViewBuilder
    private var status: some View {
        HStack(spacing: 7) {
            if case .listening = dictation.state {
                Image(systemName: "mic.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(.red.opacity(0.9))
            }
            if timer.isRunning {
                Text(timer.formattedRemaining)
                    .font(.system(size: 10).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.55))
            }
            if let state = battery.state {
                HStack(spacing: 3) {
                    Image(systemName: state.symbolName).font(.system(size: 10))
                    Text("\(state.percentage)").font(.system(size: 10))
                }
                .foregroundStyle(.white.opacity(0.55))
            }
        }
        .fixedSize()
    }

    private var tabBar: some View {
        HStack(spacing: 2) {
            ForEach(IslandTab.allCases) { item in
                Button { tab = item } label: {
                    Image(systemName: item.symbolName)
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(tab == item ? 0.95 : 0.4))
                        .frame(width: 26, height: 20)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(.white.opacity(tab == item ? 0.15 : 0))
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(item.title)
                .accessibilityLabel(Text(item.title))
            }
            Spacer(minLength: 0)
            Text(tab.title)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(.white.opacity(0.35))
        }
        .frame(height: 20)
        .animation(.easeOut(duration: 0.12), value: tab)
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
}

import Combine
import Foundation
import UserNotifications

/// A focus/break timer that lives in the island.
@MainActor
final class FocusTimer: ObservableObject {
    static let shared = FocusTimer()

    enum Phase: String, Equatable {
        case focus = "Focus"
        case shortBreak = "Break"

        var duration: TimeInterval {
            switch self {
            case .focus: return 25 * 60
            case .shortBreak: return 5 * 60
            }
        }

        var symbolName: String {
            switch self {
            case .focus: return "brain.head.profile"
            case .shortBreak: return "cup.and.saucer"
            }
        }
    }

    @Published private(set) var phase: Phase = .focus
    @Published private(set) var remaining: TimeInterval = Phase.focus.duration
    @Published private(set) var isRunning = false
    @Published private(set) var completedFocusSessions = 0

    private var timer: Timer?
    /// Wall-clock deadline rather than a tick count, so sleeping the Mac cannot drift it.
    private var deadline: Date?

    private init() {}

    var progress: Double {
        let total = phase.duration
        guard total > 0 else { return 0 }
        return min(max(1 - remaining / total, 0), 1)
    }

    var formattedRemaining: String {
        let total = Int(max(remaining, 0).rounded())
        return String(format: "%02d:%02d", total / 60, total % 60)
    }

    func toggle() { isRunning ? pause() : start() }

    func start() {
        guard !isRunning else { return }
        isRunning = true
        deadline = Date().addingTimeInterval(remaining)
        let timer = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func pause() {
        isRunning = false
        timer?.invalidate()
        timer = nil
        if let deadline { remaining = max(deadline.timeIntervalSinceNow, 0) }
        deadline = nil
    }

    func reset() {
        pause()
        remaining = phase.duration
    }

    func switchPhase() {
        pause()
        phase = phase == .focus ? .shortBreak : .focus
        remaining = phase.duration
    }

    private func tick() {
        guard let deadline else { return }
        remaining = max(deadline.timeIntervalSinceNow, 0)
        guard remaining <= 0 else { return }

        pause()
        if phase == .focus { completedFocusSessions += 1 }
        notifyFinished()
        phase = phase == .focus ? .shortBreak : .focus
        remaining = phase.duration
    }

    private func notifyFinished() {
        let content = UNMutableNotificationContent()
        content.title = phase == .focus ? "Focus session done" : "Break over"
        content.body = phase == .focus ? "Time for a break." : "Back to it."
        let request = UNNotificationRequest(
            identifier: UUID().uuidString, content: content, trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }
}

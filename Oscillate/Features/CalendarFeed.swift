import Combine
import EventKit
import Foundation

/// The next few things on your calendar.
///
/// Calendar access is a real privacy prompt, so it is requested only when the user turns
/// the pane on — never at launch. Without access the pane explains itself rather than
/// silently showing nothing.
@MainActor
final class CalendarFeed: ObservableObject {
    static let shared = CalendarFeed()

    enum Access: Equatable {
        case notRequested
        case denied
        case granted
    }

    struct Item: Identifiable, Equatable {
        let id: String
        let title: String
        let start: Date
        let end: Date
        let isAllDay: Bool
        let calendarColorHex: String?

        var timeDescription: String {
            if isAllDay { return "All day" }
            let formatter = DateFormatter()
            formatter.dateFormat = "HH:mm"
            return formatter.string(from: start)
        }

        var isNow: Bool {
            let now = Date()
            return start <= now && now <= end
        }
    }

    @Published private(set) var access: Access = .notRequested
    @Published private(set) var items: [Item] = []

    private let store = EKEventStore()
    private var timer: Timer?

    private init() {
        refreshAccessState()
    }

    func start() {
        guard access == .granted else { return }
        reload()
        let timer = Timer(timeInterval: 120, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.reload() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        NotificationCenter.default.addObserver(
            self, selector: #selector(storeChanged), name: .EKEventStoreChanged, object: store
        )
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        NotificationCenter.default.removeObserver(self)
    }

    func requestAccess() {
        store.requestFullAccessToEvents { [weak self] granted, _ in
            Task { @MainActor in
                self?.access = granted ? .granted : .denied
                if granted { self?.start() }
            }
        }
    }

    @objc private func storeChanged() {
        Task { @MainActor in reload() }
    }

    private func refreshAccessState() {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess: access = .granted
        case .denied, .restricted: access = .denied
        default: access = .notRequested
        }
    }

    private func reload() {
        guard access == .granted else { return }
        let now = Date()
        guard let end = Calendar.current.date(byAdding: .hour, value: 18, to: now) else { return }
        let predicate = store.predicateForEvents(withStart: now, end: end, calendars: nil)

        items = store.events(matching: predicate)
            .filter { $0.endDate > now }
            .sorted { $0.startDate < $1.startDate }
            .prefix(5)
            .map {
                Item(
                    id: $0.eventIdentifier ?? UUID().uuidString,
                    title: $0.title ?? "Untitled",
                    start: $0.startDate,
                    end: $0.endDate,
                    isAllDay: $0.isAllDay,
                    calendarColorHex: nil
                )
            }
    }
}

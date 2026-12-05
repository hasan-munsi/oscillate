import SwiftUI

/// The panes available in the expanded island.
enum IslandTab: String, CaseIterable, Identifiable {
    case shelf
    case clipboard
    case calendar
    case timer
    case notifications
    case display

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .shelf: return "tray.full"
        case .clipboard: return "doc.on.clipboard"
        case .calendar: return "calendar"
        case .timer: return "timer"
        case .notifications: return "bell"
        case .display: return "sun.max"
        }
    }

    var title: String {
        switch self {
        case .shelf: return "Shelf"
        case .clipboard: return "Clipboard"
        case .calendar: return "Calendar"
        case .timer: return "Timer"
        case .notifications: return "Notifications"
        case .display: return "Display"
        }
    }
}

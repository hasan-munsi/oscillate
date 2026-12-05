import OSLog

extension Logger {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "com.hasanmunsi.oscillate"

    /// Island lifecycle: panels created, screens added or removed.
    static let notch = Logger(subsystem: subsystem, category: "notch")
    /// Expand and collapse transitions.
    static let hover = Logger(subsystem: subsystem, category: "hover")
    /// Now playing: which source is in use, and why.
    static let media = Logger(subsystem: subsystem, category: "media")
    /// Shelf, clipboard and the other panes.
    static let features = Logger(subsystem: subsystem, category: "features")
}

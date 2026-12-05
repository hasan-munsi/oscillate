import AppKit
import Combine
import OSLog

/// Remembers what you have copied, so you can get back to it.
///
/// `NSPasteboard` has no change notification, so the only way to watch it is to poll
/// `changeCount`, which is a cheap integer read. Nothing is written to disk: the history
/// lives in memory and dies with the app, which keeps copied passwords from outliving the
/// session.
@MainActor
final class ClipboardHistory: ObservableObject {
    static let shared = ClipboardHistory()

    struct Entry: Identifiable, Equatable {
        let id = UUID()
        let text: String
        let date: Date
        /// Set when the copy came from an app macOS marks as concealed, such as a password
        /// manager. We skip those entirely rather than displaying them.
        let isConcealed: Bool

        var preview: String {
            let collapsed = text
                .replacingOccurrences(of: "\n", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return collapsed.count > 120 ? String(collapsed.prefix(120)) + "…" : collapsed
        }
    }

    @Published private(set) var entries: [Entry] = []

    private static let limit = 40
    private let pasteboard = NSPasteboard.general
    private var lastChangeCount: Int
    private var timer: Timer?
    /// Set while we write to the pasteboard ourselves, so re-copying doesn't reorder history.
    private var isWritingOurselves = false

    private init() {
        lastChangeCount = pasteboard.changeCount
    }

    func start() {
        let timer = Timer(timeInterval: 0.6, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.poll() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func copy(_ entry: Entry) {
        isWritingOurselves = true
        pasteboard.clearContents()
        pasteboard.setString(entry.text, forType: .string)
        lastChangeCount = pasteboard.changeCount
        isWritingOurselves = false
    }

    func clear() {
        entries.removeAll()
    }

    func remove(_ entry: Entry) {
        entries.removeAll { $0.id == entry.id }
    }

    private func poll() {
        let count = pasteboard.changeCount
        guard count != lastChangeCount else { return }
        lastChangeCount = count
        guard !isWritingOurselves else { return }

        // Password managers mark their payload concealed; honour that and skip it.
        let concealed = pasteboard.types?.contains(.init("org.nspasteboard.ConcealedType")) ?? false
        if concealed {
            Logger.features.info("skipped a concealed clipboard entry")
            return
        }

        guard let text = pasteboard.string(forType: .string),
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }

        // Re-copying something already in the list should move it up, not duplicate it.
        entries.removeAll { $0.text == text }
        entries.insert(Entry(text: text, date: Date(), isConcealed: false), at: 0)
        if entries.count > Self.limit {
            entries.removeLast(entries.count - Self.limit)
        }
    }
}

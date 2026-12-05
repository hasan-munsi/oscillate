import AppKit
import Combine
import Foundation
import OSLog

/// Watches a directory and surfaces what just landed in it.
///
/// Used for Downloads and for screenshots.
///
/// Two hard-won constraints shape this:
///
///  1. **All filesystem work happens off the main thread.** `~/Downloads` and `~/Desktop`
///     are TCC-protected. The first access triggers a consent prompt, and until the user
///     answers, `open()` simply does not return. Doing that synchronously during launch
///     deadlocked the whole app before it finished starting — the island never appeared and
///     no deferred work ever ran.
///  2. **It is opt-in.** Because that first access prompts, enabling this at launch would
///     break the rule that a fresh install asks for nothing. The user turns it on when they
///     want it, at which point the prompt makes sense to them.
@MainActor
final class FolderWatcher: ObservableObject {
    struct Entry: Identifiable, Equatable {
        let id = UUID()
        let url: URL
        let added: Date
        let icon: NSImage
        var name: String { url.lastPathComponent }

        static func == (lhs: Entry, rhs: Entry) -> Bool { lhs.url == rhs.url }
    }

    enum Status: Equatable {
        case off
        /// Waiting on the user to answer the folder-access prompt.
        case awaitingAccess
        case watching
        case denied
    }

    @Published private(set) var recent: [Entry] = []
    @Published private(set) var status: Status = .off

    private let url: URL
    private let limit: Int
    private let matches: @Sendable (URL) -> Bool
    private let io = DispatchQueue(label: "com.hasanmunsi.oscillate.folderwatcher", qos: .utility)
    private var source: DispatchSourceFileSystemObject?
    private var descriptor: CInt = -1
    private var known: Set<URL> = []

    init(url: URL, limit: Int = 8, matches: @escaping @Sendable (URL) -> Bool = { _ in true }) {
        self.url = url
        self.limit = limit
        self.matches = matches
    }

    func start() {
        guard status == .off || status == .denied else { return }
        status = .awaitingAccess

        let url = self.url
        let matches = self.matches
        io.async { [weak self] in
            // This is the call that can block on a TCC prompt. It is deliberately not on
            // the main thread, so a slow or unanswered prompt cannot freeze the UI.
            let contents = Self.contents(of: url)
            let descriptor = open(url.path, O_EVTONLY)

            Task { @MainActor [weak self] in
                guard let self else {
                    if descriptor >= 0 { close(descriptor) }
                    return
                }
                guard descriptor >= 0 else {
                    self.status = .denied
                    Logger.features.info(
                        "no access to \(url.lastPathComponent, privacy: .public); folder watching off"
                    )
                    return
                }
                // Seed with what is already there, so the first change is not a flood.
                self.known = Set(contents)
                self.descriptor = descriptor
                self.installSource(descriptor: descriptor, matches: matches)
                self.status = .watching
            }
        }
    }

    func stop() {
        source?.cancel()
        source = nil
        descriptor = -1
        recent.removeAll()
        status = .off
    }

    private func installSource(descriptor: CInt, matches: @escaping @Sendable (URL) -> Bool) {
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor, eventMask: [.write, .extend, .rename], queue: io
        )
        source.setEventHandler { [weak self] in
            guard let self else { return }
            Task { @MainActor in self.scan() }
        }
        source.setCancelHandler { close(descriptor) }
        self.source = source
        source.resume()
    }

    private func scan() {
        let url = self.url
        let matches = self.matches
        let known = self.known
        io.async { [weak self] in
            let contents = Self.contents(of: url)
            let fresh = contents.filter { !known.contains($0) && matches($0) }
            // Browsers write a placeholder first; ignore it until the real file appears.
            let finished = fresh.filter {
                !["download", "crdownload", "part", "tmp"].contains($0.pathExtension)
            }
            let icons = finished.map { ($0, NSWorkspace.shared.icon(forFile: $0.path)) }

            Task { @MainActor [weak self] in
                guard let self else { return }
                self.known = Set(contents)
                guard !icons.isEmpty else { return }
                for (file, icon) in icons {
                    self.recent.insert(Entry(url: file, added: Date(), icon: icon), at: 0)
                }
                if self.recent.count > self.limit {
                    self.recent.removeLast(self.recent.count - self.limit)
                }
            }
        }
    }

    private nonisolated static func contents(of url: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        )) ?? []
    }

    func reveal(_ entry: Entry) {
        NSWorkspace.shared.activateFileViewerSelecting([entry.url])
    }

    func clear() { recent.removeAll() }
}

/// The two folders the island can watch. Both are off until the user asks for them,
/// because both live behind a macOS folder-access prompt.
@MainActor
enum Watchers {
    static let downloads = FolderWatcher(
        url: FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads")
    )

    /// Screenshots land wherever `com.apple.screencapture location` points, defaulting to
    /// the Desktop, so read the preference rather than assuming.
    static let screenshots: FolderWatcher = {
        let configured = UserDefaults(suiteName: "com.apple.screencapture")?.string(forKey: "location")
        let directory = configured.map { URL(fileURLWithPath: ($0 as NSString).expandingTildeInPath) }
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Desktop")
        return FolderWatcher(url: directory, limit: 6) { url in
            let name = url.lastPathComponent.lowercased()
            return ["png", "jpg", "jpeg", "heic"].contains(url.pathExtension.lowercased())
                && (name.hasPrefix("screenshot") || name.hasPrefix("screen shot") || name.hasPrefix("cleanshot"))
        }
    }()

    static var isEnabled: Bool { UserDefaults.standard.bool(forKey: "folderWatchingEnabled") }

    static func setEnabled(_ enabled: Bool) {
        UserDefaults.standard.set(enabled, forKey: "folderWatchingEnabled")
        if enabled {
            downloads.start()
            screenshots.start()
        } else {
            downloads.stop()
            screenshots.stop()
        }
    }
}

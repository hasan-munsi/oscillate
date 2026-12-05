import AppKit
import Combine
import Foundation
import OSLog
import SQLite3

/// Mirrors recently delivered notifications into the island.
///
/// macOS exposes no API for reading other apps' notifications, so this reads the
/// Notification Center store directly. Two consequences the UI is honest about:
///
///  1. It needs **Full Disk Access** — the heaviest permission this app asks for, and the
///     reason the pane is off by default and explains itself before you enable it.
///  2. The schema is undocumented, so a macOS update can change it. Every read is defensive
///     and a parse failure degrades to "unavailable" rather than crashing or showing junk.
///
/// The database is opened read-only and immutable. Nothing is ever written back, and
/// nothing leaves the machine.
@MainActor
final class NotificationFeed: ObservableObject {
    static let shared = NotificationFeed()

    enum Availability: Equatable {
        case notEnabled
        case needsFullDiskAccess
        case unsupportedStore(String)
        case ready
    }

    struct Item: Identifiable, Equatable {
        let id: Int64
        let appBundleID: String
        let title: String
        let subtitle: String?
        let body: String?
        let date: Date

        var appName: String {
            guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: appBundleID),
                  let bundle = Bundle(url: url),
                  let name = bundle.object(forInfoDictionaryKey: "CFBundleName") as? String
            else { return appBundleID }
            return name
        }

        var icon: NSImage? {
            guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: appBundleID) else {
                return nil
            }
            return NSWorkspace.shared.icon(forFile: url.path)
        }
    }

    @Published private(set) var availability: Availability = .notEnabled
    @Published private(set) var items: [Item] = []

    private var timer: Timer?
    private var highestSeenID: Int64 = 0

    private static let storeURL = FileManager.default
        .homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Group Containers/group.com.apple.usernoted/db2/db")

    private init() {}

    var isEnabled: Bool { UserDefaults.standard.bool(forKey: "notificationsEnabled") }

    func setEnabled(_ enabled: Bool) {
        UserDefaults.standard.set(enabled, forKey: "notificationsEnabled")
        enabled ? start() : stop()
    }

    /// Opens the Full Disk Access pane. There is no API to request it; the user must add
    /// the app by hand, so the least we can do is take them to the right place.
    func openFullDiskAccessSettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_AllFiles")
        if let url { NSWorkspace.shared.open(url) }
    }

    func start() {
        guard isEnabled else {
            availability = .notEnabled
            return
        }
        guard probe() else { return }
        reload()
        // The store has no change notification, and watching the file descriptor misses
        // SQLite WAL writes, so a modest poll is the dependable option.
        let timer = Timer(timeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.reload() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        items.removeAll()
        availability = .notEnabled
    }

    func clear() { items.removeAll() }

    // MARK: - Store access

    private func openStore() -> OpaquePointer? {
        var handle: OpaquePointer?
        // immutable=1 stops SQLite trying to create a -wal alongside a file we may only read.
        let uri = "file:\(Self.storeURL.path)?immutable=1"
        guard sqlite3_open_v2(uri, &handle, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI, nil) == SQLITE_OK else {
            if let handle { sqlite3_close(handle) }
            return nil
        }
        return handle
    }

    @discardableResult
    private func probe() -> Bool {
        guard FileManager.default.fileExists(atPath: Self.storeURL.path) else {
            availability = .unsupportedStore("Notification Center store not found on this system")
            return false
        }
        guard let handle = openStore() else {
            availability = .needsFullDiskAccess
            return false
        }
        defer { sqlite3_close(handle) }

        // Confirm the shape we rely on before trusting it.
        var statement: OpaquePointer?
        let sql = "SELECT rec_id, app_id, data, delivered_date FROM record LIMIT 1"
        guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK else {
            let message = String(cString: sqlite3_errmsg(handle))
            availability = .unsupportedStore("Store layout changed: \(message)")
            Logger.features.warning("notification store schema mismatch: \(message, privacy: .public)")
            return false
        }
        sqlite3_finalize(statement)
        availability = .ready
        return true
    }

    private func reload() {
        guard availability == .ready, let handle = openStore() else { return }
        defer { sqlite3_close(handle) }

        var statement: OpaquePointer?
        let sql = """
            SELECT record.rec_id, app.identifier, record.data, record.delivered_date
            FROM record JOIN app ON app.app_id = record.app_id
            ORDER BY record.rec_id DESC LIMIT 20
            """
        guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK else { return }
        defer { sqlite3_finalize(statement) }

        var found: [Item] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            let recordID = sqlite3_column_int64(statement, 0)
            guard let bundlePointer = sqlite3_column_text(statement, 1) else { continue }
            let bundleID = String(cString: bundlePointer)

            guard let blob = sqlite3_column_blob(statement, 2) else { continue }
            let length = Int(sqlite3_column_bytes(statement, 2))
            let data = Data(bytes: blob, count: length)

            // Apple's epoch, not Unix's.
            let delivered = sqlite3_column_double(statement, 3)
            let date = Date(timeIntervalSinceReferenceDate: delivered)

            guard let parsed = Self.parse(payload: data) else { continue }
            found.append(Item(
                id: recordID,
                appBundleID: bundleID,
                title: parsed.title,
                subtitle: parsed.subtitle,
                body: parsed.body,
                date: date
            ))
        }

        guard !found.isEmpty else { return }
        items = found
        highestSeenID = max(highestSeenID, found.first?.id ?? 0)
    }

    /// The payload is a binary plist whose useful fields live under "req".
    private static func parse(payload: Data) -> (title: String, subtitle: String?, body: String?)? {
        guard let plist = try? PropertyListSerialization.propertyList(
            from: payload, options: [], format: nil
        ) as? [String: Any] else { return nil }

        let request = plist["req"] as? [String: Any] ?? plist
        let title = request["titl"] as? String
        let subtitle = request["subt"] as? String
        let body = request["body"] as? String
        guard let title, !title.isEmpty else {
            // Some notifications carry only a body; still worth showing.
            guard let body, !body.isEmpty else { return nil }
            return (body, nil, nil)
        }
        return (title, subtitle, body)
    }
}

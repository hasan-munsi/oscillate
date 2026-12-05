import AppKit
import Combine
import UniformTypeIdentifiers

/// A place to park files while you move them between apps.
///
/// Files are referenced where they already live rather than copied, so the shelf never
/// duplicates data or fills the disk. Dropping onto the shelf keeps the original in place;
/// dragging off it hands the same URL to the destination.
@MainActor
final class FileShelf: ObservableObject {
    static let shared = FileShelf()

    struct Item: Identifiable, Equatable {
        let id = UUID()
        let url: URL
        let icon: NSImage
        var name: String { url.lastPathComponent }

        static func == (lhs: Item, rhs: Item) -> Bool { lhs.url == rhs.url }
    }

    @Published private(set) var items: [Item] = []

    private init() {}

    @discardableResult
    func add(urls: [URL]) -> Int {
        var added = 0
        for url in urls {
            guard FileManager.default.fileExists(atPath: url.path) else { continue }
            guard !items.contains(where: { $0.url == url }) else { continue }
            let icon = NSWorkspace.shared.icon(forFile: url.path)
            items.append(Item(url: url, icon: icon))
            added += 1
        }
        return added
    }

    func remove(_ item: Item) {
        items.removeAll { $0.id == item.id }
    }

    func clear() {
        items.removeAll()
    }

    /// Hands the whole shelf to the AirDrop sharing service.
    func airDrop(relativeTo view: NSView) {
        guard !items.isEmpty else { return }
        let urls = items.map(\.url)
        guard let service = NSSharingService(named: .sendViaAirDrop) else { return }
        guard service.canPerform(withItems: urls) else { return }
        service.perform(withItems: urls)
    }

    func revealInFinder(_ item: Item) {
        NSWorkspace.shared.activateFileViewerSelecting([item.url])
    }

    /// Drops that arrive as promises (from Mail, Photos, Safari) resolve to real files here.
    func stale() -> [Item] {
        items.filter { !FileManager.default.fileExists(atPath: $0.url.path) }
    }

    func pruneStale() {
        let gone = Set(stale().map(\.id))
        guard !gone.isEmpty else { return }
        items.removeAll { gone.contains($0.id) }
    }
}

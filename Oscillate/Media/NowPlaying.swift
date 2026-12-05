import AppKit

/// What the island knows about whatever is currently making sound.
///
/// Fields are optional because the two sources differ in how much they can see.
/// MediaRemote gives full metadata; the CoreAudio fallback only knows which app is
/// playing. The view renders whatever it gets.
struct NowPlaying: Equatable {
    enum Source: Equatable {
        /// Full metadata from the private MediaRemote framework.
        case mediaRemote
        /// Apple restricts MediaRemote to entitled apps on recent systems. When it returns
        /// nothing we fall back to CoreAudio's process list, which still reveals which app
        /// is producing audio and needs no permission at all.
        case audioProcess
    }

    var source: Source
    var title: String?
    var artist: String?
    var album: String?
    var appName: String?
    var appBundleID: String?
    var artwork: NSImage?
    var duration: TimeInterval?
    var elapsed: TimeInterval?
    var isPlaying: Bool

    /// True when we only know that *something* is playing, not what.
    var isMetadataless: Bool { title == nil || title?.isEmpty == true }

    var displayTitle: String {
        if let title, !title.isEmpty { return title }
        if let appName { return "\(appName) is playing" }
        return "Nothing playing"
    }

    var displaySubtitle: String? {
        if let artist, !artist.isEmpty {
            if let album, !album.isEmpty, album != artist { return "\(artist) — \(album)" }
            return artist
        }
        if title != nil, let appName { return appName }
        return nil
    }

    var progress: Double? {
        guard let duration, duration > 0, let elapsed else { return nil }
        return min(max(elapsed / duration, 0), 1)
    }

    static func == (lhs: NowPlaying, rhs: NowPlaying) -> Bool {
        lhs.source == rhs.source
            && lhs.title == rhs.title
            && lhs.artist == rhs.artist
            && lhs.album == rhs.album
            && lhs.appBundleID == rhs.appBundleID
            && lhs.isPlaying == rhs.isPlaying
            && Int(lhs.elapsed ?? -1) == Int(rhs.elapsed ?? -1)
            && lhs.duration == rhs.duration
    }
}

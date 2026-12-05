import AppKit
import Combine
import OSLog

/// Single source of truth for what is playing, combining both providers.
///
/// MediaRemote is preferred because it has real metadata. If it keeps returning nothing
/// while CoreAudio says audio is flowing, we conclude it is restricted on this system and
/// switch to the fallback — logging the decision once so the behaviour is explainable rather
/// than mysterious.
@MainActor
final class NowPlayingCenter: ObservableObject {
    static let shared = NowPlayingCenter()

    @Published private(set) var current: NowPlaying?
    /// Set once we are confident MediaRemote is giving us nothing on this system.
    @Published private(set) var mediaRemoteBlocked = false

    private var timer: Timer?
    private var consecutiveEmptyWhilePlaying = 0
    /// Audio flowing with no metadata this many polls running means MediaRemote is gated.
    private static let blockedThreshold = 3
    private var hasLoggedSource = false

    private init() {}

    func start() {
        MediaRemoteBridge.registerForNotifications()
        for name in [MediaRemoteBridge.infoDidChange, MediaRemoteBridge.playbackDidChange] {
            NotificationCenter.default.addObserver(
                self, selector: #selector(refreshFromNotification), name: name, object: nil
            )
        }
        // MediaRemote notifications are not guaranteed, and the fallback has none at all,
        // so a slow poll backs them up and keeps the progress bar moving.
        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        refresh()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - Transport

    func togglePlayPause() { command(.togglePlayPause) }
    func nextTrack() { command(.nextTrack) }
    func previousTrack() { command(.previousTrack) }

    private func command(_ command: MediaRemoteBridge.Command) {
        let sent = MediaRemoteBridge.send(command)
        if !sent {
            Logger.media.warning("transport command \(String(describing: command), privacy: .public) was refused")
        }
        // Give the system a moment to apply it, then reflect reality.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            Task { @MainActor in self?.refresh() }
        }
    }

    /// Whether transport buttons should be offered at all.
    var canControlPlayback: Bool { MediaRemoteBridge.isAvailable }

    // MARK: - Refresh

    @objc private func refreshFromNotification() {
        Task { @MainActor in refresh() }
    }

    private func refresh() {
        guard MediaRemoteBridge.isAvailable, !mediaRemoteBlocked else {
            applyFallback()
            return
        }
        MediaRemoteBridge.nowPlayingInfo { [weak self] info in
            Task { @MainActor in self?.apply(mediaRemote: info) }
        }
    }

    private func apply(mediaRemote info: [String: Any]) {
        let title = info[MediaRemoteBridge.InfoKey.title] as? String

        if title == nil || title?.isEmpty == true {
            // Empty could mean "nothing playing" or "Apple blocked us". Only the presence of
            // real audio distinguishes the two.
            if AudioProcessMonitor.current() != nil {
                consecutiveEmptyWhilePlaying += 1
                if consecutiveEmptyWhilePlaying >= Self.blockedThreshold, !mediaRemoteBlocked {
                    mediaRemoteBlocked = true
                    Logger.media.notice(
                        "MediaRemote returned no metadata while audio was playing; using the CoreAudio fallback"
                    )
                }
            } else {
                consecutiveEmptyWhilePlaying = 0
            }
            applyFallback()
            return
        }

        consecutiveEmptyWhilePlaying = 0
        logSourceOnce("MediaRemote")

        var artwork: NSImage?
        if let data = info[MediaRemoteBridge.InfoKey.artworkData] as? Data {
            artwork = NSImage(data: data)
        }
        let rate = info[MediaRemoteBridge.InfoKey.playbackRate] as? Double ?? 0
        let app = AudioProcessMonitor.current()

        current = NowPlaying(
            source: .mediaRemote,
            title: title,
            artist: info[MediaRemoteBridge.InfoKey.artist] as? String,
            album: info[MediaRemoteBridge.InfoKey.album] as? String,
            appName: app?.name,
            appBundleID: app?.bundleID,
            artwork: artwork,
            duration: info[MediaRemoteBridge.InfoKey.duration] as? TimeInterval,
            elapsed: info[MediaRemoteBridge.InfoKey.elapsed] as? TimeInterval,
            isPlaying: rate > 0
        )
    }

    private func applyFallback() {
        guard let playing = AudioProcessMonitor.current() else {
            current = nil
            return
        }
        logSourceOnce("CoreAudio process list")
        current = NowPlaying(
            source: .audioProcess,
            title: nil,
            artist: nil,
            album: nil,
            appName: playing.name ?? playing.bundleID,
            appBundleID: playing.bundleID,
            artwork: playing.icon,
            duration: nil,
            elapsed: nil,
            isPlaying: true
        )
    }

    private func logSourceOnce(_ source: String) {
        guard !hasLoggedSource else { return }
        hasLoggedSource = true
        Logger.media.info("now playing source: \(source, privacy: .public)")
    }
}

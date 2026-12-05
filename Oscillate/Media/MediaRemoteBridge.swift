import AppKit
import OSLog

/// Thin wrapper over the private MediaRemote framework, loaded at runtime.
///
/// This is the only way to read system-wide now-playing metadata — there is no public API.
/// Apple has progressively restricted it, and on recent systems unentitled apps get an empty
/// dictionary rather than an error. Every entry point here is failable so the app can notice
/// that and fall back, instead of showing a permanently blank panel.
///
/// Nothing here touches the network; MediaRemote is a local XPC client.
enum MediaRemoteBridge {
    /// Commands MediaRemote understands. Raw values are the framework's own enum.
    enum Command: UInt32 {
        case play = 0
        case pause = 1
        case togglePlayPause = 2
        case stop = 3
        case nextTrack = 4
        case previousTrack = 5
    }

    private typealias GetNowPlayingInfo = @convention(c) (DispatchQueue, @escaping ([String: Any]) -> Void) -> Void
    private typealias GetIsPlaying = @convention(c) (DispatchQueue, @escaping (Bool) -> Void) -> Void
    private typealias SendCommand = @convention(c) (UInt32, CFDictionary?) -> Bool
    private typealias RegisterNotifications = @convention(c) (DispatchQueue) -> Void

    private static let handle: UnsafeMutableRawPointer? = dlopen(
        "/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_LAZY
    )

    private static func symbol<T>(_ name: String, as type: T.Type) -> T? {
        guard let handle, let pointer = dlsym(handle, name) else { return nil }
        return unsafeBitCast(pointer, to: type)
    }

    /// Whether the framework loaded and exposes what we need. Says nothing about whether
    /// Apple will actually return data — only a real call can tell us that.
    static var isAvailable: Bool {
        handle != nil && symbol("MRMediaRemoteGetNowPlayingInfo", as: GetNowPlayingInfo.self) != nil
    }

    static func nowPlayingInfo(completion: @escaping ([String: Any]) -> Void) {
        guard let getInfo = symbol("MRMediaRemoteGetNowPlayingInfo", as: GetNowPlayingInfo.self) else {
            completion([:]); return
        }
        getInfo(DispatchQueue.main, completion)
    }

    static func isPlaying(completion: @escaping (Bool) -> Void) {
        guard let get = symbol("MRMediaRemoteGetNowPlayingApplicationIsPlaying", as: GetIsPlaying.self) else {
            completion(false); return
        }
        get(DispatchQueue.main, completion)
    }

    @discardableResult
    static func send(_ command: Command) -> Bool {
        guard let send = symbol("MRMediaRemoteSendCommand", as: SendCommand.self) else {
            Logger.media.warning("MRMediaRemoteSendCommand unavailable")
            return false
        }
        return send(command.rawValue, nil)
    }

    /// Asks MediaRemote to post Darwin notifications when playback changes, so we can react
    /// instead of polling hard.
    static func registerForNotifications() {
        symbol("MRMediaRemoteRegisterForNowPlayingNotifications", as: RegisterNotifications.self)?(.main)
    }

    static let infoDidChange = Notification.Name("kMRMediaRemoteNowPlayingInfoDidChangeNotification")
    static let playbackDidChange = Notification.Name(
        "kMRMediaRemoteNowPlayingApplicationPlaybackStateDidChangeNotification"
    )

    enum InfoKey {
        static let title = "kMRMediaRemoteNowPlayingInfoTitle"
        static let artist = "kMRMediaRemoteNowPlayingInfoArtist"
        static let album = "kMRMediaRemoteNowPlayingInfoAlbum"
        static let artworkData = "kMRMediaRemoteNowPlayingInfoArtworkData"
        static let duration = "kMRMediaRemoteNowPlayingInfoDuration"
        static let elapsed = "kMRMediaRemoteNowPlayingInfoElapsedTime"
        static let playbackRate = "kMRMediaRemoteNowPlayingInfoPlaybackRate"
    }
}

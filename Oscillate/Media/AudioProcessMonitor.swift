import AppKit
import CoreAudio

/// Finds which application is currently producing sound, using CoreAudio's process list.
///
/// This is the fallback for when MediaRemote gives us nothing. It cannot see a track title,
/// but it reliably knows that Chrome or Music is playing, which is enough to show an icon
/// and a sensible line of text. It is public API and needs no permission — it reads process
/// metadata, never the audio itself.
enum AudioProcessMonitor {
    /// Processes that produce audio but are never what the user means by "now playing".
    private static let ignoredBundleIDs: Set<String> = [
        "com.apple.CoreSpeech", "com.apple.corespeechd", "com.apple.corespeechd_system",
        "com.apple.accessibility.universalAccessAuthWarn", "com.apple.VoiceOver",
    ]

    struct Playing {
        let bundleID: String?
        let name: String?
        let icon: NSImage?
    }

    static func current() -> Playing? {
        guard #available(macOS 14.0, *) else { return nil }
        let system = AudioObjectID(kAudioObjectSystemObject)
        for process in objectIDs(system, kAudioHardwarePropertyProcessObjectList) {
            guard uint32(process, kAudioProcessPropertyIsRunningOutput) == 1 else { continue }
            let bundleID = string(process, kAudioProcessPropertyBundleID)
            if let bundleID, ignoredBundleIDs.contains(bundleID) { continue }

            let pid = uint32(process, kAudioProcessPropertyPID).map { pid_t(bitPattern: $0) }
            if pid == getpid() { continue }
            let app = pid.flatMap { NSRunningApplication(processIdentifier: $0) }
            // Background daemons without a UI are not "now playing" either.
            if app == nil && bundleID == nil { continue }
            return Playing(bundleID: bundleID, name: app?.localizedName, icon: app?.icon)
        }
        return nil
    }

    // MARK: - CoreAudio plumbing

    private static func address(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal,
                                   mElement: kAudioObjectPropertyElementMain)
    }

    private static func objectIDs(_ object: AudioObjectID,
                                  _ selector: AudioObjectPropertySelector) -> [AudioObjectID] {
        var addr = address(selector)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(object, &addr, 0, nil, &size) == noErr, size > 0 else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        let status = ids.withUnsafeMutableBytes {
            AudioObjectGetPropertyData(object, &addr, 0, nil, &size, $0.baseAddress!)
        }
        return status == noErr ? ids : []
    }

    private static func uint32(_ object: AudioObjectID,
                               _ selector: AudioObjectPropertySelector) -> UInt32? {
        var addr = address(selector)
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        return AudioObjectGetPropertyData(object, &addr, 0, nil, &size, &value) == noErr ? value : nil
    }

    private static func string(_ object: AudioObjectID,
                               _ selector: AudioObjectPropertySelector) -> String? {
        var addr = address(selector)
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(object, &addr, 0, nil, &size, &value) == noErr else { return nil }
        return value?.takeRetainedValue() as String?
    }
}

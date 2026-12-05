import AppKit
import ApplicationServices
import OSLog

/// Types text into whatever app currently has focus.
///
/// Uses `keyboardSetUnicodeString` rather than synthesising individual key codes, so it
/// handles any character without caring about the user's keyboard layout.
///
/// Posting synthetic events requires Accessibility. That is checked up front rather than
/// failing silently, because a dictation feature that quietly types nothing is worse than
/// one that says why.
enum TextTyper {
    static var isPermitted: Bool { AXIsProcessTrusted() }

    /// Opens the Accessibility pane so the user can grant access.
    static func promptForPermission() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    @discardableResult
    static func type(_ text: String) -> Bool {
        guard isPermitted else {
            Logger.features.warning("dictation cannot type: Accessibility not granted")
            return false
        }
        guard !text.isEmpty, let source = CGEventSource(stateID: .combinedSessionState) else {
            return false
        }

        // CGEvent carries a limited unicode payload per event, so long transcripts go in
        // chunks. 16 units is comfortably inside the limit.
        for chunk in Array(text.utf16).chunked(into: 16) {
            guard let down = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: true),
                  let up = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: false)
            else { return false }
            var buffer = chunk
            down.keyboardSetUnicodeString(stringLength: buffer.count, unicodeString: &buffer)
            up.keyboardSetUnicodeString(stringLength: buffer.count, unicodeString: &buffer)
            down.post(tap: .cghidEventTap)
            up.post(tap: .cghidEventTap)
        }
        return true
    }
}

private extension Array {
    func chunked(into size: Int) -> [[Element]] {
        guard size > 0 else { return [self] }
        return stride(from: 0, to: count, by: size).map {
            Array(self[$0..<Swift.min($0 + size, count)])
        }
    }
}

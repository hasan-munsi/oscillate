import AVFoundation
import Combine
import Foundation
import OSLog
import Speech

/// Hold the key, speak, and the words appear wherever your cursor is.
///
/// Recognition is forced on-device (`requiresOnDeviceRecognition`). Apple's recogniser will
/// otherwise send audio to its servers, which would break the promise that this app does not
/// put anything on the network. If the on-device model for the user's locale is missing, the
/// engine reports that instead of quietly falling back to the cloud.
@MainActor
final class DictationEngine: ObservableObject {
    static let shared = DictationEngine()

    enum State: Equatable {
        case idle
        case listening
        case unavailable(String)
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var partialText: String = ""
    @Published private(set) var lastTyped: String = ""

    private let engine = AVAudioEngine()
    private var recognizer: SFSpeechRecognizer?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?

    private init() {}

    var isEnabled: Bool { UserDefaults.standard.bool(forKey: "dictationEnabled") }

    func setEnabled(_ enabled: Bool) {
        UserDefaults.standard.set(enabled, forKey: "dictationEnabled")
        enabled ? attach() : detach()
    }

    func attach() {
        recognizer = SFSpeechRecognizer(locale: Locale.current) ?? SFSpeechRecognizer()
        PushToTalkHotKey.shared.onPress = { [weak self] in self?.beginListening() }
        PushToTalkHotKey.shared.onRelease = { [weak self] in self?.endListening() }
        PushToTalkHotKey.shared.register()
    }

    func detach() {
        PushToTalkHotKey.shared.unregister()
        endListening()
    }

    func requestPermissions(completion: @escaping (Bool) -> Void) {
        SFSpeechRecognizer.requestAuthorization { status in
            guard status == .authorized else {
                Task { @MainActor in
                    self.state = .unavailable("Speech recognition access was declined")
                    completion(false)
                }
                return
            }
            AVCaptureDevice.requestAccess(for: .audio) { granted in
                Task { @MainActor in
                    if !granted { self.state = .unavailable("Microphone access was declined") }
                    completion(granted)
                }
            }
        }
    }

    // MARK: - Listening

    private func beginListening() {
        guard state != .listening else { return }
        guard let recognizer, recognizer.isAvailable else {
            state = .unavailable("Speech recognition is not available for this language")
            return
        }
        guard recognizer.supportsOnDeviceRecognition else {
            // Refusing is the right call: the alternative is shipping audio to Apple's
            // servers from an app that promises to stay offline.
            state = .unavailable("On-device speech model not installed for \(Locale.current.identifier)")
            Logger.features.warning("refusing dictation: on-device recognition unavailable")
            return
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.requiresOnDeviceRecognition = true
        self.request = request
        partialText = ""

        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }

        do {
            engine.prepare()
            try engine.start()
        } catch {
            state = .unavailable("Could not start the microphone: \(error.localizedDescription)")
            return
        }

        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            Task { @MainActor in
                guard let self else { return }
                if let result {
                    self.partialText = result.bestTranscription.formattedString
                }
                if error != nil || (result?.isFinal ?? false) {
                    self.finish()
                }
            }
        }
        state = .listening
    }

    private func endListening() {
        guard state == .listening else { return }
        // Closing the request lets the recogniser emit its final, best transcription;
        // typing the partial would lose the last word or two.
        request?.endAudio()
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
    }

    private func finish() {
        let text = partialText.trimmingCharacters(in: .whitespacesAndNewlines)
        task?.cancel()
        task = nil
        request = nil
        state = .idle
        partialText = ""
        guard !text.isEmpty else { return }
        lastTyped = text
        TextTyper.type(text)
    }
}

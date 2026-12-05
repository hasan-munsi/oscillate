import SwiftUI

struct SettingsView: View {
    @ObservedObject private var dictation = DictationEngine.shared
    @ObservedObject private var notifications = NotificationFeed.shared
    @ObservedObject private var calendar = CalendarFeed.shared
    @State private var dictationEnabled = DictationEngine.shared.isEnabled
    @State private var notificationsEnabled = NotificationFeed.shared.isEnabled
    @State private var folderWatching = Watchers.isEnabled
    @State private var openDelay = NotchManager.openDelay

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    section("Always on", detail: "These need no permission at all.") {
                        bullet("Now playing and media controls")
                        bullet("File shelf with AirDrop")
                        bullet("Clipboard history, held in memory only")
                        bullet("Battery and focus timer")
                        bullet("External display brightness, where the monitor allows it")
                    }

                    section("Calendar",
                            detail: "Shows your next few events in the island's Calendar pane. "
                                  + "Granting it here is more reliable than from the island "
                                  + "itself, because this window can bring the app to the front.") {
                        switch calendar.access {
                        case .granted:
                            Label("Access granted", systemImage: "checkmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(.green)
                        case .denied:
                            HStack(spacing: 8) {
                                warning("Access was declined.")
                                Button("Open Settings") {
                                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") {
                                        NSWorkspace.shared.open(url)
                                    }
                                }
                                .controlSize(.small)
                            }
                        case .notRequested:
                            Button("Allow Calendar Access") { calendar.requestAccess() }
                                .controlSize(.small)
                        }
                    }

                    section("Opening the island",
                            detail: "How long the pointer must rest on the notch before the "
                                  + "island opens. Opening on contact makes it fire while you "
                                  + "reach for the menu bar.") {
                        HStack(spacing: 10) {
                            Slider(value: $openDelay, in: 0.2...1.5, step: 0.1)
                                .controlSize(.small)
                                .onChange(of: openDelay) { _, value in
                                    UserDefaults.standard.set(value, forKey: "islandOpenDelay")
                                }
                            Text(String(format: "%.1fs", openDelay))
                                .font(.system(size: 11).monospacedDigit())
                                .foregroundStyle(.secondary)
                                .frame(width: 34, alignment: .trailing)
                        }
                    }

                    section("Downloads and screenshots",
                            detail: "Shows what just landed in your Downloads folder and the most "
                                  + "recent screenshots. macOS protects both folders, so turning "
                                  + "this on will produce a permission prompt.") {
                        Toggle("Watch Downloads and Desktop", isOn: $folderWatching)
                            .toggleStyle(.switch)
                            .controlSize(.small)
                            .onChange(of: folderWatching) { _, value in
                                Watchers.setEnabled(value)
                            }
                    }

                    section("Dictation",
                            detail: "Hold F5 and speak; your words are typed wherever the cursor is. "
                                  + "Transcription is forced on-device, so nothing is sent to Apple.") {
                        Toggle("Enable dictation", isOn: $dictationEnabled)
                            .toggleStyle(.switch)
                            .controlSize(.small)
                            .onChange(of: dictationEnabled) { _, value in
                                dictation.setEnabled(value)
                                if value {
                                    dictation.requestPermissions { _ in }
                                    if !TextTyper.isPermitted { TextTyper.promptForPermission() }
                                }
                            }
                        if case .unavailable(let reason) = dictation.state {
                            warning(reason)
                        }
                        if dictationEnabled && !TextTyper.isPermitted {
                            warning("Accessibility access is needed before text can be typed.")
                        }
                    }

                    section("Notifications in the island",
                            detail: "macOS has no API for reading other apps' notifications, so this "
                                  + "reads the Notification Center database directly. It is the only "
                                  + "feature here that needs Full Disk Access, and an OS update can "
                                  + "change the format it relies on.") {
                        Toggle("Show notifications", isOn: $notificationsEnabled)
                            .toggleStyle(.switch)
                            .controlSize(.small)
                            .onChange(of: notificationsEnabled) { _, value in
                                notifications.setEnabled(value)
                            }
                        if notifications.availability == .needsFullDiskAccess {
                            warning("Full Disk Access required. Add Oscillate, then restart it.")
                        }
                    }

                    section("Privacy", detail: nil) {
                        bullet("Oscillate makes no network requests of any kind")
                        bullet("Clipboard history never touches the disk")
                        bullet("Dictation audio never leaves this Mac")
                    }
                }
                .padding(20)
            }
        }
        .frame(width: 480, height: 600)
        .onAppear { calendar.refreshAccess() }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "waveform")
                .font(.system(size: 20, weight: .medium))
            VStack(alignment: .leading, spacing: 1) {
                Text("Oscillate").font(.system(size: 16, weight: .semibold))
                Text("v\(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?")")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(.quaternary.opacity(0.3))
    }

    private func section<Content: View>(_ title: String, detail: String?,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 13, weight: .semibold))
            if let detail {
                Text(detail)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            content()
        }
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Text("•").foregroundStyle(.secondary)
            Text(text).font(.system(size: 11)).foregroundStyle(.secondary)
        }
    }

    private func warning(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 5) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 10))
                .foregroundStyle(.orange)
            Text(text).font(.system(size: 10)).foregroundStyle(.secondary)
        }
    }
}

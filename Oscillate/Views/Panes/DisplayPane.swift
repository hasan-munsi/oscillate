import SwiftUI

/// Brightness for external displays over DDC/CI, plus recent downloads and screenshots.
struct DisplayPane: View {
    @State private var displays: [DDCControl.Display] = []
    @State private var levels: [CGDirectDisplayID: Double] = [:]
    @State private var refused: Set<CGDirectDisplayID> = []
    @ObservedObject private var downloads = Watchers.downloads
    @ObservedObject private var screenshots = Watchers.screenshots

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if displays.isEmpty {
                Text(DDCControl.isSupported
                     ? "No external display connected"
                     : "Brightness control is unavailable on this system")
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.4))
            } else {
                ForEach(displays) { display in
                    brightnessRow(display)
                }
            }

            Divider().opacity(0.2)
            recentFiles
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onAppear { displays = DDCControl.externalDisplays() }
    }

    private func brightnessRow(_ display: DDCControl.Display) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Image(systemName: "sun.max")
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.6))
                Text(display.name)
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.7))
                Spacer()
                if refused.contains(display.id) {
                    Text("DDC/CI refused")
                        .font(.system(size: 9))
                        .foregroundStyle(.orange.opacity(0.8))
                }
            }
            Slider(
                value: Binding(
                    get: { levels[display.id] ?? 0.5 },
                    set: { value in
                        levels[display.id] = value
                        // Monitors commonly ignore DDC or have it switched off; say so once
                        // rather than silently doing nothing.
                        if DDCControl.setBrightness(value, on: display.id) {
                            refused.remove(display.id)
                        } else {
                            refused.insert(display.id)
                        }
                    }
                ), in: 0...1
            )
            .controlSize(.mini)
        }
    }

    @ViewBuilder
    private var recentFiles: some View {
        if downloads.status == .off {
            // Reading Downloads or Desktop triggers a macOS folder-access prompt, so it is
            // never done until the user asks for it.
            VStack(alignment: .leading, spacing: 4) {
                Text("Recent downloads and screenshots")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.7))
                Text("macOS will ask permission for your Downloads and Desktop folders.")
                    .font(.system(size: 9))
                    .foregroundStyle(.white.opacity(0.45))
                Button("Turn On") { Watchers.setEnabled(true) }
                    .controlSize(.small)
            }
        } else if downloads.status == .denied && screenshots.status == .denied {
            Text("Folder access was declined. Grant it in Privacy & Security › Files and Folders.")
                .font(.system(size: 9))
                .foregroundStyle(.orange.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
        } else {
            HStack(alignment: .top, spacing: 14) {
                fileColumn("Downloads", symbol: "arrow.down.circle", entries: downloads.recent) {
                    downloads.reveal($0)
                }
                fileColumn("Screenshots", symbol: "camera.viewfinder", entries: screenshots.recent) {
                    screenshots.reveal($0)
                }
            }
        }
    }

    private func fileColumn(_ title: String, symbol: String,
                            entries: [FolderWatcher.Entry],
                            reveal: @escaping (FolderWatcher.Entry) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Image(systemName: symbol).font(.system(size: 9))
                Text(title).font(.system(size: 10, weight: .medium))
            }
            .foregroundStyle(.white.opacity(0.6))

            if entries.isEmpty {
                Text("Nothing recent")
                    .font(.system(size: 9))
                    .foregroundStyle(.white.opacity(0.3))
            } else {
                ForEach(entries.prefix(3)) { entry in
                    Button { reveal(entry) } label: {
                        HStack(spacing: 4) {
                            Image(nsImage: entry.icon).resizable().frame(width: 13, height: 13)
                            Text(entry.name)
                                .font(.system(size: 9))
                                .foregroundStyle(.white.opacity(0.7))
                                .lineLimit(1)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    // Downloads and screenshots are draggable straight onto the shelf.
                    .draggable(entry.url)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

import SwiftUI

/// The media pane: artwork, what's playing, and transport.
///
/// Renders whatever the center could find. With MediaRemote available that is title,
/// artist and a scrubber; without it, the app icon and a single line naming the app.
struct NowPlayingView: View {
    @ObservedObject var center = NowPlayingCenter.shared

    var body: some View {
        if let playing = center.current {
            content(playing)
        } else {
            idle
        }
    }

    private var idle: some View {
        HStack(spacing: 10) {
            Image(systemName: "music.note")
                .font(.system(size: 13))
                .foregroundStyle(.white.opacity(0.35))
            Text("Nothing playing")
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.45))
            Spacer()
        }
        .frame(height: 36)
    }

    private func content(_ playing: NowPlaying) -> some View {
        HStack(spacing: 9) {
            artwork(playing)

            VStack(alignment: .leading, spacing: 1) {
                Text(playing.displayTitle)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)

                if let subtitle = playing.displaySubtitle {
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.6))
                        .lineLimit(1)
                }

                if let progress = playing.progress {
                    ProgressView(value: progress)
                        .progressViewStyle(.linear)
                        .tint(.white.opacity(0.8))
                        .frame(height: 2)
                        .padding(.top, 2)
                }
            }

            Spacer(minLength: 4)

            if center.canControlPlayback {
                transport(playing)
            }
        }
        .frame(height: 36)
    }

    private func artwork(_ playing: NowPlaying) -> some View {
        Group {
            if let image = playing.artwork {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                ZStack {
                    Color.white.opacity(0.08)
                    Image(systemName: "waveform")
                        .font(.system(size: 16))
                        .foregroundStyle(.white.opacity(0.5))
                }
            }
        }
        .frame(width: 32, height: 32)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
    }

    private func transport(_ playing: NowPlaying) -> some View {
        HStack(spacing: 10) {
            button("backward.fill", label: "Previous track") { center.previousTrack() }
            button(playing.isPlaying ? "pause.fill" : "play.fill",
                   label: playing.isPlaying ? "Pause" : "Play",
                   size: 14) { center.togglePlayPause() }
            button("forward.fill", label: "Next track") { center.nextTrack() }
        }
        .padding(.trailing, 2)
    }

    private func button(_ symbol: String, label: String, size: CGFloat = 13,
                        action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size, weight: .medium))
                .foregroundStyle(.white.opacity(0.85))
                .frame(width: 20, height: 20)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
    }
}

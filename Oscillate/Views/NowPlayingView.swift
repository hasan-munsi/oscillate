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
                .font(.system(size: 15))
                .foregroundStyle(.white.opacity(0.35))
            Text("Nothing playing")
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.45))
            Spacer()
        }
        .frame(height: 56)
    }

    private func content(_ playing: NowPlaying) -> some View {
        HStack(spacing: 12) {
            artwork(playing)

            VStack(alignment: .leading, spacing: 3) {
                Text(playing.displayTitle)
                    .font(.system(size: 13, weight: .semibold))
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
                        .frame(height: 3)
                        .padding(.top, 3)
                } else if playing.isMetadataless {
                    Text("Track details aren't available from this app")
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.35))
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 4)

            if center.canControlPlayback {
                transport(playing)
            }
        }
        .frame(height: 56)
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
        .frame(width: 48, height: 48)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func transport(_ playing: NowPlaying) -> some View {
        HStack(spacing: 14) {
            button("backward.fill", label: "Previous track") { center.previousTrack() }
            button(playing.isPlaying ? "pause.fill" : "play.fill",
                   label: playing.isPlaying ? "Pause" : "Play",
                   size: 16) { center.togglePlayPause() }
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
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
    }
}

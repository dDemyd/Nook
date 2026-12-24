import NookCore
import SwiftUI

// MARK: - Сбоку от чёлки

struct NowPlayingCompactView: View {
    let side: CompactSide
    let module: NowPlayingModule

    var body: some View {
        switch side {
        case .left:
            ArtworkView(image: module.artwork, size: 20, cornerRadius: 5)
        case .right:
            EqualizerView(isAnimating: module.playback?.isPlaying == true)
                .frame(width: EqualizerNSView.size.width, height: EqualizerNSView.size.height)
        }
    }
}

private struct ArtworkView: View {
    let image: CGImage?
    let size: CGFloat
    let cornerRadius: CGFloat

    var body: some View {
        Group {
            if let image {
                Image(decorative: image, scale: 2)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                Image(systemName: "music.note")
                    .font(.system(size: size * 0.45, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.6))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.white.opacity(0.12))
            }
        }
        .frame(width: size, height: size)
        .clipShape(.rect(cornerRadius: cornerRadius))
    }
}

// MARK: - Раскрытый островок

struct NowPlayingFullView: View {
    let module: NowPlayingModule

    var body: some View {
        if let playback = module.playback {
            VStack(spacing: 8) {
                HStack(spacing: 12) {
                    ArtworkView(image: module.artwork, size: 64, cornerRadius: 10)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(playback.title)
                            .font(.system(size: 13, weight: .semibold))
                        Text(playback.artist)
                            .font(.system(size: 12))
                            .foregroundStyle(.white.opacity(0.6))
                        Spacer(minLength: 0)
                        controls(for: playback)
                    }
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(height: 64)
                if let duration = playback.duration {
                    ProgressRow(playback: playback, duration: duration)
                }
            }
            .foregroundStyle(.white)
            .buttonStyle(.plain)
        } else {
            VStack(spacing: 6) {
                Image(systemName: "music.note").font(.title2)
                Text("Ничего не играет").font(.callout)
            }
            .foregroundStyle(.white.opacity(0.5))
        }
    }

    private func controls(for playback: Playback) -> some View {
        HStack(spacing: 10) {
            button("backward.fill", "Предыдущий трек", .previous, isEnabled: playback.canSkipBack)
            button(
                playback.isPlaying ? "pause.fill" : "play.fill",
                playback.isPlaying ? "Пауза" : "Продолжить",
                .togglePlayPause
            )
            button("forward.fill", "Следующий трек", .next, isEnabled: playback.canSkipForward)
        }
    }

    private func button(
        _ symbol: String, _ label: String, _ command: PlaybackCommand, isEnabled: Bool = true
    ) -> some View {
        RoundButton(symbol: symbol, label: label, size: 28) { module.send(command) }
            .disabled(!isEnabled)
            .opacity(isEnabled ? 1 : 0.4)
    }
}

private struct ProgressRow: View {
    let playback: Playback
    let duration: TimeInterval

    var body: some View {
        SecondsTimeline(alignedTo: playback.startedAt) { now in
            let elapsed = playback.elapsed(at: now)
            HStack(spacing: 8) {
                Text(ClockText.stopwatch(elapsed))
                Capsule()
                    .fill(.white.opacity(0.2))
                    .overlay(alignment: .leading) {
                        GeometryReader { bar in
                            Capsule().fill(.white).frame(width: bar.size.width * elapsed / duration)
                        }
                    }
                    .clipShape(.capsule)
                    .frame(height: 4)
                Text(ClockText.stopwatch(duration))
            }
            .font(.system(size: 10, weight: .medium))
            .monospacedDigit()
            .foregroundStyle(.white.opacity(0.6))
        }
    }
}

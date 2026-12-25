import NookCore
import SwiftUI

// MARK: - Сбоку от чёлки

struct NowPlayingCompactView: View {
    let side: CompactSide
    let module: NowPlayingModule

    var body: some View {
        switch side {
        case .left:
            FlippingArtwork(cover: module.cover, size: 18, cornerRadius: 5)
        case .right:
            EqualizerView(isAnimating: module.playback?.isPlaying == true, color: module.cover.tint ?? .white)
                .frame(width: EqualizerNSView.size.width, height: EqualizerNSView.size.height)
        }
    }
}

/// С новым треком обложка переворачивается, и на обороте уже новая.
private struct FlippingArtwork: View {
    let cover: Cover
    let size: CGFloat
    let cornerRadius: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        FlipView(
            front: ArtworkView(image: cover.previousImage, size: size, cornerRadius: cornerRadius),
            back: ArtworkView(image: cover.image, size: size, cornerRadius: cornerRadius),
            target: Double(cover.flips),
            progress: Double(cover.flips)
        )
        .animation(reduceMotion ? nil : .smooth(duration: 0.6), value: cover.flips)
    }
}

/// Анимируется только `progress`, а `target` меняется сразу: разница между ними
/// показывает, сколько оборотов осталось.
private struct FlipView<Side: View>: View, @preconcurrency Animatable {
    let front: Side
    let back: Side
    let target: Double
    var progress: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let remaining = max(0, target - progress)
        let turn = remaining.truncatingRemainder(dividingBy: 1)
        // На ребре, когда стороны не видно, меняем обложку и начинаем с другого края.
        let angle = turn > 0.5 ? (1 - turn) * 180 : -turn * 180
        Group {
            if remaining > 0.5 { front } else { back }
        }
        .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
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
        // Без каймы чёрная обложка сливается с островком.
        .overlay {
            RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(.white.opacity(0.24), lineWidth: 0.5)
        }
    }
}

// MARK: - Раскрытый островок

struct NowPlayingFullView: View {
    let module: NowPlayingModule

    var body: some View {
        if let playback = module.playback {
            VStack(spacing: 9) {
                ViewThatFits(in: .horizontal) {
                    wideHeader(for: playback)
                    narrowHeader(for: playback)
                }
                if let duration = playback.duration {
                    ProgressRow(playback: playback, duration: duration) { module.send(.seek(to: $0)) }
                        // С новым треком начатое перетаскивание теряет смысл.
                        .id(playback.title)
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

    private func wideHeader(for playback: Playback) -> some View {
        HStack(spacing: 11) {
            FlippingArtwork(cover: module.cover, size: 56, cornerRadius: 9)
            VStack(alignment: .leading, spacing: 2) {
                title(of: playback)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                artist(of: playback)
            }
            .frame(minWidth: 110, idealWidth: 110, maxWidth: .infinity, alignment: .leading)
            controls(for: playback)
        }
    }

    /// Когда рядом крупный блок заряда, кнопки помещаются только под названием.
    private func narrowHeader(for playback: Playback) -> some View {
        HStack(spacing: 11) {
            FlippingArtwork(cover: module.cover, size: 62, cornerRadius: 10)
            VStack(alignment: .leading, spacing: 1) {
                title(of: playback).lineLimit(1)
                artist(of: playback)
                Spacer(minLength: 0)
                controls(for: playback)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(height: 62)
    }

    private func title(of playback: Playback) -> some View {
        Text(playback.title).font(.system(size: 13, weight: .semibold))
    }

    private func artist(of playback: Playback) -> some View {
        Text(playback.artist)
            .font(.system(size: 12))
            .foregroundStyle(.white.opacity(0.6))
            .lineLimit(1)
    }

    private func controls(for playback: Playback) -> some View {
        HStack(spacing: 7) {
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
    private static let accessibilityStep: TimeInterval = 10

    let playback: Playback
    let duration: TimeInterval
    let onSeek: (TimeInterval) -> Void

    /// Куда тянут полоску; трек перематывается, когда её отпустят.
    @State private var draggedTo: TimeInterval?

    var body: some View {
        SecondsTimeline(alignedTo: playback.startedAt) { now in
            let elapsed = draggedTo ?? playback.elapsed(at: now)
            HStack(spacing: 8) {
                // Место под самое длинное время, чтобы полоска не меняла ширину под курсором.
                Text(ClockText.stopwatch(duration))
                    .hidden()
                    .overlay(alignment: .trailing) { Text(ClockText.stopwatch(elapsed)).fixedSize() }
                SeekBar(
                    fraction: elapsed / duration,
                    onDrag: { draggedTo = $0 * duration },
                    onRelease: {
                        onSeek($0 * duration)
                        draggedTo = nil
                    }
                )
                .allowsHitTesting(playback.canSeek)
                Text(ClockText.stopwatch(duration))
            }
            .font(.system(size: 10, weight: .medium))
            .monospacedDigit()
            .foregroundStyle(.white.opacity(0.6))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Позиция в треке")
            .accessibilityValue("\(ClockText.stopwatch(elapsed)) из \(ClockText.stopwatch(duration))")
            .accessibilityAdjustableAction { direction in
                guard playback.canSeek else { return }
                let step = direction == .increment ? Self.accessibilityStep : -Self.accessibilityStep
                onSeek(min(max(0, playback.elapsed(at: .now) + step), duration))
            }
        }
    }
}

private struct SeekBar: View {
    private static let height: CGFloat = 4
    private static let activeHeight: CGFloat = 7
    /// Полоска тонкая, поэтому нажимать можно и чуть выше или ниже неё.
    private static let hitHeight: CGFloat = 20

    let fraction: Double
    let onDrag: (Double) -> Void
    let onRelease: (Double) -> Void

    @State private var isHovered = false
    @GestureState private var isDragging = false

    var body: some View {
        GeometryReader { bar in
            Capsule()
                .fill(.white.opacity(0.2))
                .overlay(alignment: .leading) {
                    Rectangle().fill(.white).frame(width: bar.size.width * fraction)
                }
                .clipShape(.capsule)
                .frame(height: isHovered || isDragging ? Self.activeHeight : Self.height)
                .frame(maxHeight: .infinity)
                .contentShape(.rect)
                .onHover { isHovered = $0 }
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .updating($isDragging) { _, isDragging, _ in isDragging = true }
                        .onChanged { onDrag(Self.fraction(at: $0.location.x, of: bar.size.width)) }
                        .onEnded { onRelease(Self.fraction(at: $0.location.x, of: bar.size.width)) }
                )
        }
        .frame(height: Self.hitHeight)
        // Лишняя высота нужна только для нажатий, на раскладку она не влияет.
        .padding(.vertical, (Self.height - Self.hitHeight) / 2)
        .animation(.smooth(duration: 0.15), value: isHovered || isDragging)
    }

    private static func fraction(at x: CGFloat, of width: CGFloat) -> Double {
        width > 0 ? min(max(0, x / width), 1) : 0
    }
}

import NookCore
import SwiftUI

struct SystemIndicatorCompactView: View {
    let side: CompactSide
    let indicator: SystemIndicator?

    var body: some View {
        if let indicator {
            Group {
                switch side {
                case .left: Image(systemName: indicator.symbol).font(.system(size: 13, weight: .semibold))
                case .right: level(of: indicator)
                }
            }
            .foregroundStyle(.white)
        }
    }

    @ViewBuilder
    private func level(of indicator: SystemIndicator) -> some View {
        if let level = indicator.level {
            Capsule()
                .fill(.white.opacity(0.25))
                .overlay(alignment: .leading) {
                    Rectangle()
                        .frame(width: LevelBar.width * level)
                        .animation(.smooth(duration: 0.15), value: level)
                }
                .clipShape(.capsule)
                .frame(width: LevelBar.width, height: LevelBar.height)
        } else {
            Image(systemName: "checkmark").font(.system(size: 11, weight: .bold))
        }
    }
}

private enum LevelBar {
    static let width: CGFloat = 26
    static let height: CGFloat = 5
}

private extension SystemIndicator {
    /// `nil`, если показать нечего: громкостью управляет само устройство.
    var level: Double? {
        switch self {
        case .volume(let output), .output(let output):
            output.isMuted ? 0 : output.volume.map { min(max($0, 0), 1) }
        case .brightness(let level):
            min(max(level, 0), 1)
        }
    }

    var symbol: String {
        switch self {
        case .brightness(let level):
            return level < 0.5 ? "sun.min.fill" : "sun.max.fill"
        case .output(let output):
            return switch output.kind {
            case .speakers: "laptopcomputer"
            case .headphones: "headphones"
            case .other: "hifispeaker.fill"
            }
        case .volume:
            guard let level, level > 0 else { return "speaker.slash.fill" }
            return switch level {
            case ..<0.34: "speaker.wave.1.fill"
            case ..<0.67: "speaker.wave.2.fill"
            default: "speaker.wave.3.fill"
            }
        }
    }
}

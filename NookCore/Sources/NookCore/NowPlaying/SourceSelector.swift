import Foundation

/// Выбирает, какой из плееров показать: играющий важнее стоящего на паузе,
/// а при равенстве важнее тот, где последним что-то изменилось.
struct SourceSelector {
    private struct Mark {
        let title: String
        let isPlaying: Bool
        let changedAt: Date
    }

    private var marks: [String: Mark] = [:]

    mutating func select(from playbacks: [Playback], at now: Date) -> Playback? {
        marks = Dictionary(uniqueKeysWithValues: playbacks.map { playback in
            let old = marks[playback.playerID]
            let isSame = old?.title == playback.title && old?.isPlaying == playback.isPlaying
            let changedAt = isSame ? old?.changedAt ?? now : now
            return (playback.playerID, Mark(
                title: playback.title, isPlaying: playback.isPlaying, changedAt: changedAt
            ))
        })
        return playbacks.max { priority(of: $0) < priority(of: $1) }
    }

    private func priority(of playback: Playback) -> (Int, Date) {
        (playback.isPlaying ? 1 : 0, marks[playback.playerID]?.changedAt ?? .distantPast)
    }
}

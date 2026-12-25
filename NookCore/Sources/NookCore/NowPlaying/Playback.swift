import Foundation

/// Что и как сейчас играет в одном плеере.
public struct Playback: Equatable, Sendable {
    public var playerID: String
    public var title: String
    public var artist: String
    public var artwork: Data?
    public var isPlaying: Bool
    /// `nil` у прямых эфиров.
    public var duration: TimeInterval?
    public var canSkipForward: Bool
    public var canSkipBack: Bool
    public var canSeek: Bool
    // Плеер сообщает позицию только при изменениях, между ними её считаем сами.
    private var measurement: Measurement
    private let reported: Measurement
    private let rate: Double

    private struct Measurement: Equatable {
        var elapsed: TimeInterval
        var date: Date
    }

    public init(
        playerID: String, title: String, artist: String = "", artwork: Data? = nil, isPlaying: Bool,
        duration: TimeInterval? = nil, elapsed: TimeInterval = 0, measuredAt: Date, rate: Double = 1,
        canSkipForward: Bool = true, canSkipBack: Bool = true, canSeek: Bool = true
    ) {
        self.playerID = playerID
        self.title = title
        self.artist = artist
        self.artwork = artwork
        self.isPlaying = isPlaying
        self.duration = duration.flatMap(Self.validDuration)
        self.canSkipForward = canSkipForward
        self.canSkipBack = canSkipBack
        self.canSeek = canSeek
        reported = Measurement(elapsed: elapsed, date: measuredAt)
        measurement = reported
        self.rate = rate
    }

    public func elapsed(at now: Date) -> TimeInterval {
        let sinceMeasured = isPlaying ? now.timeIntervalSince(measurement.date) * rate : 0
        return min(max(0, measurement.elapsed + sinceMeasured), duration ?? .greatestFiniteMagnitude)
    }

    /// Момент, когда позиция была бы нулевой: от него отсчитываются целые секунды.
    public var startedAt: Date { measurement.date.addingTimeInterval(-measurement.elapsed) }

    /// Состояние сразу после перемотки, пока плеер её не подтвердил.
    func sought(to position: TimeInterval, at now: Date) -> Playback {
        var result = self
        result.measurement = Measurement(elapsed: position, date: now)
        return result
    }

    /// О паузе плеер часто сообщает раньше, чем о новой позиции. Пока измерение прежнее,
    /// продолжаем с той позиции, что уже на экране, иначе она на миг прыгнула бы назад.
    func continuing(_ previous: Playback?, at now: Date) -> Playback {
        guard let previous, previous.playerID == playerID, previous.title == title,
              previous.reported == reported else { return self }
        var result = self
        result.measurement = Measurement(elapsed: previous.elapsed(at: now), date: now)
        return result
    }

    /// Сайты могут прислать что угодно, вплоть до бесконечности у прямого эфира.
    private static func validDuration(_ value: TimeInterval) -> TimeInterval? {
        value > 0 && value < 100 * 3600 ? value : nil
    }
}

public enum PlaybackCommand: Sendable {
    case togglePlayPause
    case next
    case previous
    case seek(to: TimeInterval)
}

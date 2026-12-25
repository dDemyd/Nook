import Foundation

/// Собирает строки из кусков, которые приходят из канала: строка с обложкой
/// занимает сотни килобайт и приходит по частям.
public struct LineBuffer: Sendable {
    private var rest = Data()

    public init() {}

    /// Возвращает строки, которые завершились с этим куском.
    public mutating func append(_ chunk: Data) -> [Data] {
        guard let end = chunk.lastIndex(of: UInt8(ascii: "\n")) else {
            rest.append(chunk)
            return []
        }
        let complete = rest + chunk[..<end]
        rest = Data(chunk[chunk.index(after: end)...])
        return complete.split(separator: UInt8(ascii: "\n"))
    }
}

/// Строка из `mediaremote-adapter stream --no-diff --micros`: полное состояние системы.
public struct AdapterUpdate: Equatable, Sendable {
    /// `nil`, если ничего не играет.
    public let playback: Playback?

    /// `nil`, если строка не описывает состояние.
    public init?(line: Data, receivedAt: Date) {
        guard let message = try? JSONDecoder().decode(Message.self, from: line), message.type == "data" else {
            return nil
        }
        playback = message.payload.playback(receivedAt: receivedAt)
    }

    private struct Message: Decodable {
        let type: String
        let payload: Payload
    }

    private struct Payload: Decodable {
        struct Command: Decodable {
            let id: Int
            let enabled: Bool?
        }

        let bundleIdentifier: String?
        let title: String?
        let artist: String?
        let artworkData: Data?
        let playing: Bool?
        let playbackRate: Double?
        let durationMicros: Double?
        let elapsedTimeMicros: Double?
        let timestampEpochMicros: Double?
        let supportedCommands: [Command]?

        func playback(receivedAt: Date) -> Playback? {
            guard let title, !title.isEmpty else { return nil }
            return Playback(
                playerID: bundleIdentifier ?? "",
                title: title,
                artist: artist ?? "",
                artwork: artworkData.flatMap { $0.isEmpty ? nil : $0 },
                isPlaying: playing ?? false,
                duration: durationMicros.map { $0 / 1_000_000 },
                elapsed: (elapsedTimeMicros ?? 0) / 1_000_000,
                measuredAt: timestampEpochMicros.map { Date(timeIntervalSince1970: $0 / 1_000_000) } ?? receivedAt,
                rate: playbackRate ?? 1,
                canSkipForward: allows(.next),
                canSkipBack: allows(.previous),
                canSeek: allows(.seek(to: 0))
            )
        }

        /// Если плеер не сообщил список команд, кнопку не отключаем.
        private func allows(_ command: PlaybackCommand) -> Bool {
            guard let supportedCommands else { return true }
            return supportedCommands.contains { $0.id == command.mediaRemoteID && $0.enabled != false }
        }
    }
}

public extension PlaybackCommand {
    /// Номер команды в MediaRemote.
    var mediaRemoteID: Int {
        switch self {
        case .togglePlayPause: 2
        case .next: 4
        case .previous: 5
        case .seek: 24
        }
    }
}

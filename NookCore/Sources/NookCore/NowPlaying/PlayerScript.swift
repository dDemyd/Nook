import Foundation

/// Плееры, которыми можно управлять через AppleScript.
public enum ScriptablePlayer: String, CaseIterable, Sendable {
    case music = "com.apple.Music"
    case spotify = "com.spotify.client"

    /// Системное уведомление, которое плеер рассылает при смене трека и паузе.
    public var changeNotification: String {
        switch self {
        case .music: "com.apple.Music.playerInfo"
        case .spotify: "com.spotify.client.PlaybackStateChanged"
        }
    }

    /// Состояние одной строкой. Числа отдаём целыми миллисекундами:
    /// дробные AppleScript пишет с запятой или точкой, смотря по языку системы.
    public var stateScript: String {
        // Music отдаёт длительность в секундах, Spotify сразу в миллисекундах.
        let duration = self == .music ? "(duration of t) * 1000" : "duration of t"
        let artwork = self == .music ? "\"\"" : "artwork url of t"
        return """
        tell application id "\(rawValue)"
            if player state is stopped then return ""
            set sep to character id 31
            set t to current track
            set d to 0
            try
                set d to round (\(duration))
            end try
            set p to 0
            try
                set p to round (player position * 1000)
            end try
            set isPlaying to player state is playing
            return (isPlaying as text) & sep & (name of t) & sep & (artist of t) & sep & d & sep & p & sep & \(artwork)
        end tell
        """
    }

    public func commandScript(_ command: PlaybackCommand) -> String {
        let verb = switch command {
        case .togglePlayPause: "playpause"
        case .next: "next track"
        case .previous: "previous track"
        case .seek(let position): "set player position to \(Int(position))"
        }
        return "tell application id \"\(rawValue)\" to \(verb)"
    }

    /// Обложку Music отдаёт только данными, `osascript` печатает их как `«data tdta…»`.
    public static let musicArtworkScript =
        "tell application id \"com.apple.Music\" to get raw data of artwork 1 of current track"
}

public enum PlayerReply {
    /// Разбирает ответ `ScriptablePlayer.stateScript`.
    public static func playback(
        from reply: String, player: ScriptablePlayer, at now: Date
    ) -> (playback: Playback, artworkURL: URL?)? {
        let fields = reply.trimmingCharacters(in: .newlines).components(separatedBy: "\u{1F}")
        guard fields.count == 6, !fields[1].isEmpty else { return nil }
        let playback = Playback(
            playerID: player.rawValue,
            title: fields[1],
            artist: fields[2],
            isPlaying: fields[0] == "true",
            duration: Double(fields[3]).map { $0 / 1000 },
            elapsed: (Double(fields[4]) ?? 0) / 1000,
            measuredAt: now
        )
        return (playback, URL(string: fields[5]))
    }

    /// Разбирает ответ `ScriptablePlayer.musicArtworkScript`: четыре буквы типа, затем байты.
    public static func artwork(from reply: String) -> Data? {
        guard let start = reply.range(of: "«data "), let end = reply.range(of: "»") else { return nil }
        let digits = Array(reply[start.upperBound..<end.lowerBound].dropFirst(4).utf8)
        guard !digits.isEmpty, digits.count.isMultiple(of: 2) else { return nil }
        var data = Data(capacity: digits.count / 2)
        for index in stride(from: 0, to: digits.count, by: 2) {
            guard let high = hexValue(digits[index]), let low = hexValue(digits[index + 1]) else { return nil }
            data.append(high << 4 | low)
        }
        return data
    }

    private static func hexValue(_ digit: UInt8) -> UInt8? {
        Character(UnicodeScalar(digit)).hexDigitValue.map(UInt8.init)
    }
}

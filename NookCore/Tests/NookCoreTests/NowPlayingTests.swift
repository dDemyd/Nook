import Foundation
import Testing
@testable import NookCore

private let start = Date(timeIntervalSince1970: 1_000_000)
private func after(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }

private func track(_ player: String, _ title: String = "A", playing: Bool = true) -> Playback {
    Playback(playerID: player, title: title, isPlaying: playing, measuredAt: start)
}

struct PlaybackTests {
    @Test func positionFollowsClockWhilePlaying() {
        #expect(measured(10).elapsed(at: after(5)) == 15)
        #expect(measured(10).elapsed(at: after(500)) == 100)
        #expect(measured(10, rate: 2).elapsed(at: after(5)) == 20)
        #expect(measured(10, playing: false).elapsed(at: after(5)) == 10)
    }

    @Test func pauseReportedBeforeNewPositionDoesNotJumpBack() {
        let playing = measured(0)
        let paused = measured(0, playing: false).continuing(playing, at: after(30))
        #expect(paused.elapsed(at: after(40)) == 30)
        let resumed = measured(0).continuing(paused, at: after(50))
        #expect(resumed.elapsed(at: after(51)) == 31)
        // Новое измерение точнее нашего расчёта.
        #expect(measured(29, playing: false).continuing(playing, at: after(30)).elapsed(at: after(40)) == 29)
    }

    @Test func seekHoldsUntilPlayerReportsNewPosition() {
        let sought = measured(10).sought(to: 70, at: after(5))
        #expect(sought.elapsed(at: after(6)) == 71)
        // Плеер ещё не знает о перемотке и повторяет старое измерение.
        #expect(measured(10).continuing(sought, at: after(6)).elapsed(at: after(7)) == 72)
        #expect(measured(65).continuing(sought, at: after(6)).elapsed(at: after(7)) == 72)
    }

    private func measured(_ elapsed: TimeInterval, playing: Bool = true, rate: Double = 1) -> Playback {
        Playback(
            playerID: "p", title: "A", isPlaying: playing, duration: 100,
            elapsed: elapsed, measuredAt: start, rate: rate
        )
    }

    @Test(arguments: [0, -1, .infinity, .nan, 1e300])
    func strangeDurationMeansLiveStream(duration: Double) {
        let playback = Playback(playerID: "p", title: "A", isPlaying: true, duration: duration, measuredAt: start)
        #expect(playback.duration == nil)
    }
}

struct SourceSelectorTests {
    @Test func playingBeatsPaused() {
        var selector = SourceSelector()
        _ = selector.select(from: [track("music")], at: start)
        let chosen = selector.select(from: [track("music"), track("spotify", playing: false)], at: after(1))
        #expect(chosen?.playerID == "music")
    }

    @Test func lastChangedWinsAmongEqual() {
        var selector = SourceSelector()
        _ = selector.select(from: [track("music")], at: start)
        #expect(selector.select(from: [track("music"), track("spotify")], at: after(1))?.playerID == "spotify")
        #expect(selector.select(from: [track("music", "B"), track("spotify")], at: after(2))?.playerID == "music")
        // Без изменений выбор не прыгает.
        #expect(selector.select(from: [track("spotify"), track("music", "B")], at: after(3))?.playerID == "music")
    }

    @Test func nothingToSelect() {
        var selector = SourceSelector()
        #expect(selector.select(from: [], at: start) == nil)
    }
}

@MainActor
struct NowPlayingCenterTests {
    private final class FakeProvider: NowPlayingProvider {
        var onUpdate: (([Playback]) -> Void)?
        var onFailure: (() -> Void)?
        var sent: [String] = []

        func start(onUpdate: @escaping ([Playback]) -> Void, onFailure: @escaping () -> Void) {
            self.onUpdate = onUpdate
            self.onFailure = onFailure
        }

        func stop() { onUpdate = nil }
        func send(_ command: PlaybackCommand, to playerID: String) { sent.append(playerID) }
    }

    private let primary = FakeProvider()
    private let fallback = FakeProvider()

    @Test func fallbackStaysOffWhilePrimaryWorks() {
        let center = NowPlayingCenter(primary: primary, fallback: fallback)
        center.start()
        primary.onUpdate?([track("chrome")])
        center.send(.next)
        #expect(center.playback?.playerID == "chrome")
        #expect(primary.sent == ["chrome"])
        #expect(fallback.onUpdate == nil)
    }

    @Test func seekIsShownAtOnce() {
        let center = NowPlayingCenter(primary: primary, fallback: fallback)
        center.start()
        primary.onUpdate?([track("chrome", playing: false)])
        var changes = 0
        center.onChange = { changes += 1 }
        center.send(.seek(to: 42))
        #expect(center.playback?.elapsed(at: .now) == 42)
        #expect(changes == 1)
        #expect(primary.sent == ["chrome"])
    }

    @Test func switchesToFallbackOnFailure() {
        let center = NowPlayingCenter(primary: primary, fallback: fallback)
        center.start()
        primary.onUpdate?([track("chrome")])
        primary.onFailure?()
        #expect(center.usesFallback)
        #expect(center.playback == nil)
        #expect(primary.onUpdate == nil)

        fallback.onUpdate?([track("music")])
        center.send(.togglePlayPause)
        #expect(center.playback?.playerID == "music")
        #expect(fallback.sent == ["music"])
    }

    @Test func restartTriesPrimaryAgain() {
        let center = NowPlayingCenter(primary: primary, fallback: fallback)
        center.start()
        primary.onFailure?()
        center.stop()
        center.start()
        #expect(!center.usesFallback)
        #expect(primary.onUpdate != nil)
    }
}

struct AdapterStreamTests {
    private func update(_ json: String) -> AdapterUpdate? {
        AdapterUpdate(line: Data(json.utf8), receivedAt: start)
    }

    @Test func fullState() throws {
        let playback = try #require(update("""
        {"type":"data","diff":false,"payload":{"bundleIdentifier":"com.google.Chrome","title":"Song",\
        "artist":"Band","artworkData":"AQID","playing":true,"playbackRate":1,"durationMicros":249213333,\
        "elapsedTimeMicros":119000000,"timestampEpochMicros":1000000000000,\
        "supportedCommands":[{"id":2,"enabled":true},{"id":4,"enabled":true},{"id":5,"enabled":false}]}}
        """)?.playback)
        #expect(playback.playerID == "com.google.Chrome")
        #expect(playback.artist == "Band")
        #expect(playback.artwork == Data([1, 2, 3]))
        #expect(playback.duration == 249.213333)
        #expect(playback.elapsed(at: after(2)) == 121)
        #expect(playback.canSkipForward)
        #expect(!playback.canSkipBack)
        #expect(!playback.canSeek)
    }

    /// У прямых эфиров адаптер пропускает длительность: бесконечность в JSON не записать.
    @Test func liveStreamWithoutDuration() throws {
        let playback = try #require(
            update(#"{"type":"data","diff":false,"payload":{"title":"Radio","playing":true}}"#)?.playback
        )
        #expect(playback.duration == nil)
        #expect(playback.canSkipForward)
        #expect(playback.canSeek)
    }

    @Test func nothingPlaying() throws {
        #expect(try #require(update(#"{"type":"data","diff":false,"payload":{}}"#)).playback == nil)
    }

    @Test func foreignLinesAreIgnored() {
        #expect(update("warning: something") == nil)
        #expect(update(#"{"type":"other","payload":{}}"#) == nil)
    }

    @Test func linesAreAssembledFromChunks() {
        var buffer = LineBuffer()
        #expect(buffer.append(Data("one".utf8)).isEmpty)
        #expect(buffer.append(Data(" more\ntwo\nthr".utf8)) == [Data("one more".utf8), Data("two".utf8)])
        #expect(buffer.append(Data("ee\n".utf8)) == [Data("three".utf8)])
    }

    @Test func restartsAreLimited() {
        var limiter = RestartLimiter()
        let answers = (0..<4).map { limiter.allowsRestart(at: after(Double($0))) }
        #expect(answers == [true, true, true, false])
        let later = limiter.allowsRestart(at: after(120))
        #expect(later)
    }
}

struct PlayerScriptTests {
    @Test func stateReply() throws {
        let reply = ["true", "Song, part 1", "Band", "215500", "10000", "https://example.com/a.jpg"]
            .joined(separator: "\u{1F}") + "\n"
        let (playback, artworkURL) = try #require(PlayerReply.playback(from: reply, player: .spotify, at: start))
        #expect(playback.title == "Song, part 1")
        #expect(playback.duration == 215.5)
        #expect(playback.elapsed(at: after(1)) == 11)
        #expect(artworkURL?.host() == "example.com")
    }

    @Test func stoppedPlayer() {
        #expect(PlayerReply.playback(from: "\n", player: .music, at: start) == nil)
    }

    @Test func seekScriptUsesWholeSeconds() {
        #expect(ScriptablePlayer.spotify.commandScript(.seek(to: 83.7))
            == "tell application id \"com.spotify.client\" to set player position to 83")
    }

    @Test func artworkReply() {
        #expect(PlayerReply.artwork(from: "«data tdtaFFD8e0»\n") == Data([0xFF, 0xD8, 0xE0]))
        #expect(PlayerReply.artwork(from: "missing value") == nil)
    }
}

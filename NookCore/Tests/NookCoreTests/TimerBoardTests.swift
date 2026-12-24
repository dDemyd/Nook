import Foundation
import Testing
@testable import NookCore

struct TimerBoardTests {
    private let start = Date(timeIntervalSinceReferenceDate: 1_000_000)

    private func after(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }

    @Test func countdownFollowsClockNotTicks() throws {
        var board = TimerBoard()
        board.start(duration: 300, at: start)
        // Между запуском и проверкой Mac мог спать: важны только даты.
        #expect(try #require(board.nearest).remaining(at: after(290)) == 10)
        #expect(board.takeFinished(at: after(299)).isEmpty)
        #expect(board.takeFinished(at: after(4000)).count == 1)
        #expect(board.countdowns.isEmpty)
    }

    @Test func finishedCountdownIsReportedOnce() {
        var board = TimerBoard()
        board.start(duration: 60, at: start)
        #expect(board.takeFinished(at: after(60)).count == 1)
        #expect(board.takeFinished(at: after(61)).isEmpty)
    }

    @Test func pauseKeepsRemainingTime() throws {
        var board = TimerBoard()
        board.start(duration: 100, at: start)
        let id = try #require(board.countdowns.first).id
        board.toggle(id, at: after(40))
        #expect(board.nearest == nil)
        #expect(board.takeFinished(at: after(1000)).isEmpty)

        board.toggle(id, at: after(1000))
        #expect(try #require(board.nearest).endsAt == after(1060))
    }

    @Test func nearestIgnoresPausedAndLaterOnes() throws {
        var board = TimerBoard()
        board.start(duration: 600, at: start)
        board.start(duration: 60, at: start)
        board.start(duration: 300, at: start)
        #expect(try #require(board.nearest).duration == 60)
        board.toggle(board.countdowns[1].id, at: after(1))
        #expect(try #require(board.nearest).duration == 300)
        #expect(board.countdowns.map(\.duration) == [600, 60, 300])
    }

    @Test func removingLeavesOthers() {
        var board = TimerBoard()
        board.start(duration: 60, at: start)
        board.start(duration: 120, at: start)
        board.remove(board.countdowns[0].id)
        #expect(board.countdowns.map(\.duration) == [120])
    }

    @Test func boardSurvivesRelaunch() throws {
        var board = TimerBoard()
        board.start(duration: 60, at: start)
        board.start(duration: 600, at: start)
        board.toggle(board.countdowns[1].id, at: after(100))
        board.stopwatch.toggle(at: start)

        var restored = try JSONDecoder().decode(TimerBoard.self, from: JSONEncoder().encode(board))
        #expect(restored == board)
        // Первый истёк, пока приложение было закрыто.
        #expect(restored.takeFinished(at: after(3600)).map(\.duration) == [60])
        #expect(restored.countdowns[0].remaining(at: after(3600)) == 500)
        #expect(restored.stopwatch.elapsed(at: after(3600)) == 3600)
    }

    @Test func stopwatchAddsUpIntervals() {
        var stopwatch = Stopwatch()
        #expect(stopwatch.isReset)
        stopwatch.toggle(at: start)
        stopwatch.toggle(at: after(10))
        #expect(stopwatch.elapsed(at: after(500)) == 10)
        #expect(!stopwatch.isReset)
        stopwatch.toggle(at: after(500))
        #expect(stopwatch.elapsed(at: after(505)) == 15)
        stopwatch.reset()
        #expect(stopwatch.isReset)
    }

    @Test func clockText() {
        #expect(ClockText.countdown(300) == "5:00")
        #expect(ClockText.countdown(299.2) == "5:00")
        #expect(ClockText.countdown(300.000_000_1) == "5:00")
        #expect(ClockText.stopwatch(59.999_999_9) == "1:00")
        #expect(ClockText.countdown(0.1) == "0:01")
        #expect(ClockText.countdown(0) == "0:00")
        #expect(ClockText.countdown(3725) == "1:02:05")
        #expect(ClockText.stopwatch(59.9) == "0:59")
    }

    @Test func durationSteps() {
        #expect(TimerDurations.longer(than: 5) == 6)
        #expect(TimerDurations.longer(than: 15) == 20)
        #expect(TimerDurations.shorter(than: 75) == 60)
        #expect(TimerDurations.shorter(than: 1) == nil)
        #expect(TimerDurations.longer(than: 180) == nil)
    }
}

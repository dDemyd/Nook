import Foundation
import Testing
@testable import NookCore

struct SystemIndicatorTrackerTests {
    private let start = Date(timeIntervalSinceReferenceDate: 1_000_000)
    private let speakers = AudioOutput(id: 1, kind: .speakers, volume: 0.5)
    private let headphones = AudioOutput(id: 2, kind: .headphones, volume: 0.3)

    private func after(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }

    private func tracker() -> SystemIndicatorTracker {
        var tracker = SystemIndicatorTracker()
        _ = tracker.update(output: speakers, at: start)
        _ = tracker.update(brightness: 0.5, isUserActive: true, at: start)
        return tracker
    }

    @Test func firstReadingIsNotAnEvent() {
        var tracker = SystemIndicatorTracker()
        let output = tracker.update(output: speakers, at: start)
        let brightness = tracker.update(brightness: 0.5, isUserActive: true, at: start)
        #expect(output == nil)
        #expect(brightness == nil)
    }

    @Test func volumeAndMute() {
        var tracker = tracker()
        var louder = speakers
        louder.volume = 0.6
        let volume = tracker.update(output: louder, at: after(5))
        let repeated = tracker.update(output: louder, at: after(5.1))
        louder.isMuted = true
        let muted = tracker.update(output: louder, at: after(6))
        #expect(volume == .volume(AudioOutput(id: 1, kind: .speakers, volume: 0.6)))
        #expect(repeated == nil)
        #expect(muted == .volume(louder))
    }

    @Test func newOutputStaysOutputWhileItsVolumeSettles() {
        var tracker = tracker()
        var settled = headphones
        settled.volume = 0.4
        let connected = tracker.update(output: headphones, at: after(5))
        let settling = tracker.update(output: settled, at: after(5.3))
        settled.volume = 0.5
        let turnedUp = tracker.update(output: settled, at: after(9))
        #expect(connected == .output(headphones))
        #expect(settling?.isOutput == true)
        #expect(turnedUp == .volume(settled))
    }

    /// Между двумя устройствами система на миг остаётся без выхода.
    @Test func gapBetweenOutputsIsIgnored() {
        var tracker = tracker()
        let gap = tracker.update(output: nil, at: after(5))
        let same = tracker.update(output: speakers, at: after(5.1))
        #expect(gap == nil)
        #expect(same == nil)
    }

    @Test func brightnessKeyIsShown() {
        var tracker = tracker()
        // Клавиша меняет яркость на 1/16, система делает это плавно.
        let steps = [0.52, 0.54, 0.5625].enumerated().map { index, level in
            tracker.update(brightness: level, isUserActive: true, at: after(10 + Double(index) * 0.05))
        }
        #expect(steps == [nil, .brightness(0.54), .brightness(0.5625)])
    }

    @Test func autoBrightnessIsNotShown() {
        var tracker = tracker()
        // За десять секунд яркость вырастает на 0.3.
        let shown = (0..<100).compactMap { step in
            tracker.update(
                brightness: 0.5 + Double(step) * 0.003, isUserActive: true, at: after(10 + Double(step) * 0.1)
            )
        }
        #expect(shown.isEmpty)
    }

    @Test func dimmingBeforeSleepIsNotShown() {
        var tracker = tracker()
        let dimmed = tracker.update(brightness: 0.2, isUserActive: false, at: after(300))
        #expect(dimmed == nil)
    }

    @Test func changesRightAfterWakeAreNotShown() {
        var tracker = tracker()
        tracker.systemDidWake(at: after(100))
        let brightness = tracker.update(brightness: 0.9, isUserActive: true, at: after(101))
        let output = tracker.update(output: headphones, at: after(101))
        var louder = headphones
        louder.volume = 0.5
        let later = tracker.update(output: louder, at: after(110))
        #expect(brightness == nil)
        #expect(output == nil)
        #expect(later == .volume(louder))
    }
}

private extension SystemIndicator {
    var isOutput: Bool {
        if case .output = self { true } else { false }
    }
}

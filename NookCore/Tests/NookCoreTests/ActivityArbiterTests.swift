import Testing
@testable import NookCore

struct ActivityArbiterTests {
    @Test func nothingToShow() {
        #expect(ActivityArbiter.slots(for: [:]) == nil)
    }

    @Test func singleActivityTakesBothSides() {
        #expect(ActivityArbiter.slots(for: [.nowPlaying: .music])
            == CompactSlots(left: .nowPlaying, right: .nowPlaying))
    }

    @Test func musicAndTimerShareIsland() {
        #expect(ActivityArbiter.slots(for: [.nowPlaying: .music, .timer: .timerRunning])
            == CompactSlots(left: .nowPlaying, right: .timer))
    }

    @Test func transientEventHidesPersistentOnes() {
        let slots = ActivityArbiter.slots(for: [
            .nowPlaying: .music, .timer: .timerRunning, .battery: .charging,
        ])
        #expect(slots == CompactSlots(left: .battery, right: .battery))
    }

    @Test func transientEventsFollowPriority() {
        #expect(ActivityArbiter.slots(for: [
            .systemIndicators: .systemLevel, .battery: .lowBattery, .timer: .timerFinished,
        ])?.left == .timer)
        #expect(ActivityArbiter.slots(for: [
            .systemIndicators: .systemLevel, .battery: .charging,
        ])?.left == .battery)
    }
}

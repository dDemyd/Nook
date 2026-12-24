import Testing
@testable import NookCore

struct IslandStateMachineTests {
    private func state(after events: IslandEvent...) -> IslandState {
        var machine = IslandStateMachine()
        events.forEach { machine.handle($0) }
        return machine.state
    }

    /// Полная таблица переходов: любая пропущенная пара сразу видна.
    @Test(arguments: [
        ([], [.hovering, .collapsed, .expanded, .collapsed, .expanded, .collapsed, .collapsed]),
        ([.mouseEntered], [.hovering, .collapsed, .expanded, .hovering, .expanded, .hovering, .collapsed]),
        ([.click], [.expanded, .expanded, .expanded, .collapsed, .expanded, .expanded, .collapsed]),
    ] as [([IslandEvent], [IslandState])])
    func transitions(setup: [IslandEvent], expected: [IslandState]) {
        for (event, result) in zip(IslandEvent.allCases, expected) {
            var machine = IslandStateMachine()
            setup.forEach { machine.handle($0) }
            machine.handle(event)
            #expect(machine.state == result, "\(setup) + \(event)")
        }
    }

    @Test func dragThatLeavesClosesIslandItOpened() {
        #expect(state(after: .dragEntered, .dragExited) == .collapsed)
    }

    @Test func dragThatLeavesKeepsIslandOpenedByClick() {
        #expect(state(after: .click, .dragEntered, .dragExited) == .expanded)
    }

    @Test func islandClosesWhenCursorLeavesAfterDrop() {
        #expect(state(after: .dragEntered, .mouseEntered) == .expanded)
        #expect(state(after: .dragEntered, .mouseEntered, .mouseExited) == .collapsed)
    }

    @Test func clickPinsIslandOpenedByDrag() {
        #expect(state(after: .dragEntered, .click, .dragExited) == .expanded)
        #expect(state(after: .dragEntered, .click, .mouseExited) == .expanded)
    }

    @Test func closingForgetsThatDragOpenedIsland() {
        #expect(state(after: .dragEntered, .clickOutside, .click, .dragExited) == .expanded)
    }
}

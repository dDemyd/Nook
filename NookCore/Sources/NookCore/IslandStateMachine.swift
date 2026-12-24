public enum IslandState: Equatable, Sendable {
    case collapsed
    case hovering
    case expanded
}

public enum IslandEvent: CaseIterable, Sendable {
    case mouseEntered
    case mouseExited
    case click
    case clickOutside
    case dragEntered
    case dragExited
    /// Экран с чёлкой пропал: закрыли крышку или сменили конфигурацию мониторов.
    case screenLost
}

public struct IslandStateMachine: Sendable {
    public private(set) var state: IslandState = .collapsed

    /// Островок раскрыло перетаскивание, а не клик: если файл унесли, его надо закрыть.
    private var openedByDrag = false

    public init() {}

    public mutating func handle(_ event: IslandEvent) {
        switch (state, event) {
        case (.collapsed, .mouseEntered):
            state = .hovering
        case (.hovering, .mouseExited):
            state = .collapsed
        case (.collapsed, .click), (.hovering, .click):
            state = .expanded
        case (.expanded, .click):
            openedByDrag = false
        case (.collapsed, .dragEntered), (.hovering, .dragEntered):
            state = .expanded
            openedByDrag = true
        // После того как файл положили, островок остаётся открытым, пока курсор на нём.
        case (.expanded, .dragExited) where openedByDrag, (.expanded, .mouseExited) where openedByDrag:
            collapse()
        case (.expanded, .clickOutside), (_, .screenLost):
            collapse()
        default:
            break
        }
    }

    private mutating func collapse() {
        state = .collapsed
        openedByDrag = false
    }
}

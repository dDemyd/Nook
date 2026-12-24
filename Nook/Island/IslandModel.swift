import NookCore
import Observation

/// То, что рисует `IslandView`. Меняет только `NotchWindowController`.
@MainActor @Observable
final class IslandModel {
    var state: IslandState = .collapsed
    var slots: CompactSlots?
    var layout: IslandLayout?
    /// Последняя открытая страница раскрытого островка.
    var page: ModuleID?

    var showsActivity: Bool { slots != nil }
}

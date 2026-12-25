import CoreGraphics

/// События свёрнутого островка, от самого важного к наименее важному.
public enum IslandActivity: Int, CaseIterable, Sendable {
    // Кратковременные: занимают островок целиком.
    case timerFinished
    case lowBattery
    case charging
    case systemLevel
    // Постоянные: могут делить островок.
    case timerRunning
    case music

    var isTransient: Bool { rawValue < Self.timerRunning.rawValue }
}

/// Какой модуль рисует каждую сторону свёрнутого островка.
public struct CompactSlots: Equatable, Sendable {
    public let left: ModuleID
    public let right: ModuleID

    /// Ширина места под событие с каждой стороны чёлки. Стороны одинаковые,
    /// чтобы островок оставался по центру.
    public var sideWidth: CGFloat {
        // Обложке и эквалайзеру хватает места по размеру значка, времени и процентам нет.
        // Отступ с обеих сторон обложки одинаковый, чтобы она не прижималась и к чёлке.
        left == .nowPlaying && right == .nowPlaying ? 36 : 46
    }

    /// Отступ от края островка: ближе значок выглядит прижатым к скруглённому углу.
    public static let edgePadding: CGFloat = 9
}

public enum ActivityArbiter {
    public static func slots(for activities: [ModuleID: IslandActivity]) -> CompactSlots? {
        let ranked = activities.sorted { $0.value.rawValue < $1.value.rawValue }
        guard let first = ranked.first else { return nil }

        // Таймер важнее музыки, но показать можно оба: обложка слева, время справа.
        if !first.value.isTransient, ranked.count > 1 {
            return CompactSlots(left: ranked[1].key, right: first.key)
        }
        return CompactSlots(left: first.key, right: first.key)
    }
}

public struct BatteryReading: Equatable, Sendable {
    /// Заряд в процентах, 0...100.
    public var level: Int
    public var isPluggedIn: Bool
    public var isCharging: Bool
    /// До полного заряда или до разрядки; `nil`, пока система считает.
    public var minutesRemaining: Int?

    public init(level: Int, isPluggedIn: Bool, isCharging: Bool, minutesRemaining: Int? = nil) {
        self.level = level
        self.isPluggedIn = isPluggedIn
        self.isCharging = isCharging
        self.minutesRemaining = minutesRemaining
    }
}

public enum BatteryAlert: Equatable, Sendable {
    case pluggedIn
    case low
}

/// Решает, о чём сообщить при новом показании батареи.
public struct BatteryAlerts: Sendable {
    public static let lowThresholds = [20, 10]

    private var wasPluggedIn: Bool?
    /// Самый низкий порог, о котором уже предупредили за эту разрядку.
    private var warnedThreshold: Int?

    public init() {}

    public mutating func update(with reading: BatteryReading) -> BatteryAlert? {
        defer { wasPluggedIn = reading.isPluggedIn }

        if reading.isPluggedIn {
            warnedThreshold = nil
            // При запуске зарядка уже могла быть подключена, это не событие.
            return wasPluggedIn == false ? .pluggedIn : nil
        }

        guard let threshold = Self.lowThresholds.filter({ reading.level <= $0 }).min(),
              threshold < warnedThreshold ?? .max
        else { return nil }
        warnedThreshold = threshold
        return .low
    }
}

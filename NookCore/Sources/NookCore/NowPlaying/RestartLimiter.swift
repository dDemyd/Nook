import Foundation

/// Разрешает несколько перезапусков подряд, а потом признаёт процесс сломанным.
public struct RestartLimiter {
    private static let maximum = 3
    private static let window: TimeInterval = 60

    private var restarts: [Date] = []

    public init() {}

    public mutating func allowsRestart(at now: Date) -> Bool {
        restarts.removeAll { now.timeIntervalSince($0) > Self.window }
        guard restarts.count < Self.maximum else { return false }
        restarts.append(now)
        return true
    }
}

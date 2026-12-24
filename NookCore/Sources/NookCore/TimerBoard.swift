import Foundation

/// Обратный отсчёт. Хранит момент окончания, а не счётчик, поэтому не сбивается
/// во время сна и после перезапуска приложения.
public struct Countdown: Codable, Equatable, Identifiable, Sendable {
    enum State: Codable, Equatable, Sendable {
        case running(endsAt: Date)
        case paused(remaining: TimeInterval)
    }

    public let id: UUID
    public let duration: TimeInterval
    var state: State

    /// `nil`, если отсчёт на паузе.
    public var endsAt: Date? {
        if case .running(let endsAt) = state { endsAt } else { nil }
    }

    public var isRunning: Bool { endsAt != nil }

    public func remaining(at now: Date) -> TimeInterval {
        switch state {
        case .running(let endsAt): max(0, endsAt.timeIntervalSince(now))
        case .paused(let remaining): remaining
        }
    }
}

public struct Stopwatch: Codable, Equatable, Sendable {
    private var accumulated: TimeInterval = 0
    public private(set) var startedAt: Date?

    public init() {}

    public var isRunning: Bool { startedAt != nil }
    public var isReset: Bool { !isRunning && accumulated == 0 }

    public func elapsed(at now: Date) -> TimeInterval {
        accumulated + (startedAt.map { max(0, now.timeIntervalSince($0)) } ?? 0)
    }

    public mutating func toggle(at now: Date) {
        if isRunning {
            accumulated = elapsed(at: now)
            startedAt = nil
        } else {
            startedAt = now
        }
    }

    public mutating func reset() {
        self = Stopwatch()
    }
}

/// Все таймеры и секундомер. Время передаётся снаружи, чтобы логику можно было проверить.
public struct TimerBoard: Codable, Equatable, Sendable {
    /// В порядке создания.
    public private(set) var countdowns: [Countdown] = []
    public var stopwatch = Stopwatch()

    public init() {}

    /// Идущий отсчёт, который закончится раньше остальных.
    public var nearest: Countdown? {
        countdowns
            .filter(\.isRunning)
            .min { ($0.endsAt ?? .distantFuture) < ($1.endsAt ?? .distantFuture) }
    }

    public mutating func start(duration: TimeInterval, at now: Date) {
        countdowns.append(Countdown(
            id: UUID(), duration: duration, state: .running(endsAt: now.addingTimeInterval(duration))
        ))
    }

    public mutating func toggle(_ id: Countdown.ID, at now: Date) {
        guard let index = countdowns.firstIndex(where: { $0.id == id }) else { return }
        let remaining = countdowns[index].remaining(at: now)
        countdowns[index].state = countdowns[index].isRunning
            ? .paused(remaining: remaining)
            : .running(endsAt: now.addingTimeInterval(remaining))
    }

    public mutating func remove(_ id: Countdown.ID) {
        countdowns.removeAll { $0.id == id }
    }

    /// Убирает истёкшие отсчёты и возвращает их.
    public mutating func takeFinished(at now: Date) -> [Countdown] {
        let finished = countdowns.filter { $0.isRunning && $0.remaining(at: now) == 0 }
        countdowns.removeAll { countdown in finished.contains { $0.id == countdown.id } }
        return finished
    }
}

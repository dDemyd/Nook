import Foundation

/// Куда сейчас идёт звук.
public struct AudioOutput: Equatable, Sendable {
    public enum Kind: Sendable {
        case speakers
        case headphones
        case other
    }

    public var id: UInt32
    public var kind: Kind
    /// От 0 до 1; `nil`, если громкостью управляет само устройство, как у многих мониторов.
    public var volume: Double?
    public var isMuted: Bool

    public init(id: UInt32, kind: Kind, volume: Double?, isMuted: Bool = false) {
        self.id = id
        self.kind = kind
        self.volume = volume
        self.isMuted = isMuted
    }
}

public enum SystemIndicator: Equatable, Sendable {
    case volume(AudioOutput)
    /// Звук переключился на другое устройство, например подключили наушники.
    case output(AudioOutput)
    case brightness(Double)
}

/// Решает, какие изменения системы стоит показать.
public struct SystemIndicatorTracker {
    /// Новое устройство не сразу сообщает свою громкость.
    private static let outputSettleTime: TimeInterval = 1
    /// После пробуждения система сама возвращает яркость и громкость.
    private static let wakeSettleTime: TimeInterval = 2

    private var output: AudioOutput?
    private var outputChangedAt = Date.distantPast
    private var brightness = BrightnessFilter()
    private var quietUntil = Date.distantPast

    public init() {}

    public mutating func systemDidWake(at now: Date) {
        quietUntil = now.addingTimeInterval(Self.wakeSettleTime)
    }

    /// - Parameter new: `nil`, пока система переключает устройства.
    public mutating func update(output new: AudioOutput?, at now: Date) -> SystemIndicator? {
        guard let new, new != output else { return nil }
        let old = output
        output = new
        guard let old, now > quietUntil else { return nil }

        if old.id != new.id || old.kind != new.kind { outputChangedAt = now }
        let isSettling = now.timeIntervalSince(outputChangedAt) < Self.outputSettleTime
        return isSettling ? .output(new) : .volume(new)
    }

    /// - Parameter isUserActive: пользователь только что нажимал клавиши или двигал мышь.
    public mutating func update(
        brightness level: Double, isUserActive: Bool, at now: Date
    ) -> SystemIndicator? {
        let isDeliberate = brightness.isDeliberate(level, at: now)
        return isDeliberate && isUserActive && now > quietUntil ? .brightness(level) : nil
    }
}

/// Отличает клавиши и ползунок яркости от автояркости: та меняет её медленно.
struct BrightnessFilter {
    private static let window: TimeInterval = 0.4
    private static let threshold = 0.03

    private var samples: [(level: Double, date: Date)] = []

    mutating func isDeliberate(_ level: Double, at now: Date) -> Bool {
        samples.append((level, now))
        // Точка отсчёта: последнее значение до начала окна, а если его нет, самое раннее.
        let windowStart = now.addingTimeInterval(-Self.window)
        let base = samples.lastIndex { $0.date < windowStart } ?? 0
        samples.removeFirst(base)
        return abs(level - samples[0].level) > Self.threshold
    }
}

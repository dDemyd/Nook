/// Значения в минутах, которые можно выбрать кнопками «меньше» и «больше»:
/// чем дольше таймер, тем крупнее шаг.
public enum TimerDurations {
    static let minutes = Array(1...15)
        + Array(stride(from: 20, through: 60, by: 5))
        + Array(stride(from: 75, through: 180, by: 15))

    public static func longer(than value: Int) -> Int? {
        minutes.first { $0 > value }
    }

    public static func shorter(than value: Int) -> Int? {
        minutes.last { $0 < value }
    }
}

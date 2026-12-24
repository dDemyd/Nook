import Foundation

public enum ClockText {
    /// Текст обновляется ровно на границе секунды, где погрешность дробных чисел
    /// иначе показывала бы то одну, то другую цифру.
    private static let tolerance: TimeInterval = 0.01

    /// Обратный отсчёт округляем вверх: 0:00 должно совпасть с сигналом.
    public static func countdown(_ interval: TimeInterval) -> String {
        format(Int(max(0, interval - tolerance).rounded(.up)))
    }

    public static func stopwatch(_ interval: TimeInterval) -> String {
        format(Int(interval + tolerance))
    }

    private static func format(_ seconds: Int) -> String {
        let (hours, minutes, rest) = (seconds / 3600, seconds / 60 % 60, seconds % 60)
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, rest)
            : String(format: "%d:%02d", minutes, rest)
    }
}

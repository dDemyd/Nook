import CoreGraphics
import Foundation

public struct CalendarEvent: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let start: Date
    public let end: Date
    public let isAllDay: Bool
    /// Цвет календаря, в котором лежит событие.
    public let color: CGColor?

    public init(id: String, title: String, start: Date, end: Date, isAllDay: Bool = false, color: CGColor? = nil) {
        self.id = id
        self.title = title
        self.start = start
        self.end = end
        self.isAllDay = isAllDay
        self.color = color
    }
}

/// Когда событие относительно текущего момента.
public enum EventTiming: Equatable, Sendable {
    case allDay
    /// `until` равен `nil`, если до конца ещё больше суток.
    case ongoing(until: Date?)
    case soon(minutes: Int)
    case later(Date)
}

public enum CalendarAgenda {
    private static let soonLimit: TimeInterval = 60 * 60
    private static let day: TimeInterval = 24 * 60 * 60

    /// Сутки бывают длиной 23 и 25 часов, поэтому границы считает календарь.
    public static func today(at now: Date, in calendar: Calendar) -> DateInterval {
        calendar.dateInterval(of: .day, for: now) ?? DateInterval(start: now, duration: day)
    }

    /// Сегодняшние события, которые ещё не закончились: сначала по времени, потом на весь день.
    public static func upcoming(
        _ events: [CalendarEvent], at now: Date, in calendar: Calendar
    ) -> [CalendarEvent] {
        let today = today(at: now, in: calendar)
        return events
            // Второе условие нужно событиям без длительности: у них конец равен началу.
            // Именно не `>=`: собранные в Xcode 27.3 `>=` и `<=` для Date падают
            // на macOS до 27.3, там нет нужной функции.
            .filter { $0.start < today.end && ($0.end > now || !($0.start < now)) }
            .sorted { ($0.isAllDay ? 1 : 0, $0.start, $0.title) < ($1.isAllDay ? 1 : 0, $1.start, $1.title) }
    }

    public static func timing(of event: CalendarEvent, at now: Date) -> EventTiming {
        if event.isAllDay { return .allDay }
        let untilStart = event.start.timeIntervalSince(now)
        if untilStart <= 0 {
            return .ongoing(until: event.end.timeIntervalSince(now) > day ? nil : event.end)
        }
        return untilStart <= soonLimit
            ? .soon(minutes: Int((untilStart / 60).rounded(.up)))
            : .later(event.start)
    }
}

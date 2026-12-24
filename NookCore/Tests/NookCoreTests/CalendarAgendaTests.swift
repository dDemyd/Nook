import Foundation
import Testing
@testable import NookCore

struct CalendarAgendaTests {
    private let berlin = calendar("Europe/Berlin")

    private static func calendar(_ zone: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar
    }

    private func date(_ day: Int, _ hour: Int, _ minute: Int = 0, month: Int = 12) -> Date {
        berlin.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
    }

    private func event(_ title: String, _ start: Date, _ end: Date, allDay: Bool = false) -> CalendarEvent {
        CalendarEvent(id: title, title: title, start: start, end: end, isAllDay: allDay)
    }

    private func titles(_ events: [CalendarEvent], at now: Date, in calendar: Calendar? = nil) -> [String] {
        CalendarAgenda.upcoming(events, at: now, in: calendar ?? berlin).map(\.title)
    }

    @Test func onlyRemainingEventsOfToday() {
        let events = [
            event("завтра", date(25, 9), date(25, 10)),
            event("вечером", date(24, 18), date(24, 19)),
            event("прошло", date(24, 8), date(24, 9)),
            event("идёт", date(24, 11), date(24, 13)),
        ]
        #expect(titles(events, at: date(24, 12)) == ["идёт", "вечером"])
    }

    @Test func eventIsGoneExactlyWhenItEnds() {
        let events = [event("встреча", date(24, 11), date(24, 12))]
        #expect(titles(events, at: date(24, 11, 59)) == ["встреча"])
        #expect(titles(events, at: date(24, 12)).isEmpty)
    }

    @Test func eventWithoutDurationIsShownUntilItStarts() {
        let events = [event("напоминание", date(24, 12), date(24, 12))]
        #expect(titles(events, at: date(24, 12)) == ["напоминание"])
        #expect(titles(events, at: date(24, 12, 1)).isEmpty)
    }

    @Test func allDayEventsGoLast() {
        let events = [
            event("отпуск", date(23, 0), date(25, 23, 59), allDay: true),
            event("вчерашний", date(23, 0), date(23, 23, 59), allDay: true),
            event("ужин", date(24, 19), date(24, 20)),
        ]
        #expect(titles(events, at: date(24, 12)) == ["ужин", "отпуск"])
    }

    @Test func eventAcrossMidnightBelongsToBothDays() {
        let events = [event("поезд", date(24, 23), date(25, 1))]
        #expect(titles(events, at: date(24, 12)) == ["поезд"])
        #expect(titles(events, at: date(25, 0, 30)) == ["поезд"])
        #expect(titles(events, at: date(25, 1)).isEmpty)
    }

    /// Один и тот же момент в разных поясах относится к разным дням.
    @Test func dayFollowsTimeZone() {
        let events = [event("созвон", date(25, 1), date(25, 2))]
        #expect(titles(events, at: date(24, 20)).isEmpty)
        #expect(titles(events, at: date(24, 20), in: Self.calendar("Asia/Tokyo")) == ["созвон"])
    }

    @Test func dayLengthFollowsClockChange() {
        // 25 октября 2026 года в Берлине часы переводят назад.
        let today = CalendarAgenda.today(at: date(25, 12, month: 10), in: berlin)
        #expect(today.duration == 25 * 3600)
        #expect(today.start == date(25, 0, month: 10))
    }

    @Test func timing() {
        let meeting = event("встреча", date(24, 12), date(24, 13))
        #expect(CalendarAgenda.timing(of: meeting, at: date(24, 10)) == .later(date(24, 12)))
        #expect(CalendarAgenda.timing(of: meeting, at: date(24, 11)) == .soon(minutes: 60))
        #expect(CalendarAgenda.timing(of: meeting, at: date(24, 11, 59)) == .soon(minutes: 1))
        #expect(CalendarAgenda.timing(of: meeting, at: date(24, 12)) == .ongoing(until: date(24, 13)))
        let trip = event("поездка", date(23, 9), date(27, 9))
        #expect(CalendarAgenda.timing(of: trip, at: date(24, 12)) == .ongoing(until: nil))
        let holiday = event("праздник", date(24, 0), date(24, 23, 59), allDay: true)
        #expect(CalendarAgenda.timing(of: holiday, at: date(24, 12)) == .allDay)
    }
}

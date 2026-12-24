import EventKit
import NookCore

enum CalendarAccess {
    case notDetermined
    case granted
    case denied
}

protocol CalendarSource: Sendable {
    var access: CalendarAccess { get }
    /// Показывает системный запрос и ждёт ответа.
    func requestAccess() async
    func events(in interval: DateInterval) async -> [CalendarEvent]
}

/// Календари пользователя, только чтение. Актор держит запросы вне главного потока:
/// EventKit отвечает синхронно, а календарей может быть много.
actor EventKitSource: CalendarSource {
    /// Создаётся при первом обращении: хранилище, созданное до разрешения, остаётся пустым.
    private var store: EKEventStore?

    nonisolated var access: CalendarAccess {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess: .granted
        case .notDetermined: .notDetermined
        default: .denied
        }
    }

    func requestAccess() async {
        _ = try? await EKEventStore().requestFullAccessToEvents()
    }

    func events(in interval: DateInterval) -> [CalendarEvent] {
        let store = store ?? EKEventStore()
        self.store = store
        let predicate = store.predicateForEvents(withStart: interval.start, end: interval.end, calendars: nil)
        return store.events(matching: predicate).filter(\.isRelevant).map(CalendarEvent.init)
    }
}

private extension EKEvent {
    /// Отменённые события и отклонённые приглашения только занимали бы место.
    var isRelevant: Bool {
        status != .canceled
            && attendees?.contains { $0.isCurrentUser && $0.participantStatus == .declined } != true
    }
}

private extension CalendarEvent {
    init(_ event: EKEvent) {
        self.init(
            // У повторяющегося события номер один на все повторы.
            id: "\(event.eventIdentifier ?? event.calendarItemIdentifier)-\(event.startDate.timeIntervalSince1970)",
            title: event.title.flatMap { $0.isEmpty ? nil : $0 } ?? "Без названия",
            start: event.startDate,
            end: event.endDate,
            isAllDay: event.isAllDay,
            color: event.calendar?.cgColor
        )
    }
}

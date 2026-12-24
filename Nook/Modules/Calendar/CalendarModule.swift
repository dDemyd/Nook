import AppKit
import EventKit
import NookCore
import Observation
import SwiftUI

@MainActor @Observable
final class CalendarModule: PresentableModule {
    private static let updates: [Notification.Name] = [
        .EKEventStoreChanged,
        .NSCalendarDayChanged,
        .NSSystemTimeZoneDidChange,
        // Доступ могли изменить в системных настройках, отдельного уведомления об этом нет.
        NSApplication.didBecomeActiveNotification,
    ]

    let id = ModuleID.calendar
    let placement = ModulePlacement.page
    let activity: IslandActivity? = nil
    private(set) var problem: String?
    /// Все события дня. Закончившиеся отсеивает вид: он обновляется каждую минуту.
    private(set) var events: [CalendarEvent] = []

    @ObservationIgnored private let source: any CalendarSource
    @ObservationIgnored private var observers: [any NSObjectProtocol] = []
    @ObservationIgnored private var loadTask: Task<Void, Never>?

    init(source: any CalendarSource = EventKitSource()) {
        self.source = source
    }

    var problemSettingsURL: URL? {
        guard problem != nil, source.access == .denied else { return nil }
        return URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Calendars")
    }

    func start() async {
        if source.access == .notDetermined {
            problem = "Ждёт вашего ответа в окне с запросом доступа"
            await source.requestAccess()
            guard !Task.isCancelled else { return }
        }
        observers = Self.updates.map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.reload() }
            }
        }
        reload()
    }

    func stop() {
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        loadTask?.cancel()
        events = []
        problem = nil
    }

    func compactView(_ side: CompactSide) -> AnyView { AnyView(EmptyView()) }

    func fullView(_ size: FullViewSize) -> AnyView { AnyView(CalendarFullView(events: events)) }

    private func reload() {
        loadTask?.cancel()
        guard source.access == .granted else {
            problem = "Нет доступа к календарю"
            events = []
            return
        }
        problem = nil
        let today = CalendarAgenda.today(at: .now, in: .autoupdatingCurrent)
        loadTask = Task { [weak self, source] in
            let events = await source.events(in: today)
            guard !Task.isCancelled else { return }
            self?.events = events
        }
    }
}

import NookCore
import SwiftUI

struct CalendarFullView: View {
    // Готовой строкой: `Text(_:format:)` заменил бы язык на системный.
    private static let dateStyle = Date.FormatStyle(locale: Locale(identifier: "ru"))
        .weekday(.wide).day().month(.wide)

    let events: [CalendarEvent]

    var body: some View {
        TimelineView(.everyMinute) { context in
            let upcoming = CalendarAgenda.upcoming(events, at: context.date, in: .autoupdatingCurrent)
            VStack(alignment: .leading, spacing: 6) {
                Text(context.date.formatted(Self.dateStyle))
                    .font(.system(size: 12, weight: .semibold))
                if upcoming.isEmpty {
                    Text("Сегодня больше ничего нет")
                        .font(.callout)
                        .foregroundStyle(.white.opacity(0.5))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        VStack(spacing: 4) {
                            ForEach(upcoming) { event in
                                EventRow(event: event, timing: CalendarAgenda.timing(of: event, at: context.date))
                            }
                        }
                    }
                    .scrollIndicators(.never)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .foregroundStyle(.white)
    }
}

private struct EventRow: View {
    let event: CalendarEvent
    let timing: EventTiming

    var body: some View {
        HStack(spacing: 7) {
            Capsule()
                .fill(event.color.map { Color(cgColor: $0) } ?? .gray)
                .frame(width: 3, height: 15)
            Text(event.title)
                .font(.system(size: 12, weight: isNear ? .semibold : .regular))
            Spacer(minLength: 4)
            Text(timingText)
                .font(.system(size: 11))
                .monospacedDigit()
                .foregroundStyle(.white.opacity(isNear ? 1 : 0.55))
                .fixedSize()
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }

    private var isNear: Bool {
        switch timing {
        case .ongoing, .soon: true
        case .allDay, .later: false
        }
    }

    private var timingText: String {
        switch timing {
        case .allDay: "весь день"
        case .ongoing(let end?): "до \(clock(end))"
        case .ongoing(nil): "сейчас"
        case .soon(let minutes): "через \(minutes) мин"
        case .later(let start): clock(start)
        }
    }

    /// Формат часов берём системный: 14:30 или 2:30 PM.
    private func clock(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }
}

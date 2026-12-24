import NookCore
import SwiftUI

// MARK: - Сбоку от чёлки

struct TimerCompactView: View {
    let side: CompactSide
    let module: TimerModule

    var body: some View {
        switch side {
        case .left: icon
        case .right:
            time
                .font(.system(size: 12, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(.orange)
                .lineLimit(1)
                // Таймер длиннее часа: «1:02:05» шире отведённого места.
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 5)
        }
    }

    @ViewBuilder
    private var icon: some View {
        if module.isAlerting {
            Image(systemName: "bell.fill")
                .foregroundStyle(.orange)
                .symbolEffect(.pulse)
        } else if let countdown = module.board.nearest, let endsAt = countdown.endsAt {
            SecondsTimeline(alignedTo: endsAt) { now in
                CountdownRing(fraction: countdown.remaining(at: now) / countdown.duration)
            }
            .frame(width: 16, height: 16)
        } else {
            Image(systemName: "stopwatch").foregroundStyle(.orange)
        }
    }

    @ViewBuilder
    private var time: some View {
        if module.isAlerting {
            Text(ClockText.countdown(0))
        } else if let countdown = module.board.nearest, let endsAt = countdown.endsAt {
            SecondsTimeline(alignedTo: endsAt) { now in
                Text(ClockText.countdown(countdown.remaining(at: now)))
            }
        } else if let startedAt = module.board.stopwatch.startedAt {
            StopwatchText(stopwatch: module.board.stopwatch, startedAt: startedAt)
        }
    }
}

private struct CountdownRing: View {
    let fraction: Double

    var body: some View {
        ZStack {
            Circle().stroke(.orange.opacity(0.3), lineWidth: 2.5)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(.orange, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
    }
}

private struct StopwatchText: View {
    let stopwatch: Stopwatch
    let startedAt: Date

    var body: some View {
        // Смена секунды зависит и от времени, накопленного до паузы.
        SecondsTimeline(alignedTo: startedAt.addingTimeInterval(-stopwatch.elapsed(at: startedAt))) { now in
            Text(ClockText.stopwatch(stopwatch.elapsed(at: now)))
        }
    }
}

/// Обновляется раз в секунду ровно тогда, когда сменяется цифра.
private struct SecondsTimeline<Content: View>: View {
    private let start: Date
    private let content: (Date) -> Content

    init(alignedTo date: Date, @ViewBuilder content: @escaping (Date) -> Content) {
        let offset = date.timeIntervalSinceNow
        start = date.addingTimeInterval(-offset.rounded(.up))
        self.content = content
    }

    var body: some View {
        TimelineView(.periodic(from: start, by: 1)) { context in
            content(context.date)
        }
    }
}

// MARK: - Раскрытый островок

struct TimerFullView: View {
    @Bindable var module: TimerModule

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                tab("Таймер", .countdown)
                tab("Секундомер", .stopwatch)
            }
            switch module.mode {
            case .countdown: CountdownPane(module: module)
            case .stopwatch: StopwatchPane(module: module)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .foregroundStyle(.white)
        .buttonStyle(.plain)
    }

    private func tab(_ title: String, _ mode: TimerModule.Mode) -> some View {
        let isSelected = module.mode == mode
        return Button(title) { module.mode = mode }
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(isSelected ? .white : .white.opacity(0.45))
            .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct CountdownPane: View {
    let module: TimerModule

    var body: some View {
        HStack(spacing: 8) {
            stepButton("minus", "Меньше", to: TimerDurations.shorter(than: module.minutes))
            Text("\(module.minutes) мин")
                .font(.system(size: 13, weight: .medium))
                .monospacedDigit()
                .frame(width: 56)
            stepButton("plus", "Больше", to: TimerDurations.longer(than: module.minutes))
            Button(action: module.startCountdown) {
                Text("Старт")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 12)
                    .frame(height: 22)
                    .background(.orange, in: .capsule)
            }
            .padding(.leading, 4)
        }
        ScrollView {
            VStack(spacing: 4) {
                ForEach(module.board.countdowns) { CountdownRow(countdown: $0, module: module) }
            }
        }
        .scrollIndicators(.never)
    }

    private func stepButton(_ symbol: String, _ label: String, to minutes: Int?) -> some View {
        RoundButton(symbol: symbol, label: label) {
            if let minutes { module.minutes = minutes }
        }
        .buttonRepeatBehavior(.enabled)
        .disabled(minutes == nil)
        .opacity(minutes == nil ? 0.4 : 1)
    }
}

private struct CountdownRow: View {
    let countdown: Countdown
    let module: TimerModule

    var body: some View {
        HStack(spacing: 8) {
            time
                .font(.system(size: 15, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(countdown.isRunning ? .orange : .white.opacity(0.6))
            Text("из \(Int(countdown.duration / 60)) мин")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.45))
            Spacer(minLength: 0)
            RoundButton(
                symbol: countdown.isRunning ? "pause.fill" : "play.fill",
                label: countdown.isRunning ? "Пауза" : "Продолжить"
            ) { module.toggle(countdown) }
            RoundButton(symbol: "xmark", label: "Удалить таймер") { module.remove(countdown) }
        }
    }

    @ViewBuilder
    private var time: some View {
        if let endsAt = countdown.endsAt {
            SecondsTimeline(alignedTo: endsAt) { now in
                Text(ClockText.countdown(countdown.remaining(at: now)))
            }
        } else {
            Text(ClockText.countdown(countdown.remaining(at: .now)))
        }
    }
}

private struct StopwatchPane: View {
    let module: TimerModule

    var body: some View {
        let stopwatch = module.board.stopwatch
        HStack(spacing: 10) {
            Group {
                if let startedAt = stopwatch.startedAt {
                    StopwatchText(stopwatch: stopwatch, startedAt: startedAt)
                } else {
                    Text(ClockText.stopwatch(stopwatch.elapsed(at: .now)))
                }
            }
            .font(.system(size: 34, weight: .semibold, design: .rounded))
            .monospacedDigit()
            Spacer(minLength: 0)
            RoundButton(
                symbol: stopwatch.isRunning ? "pause.fill" : "play.fill",
                label: stopwatch.isRunning ? "Пауза" : "Старт",
                size: 30,
                action: module.toggleStopwatch
            )
            RoundButton(symbol: "arrow.counterclockwise", label: "Сбросить", size: 30, action: module.resetStopwatch)
                .disabled(stopwatch.isReset)
                .opacity(stopwatch.isReset ? 0.4 : 1)
        }
        .frame(maxHeight: .infinity)
    }
}

private struct RoundButton: View {
    let symbol: String
    let label: String
    var size: CGFloat = 22
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.42, weight: .bold))
                .frame(width: size, height: size)
                .background(.white.opacity(0.15), in: .circle)
                .contentShape(.circle)
        }
        .accessibilityLabel(label)
    }
}

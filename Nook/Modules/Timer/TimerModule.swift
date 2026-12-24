import AppKit
import NookCore
import Observation
import SwiftUI

@MainActor @Observable
final class TimerModule: PresentableModule {
    enum Mode: CaseIterable {
        case countdown
        case stopwatch
    }

    static let alertDuration = Duration.seconds(5)
    private static let storageKey = "timerBoard"

    let id = ModuleID.timer
    let placement = ModulePlacement.page
    let problem: String? = nil
    private(set) var board: TimerBoard {
        didSet { save() }
    }
    private(set) var isAlerting = false

    // Выбор в раскрытом островке: его вид пересоздаётся при каждом открытии.
    var mode = Mode.countdown
    var minutes = 5

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let alarm: any Alarm
    @ObservationIgnored private var finishTask: Task<Void, Never>?
    @ObservationIgnored private var alertTask: Task<Void, Never>?

    init(defaults: UserDefaults = .standard, alarm: any Alarm = SoundAlarm()) {
        self.defaults = defaults
        self.alarm = alarm
        board = defaults.data(forKey: Self.storageKey)
            .flatMap { try? JSONDecoder().decode(TimerBoard.self, from: $0) } ?? TimerBoard()
    }

    var activity: IslandActivity? {
        if isAlerting { return .timerFinished }
        return board.nearest != nil || board.stopwatch.isRunning ? .timerRunning : nil
    }

    func start() async {
        checkFinished()
    }

    /// Сами таймеры остаются сохранёнными и продолжат отсчёт, когда модуль включат снова.
    func stop() {
        finishTask?.cancel()
        dismissAlert()
    }

    func compactView(_ side: CompactSide) -> AnyView {
        AnyView(TimerCompactView(side: side, module: self))
    }

    func fullView(_ size: FullViewSize) -> AnyView {
        AnyView(TimerFullView(module: self))
    }

    // MARK: - Действия

    func startCountdown() {
        board.start(duration: TimeInterval(minutes * 60), at: .now)
        scheduleFinish()
    }

    func toggle(_ countdown: Countdown) {
        board.toggle(countdown.id, at: .now)
        scheduleFinish()
    }

    func remove(_ countdown: Countdown) {
        board.remove(countdown.id)
        scheduleFinish()
    }

    func toggleStopwatch() {
        board.stopwatch.toggle(at: .now)
    }

    func resetStopwatch() {
        board.stopwatch.reset()
    }

    // MARK: - Окончание

    private func checkFinished() {
        // Меняем board только при необходимости: каждая запись сохраняется на диск.
        var updated = board
        if !updated.takeFinished(at: .now).isEmpty {
            board = updated
            showAlert()
        }
        scheduleFinish()
    }

    /// Ждёт ближайшего окончания. Часы `Task.sleep` идут и во время сна Mac, а если
    /// системное время перевели, `checkFinished` просто назначит новое ожидание.
    private func scheduleFinish() {
        finishTask?.cancel()
        guard let endsAt = board.nearest?.endsAt else { return }
        finishTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(0, endsAt.timeIntervalSinceNow)))
            guard !Task.isCancelled else { return }
            self?.checkFinished()
        }
    }

    private func showAlert() {
        isAlerting = true
        alarm.start()
        alertTask?.cancel()
        alertTask = Task { [weak self] in
            try? await Task.sleep(for: Self.alertDuration)
            guard !Task.isCancelled else { return }
            self?.dismissAlert()
        }
    }

    private func dismissAlert() {
        alertTask?.cancel()
        alarm.stop()
        isAlerting = false
    }

    private func save() {
        defaults.set(try? JSONEncoder().encode(board), forKey: Self.storageKey)
    }
}

@MainActor
protocol Alarm {
    func start()
    func stop()
}

/// Системный звук по кругу, пока показано оповещение.
@MainActor
final class SoundAlarm: Alarm {
    private let sound = NSSound(named: "Glass")

    nonisolated init() {}

    func start() {
        sound?.loops = true
        sound?.play()
    }

    func stop() {
        sound?.stop()
    }
}

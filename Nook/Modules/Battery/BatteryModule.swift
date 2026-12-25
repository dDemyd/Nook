import Foundation
import IOKit.ps
import NookCore
import Observation
import SwiftUI

@MainActor @Observable
final class BatteryModule: PresentableModule {
    private static let alertDuration = Duration.seconds(3)
    private static let largeBlockKey = "batteryShowsLargeBlock"

    let id = ModuleID.battery
    var placement: ModulePlacement { showsLargeBlock ? .sidebar : .badge }
    /// Заряд отдельной колонкой с оставшимся временем, а не строкой у чёлки.
    var showsLargeBlock: Bool {
        didSet { defaults.set(showsLargeBlock, forKey: Self.largeBlockKey) }
    }
    private(set) var problem: String?
    private(set) var activity: IslandActivity?
    private(set) var reading: BatteryReading?

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let read: () -> BatteryReading?
    @ObservationIgnored private var alerts = BatteryAlerts()
    @ObservationIgnored private var runLoopSource: CFRunLoopSource?
    @ObservationIgnored private var dismissTask: Task<Void, Never>?

    init(read: @escaping () -> BatteryReading? = PowerSource.read, defaults: UserDefaults = .standard) {
        self.read = read
        self.defaults = defaults
        showsLargeBlock = defaults.bool(forKey: Self.largeBlockKey)
    }

    func start() async {
        alerts = BatteryAlerts()
        subscribe()
        refresh()
    }

    func stop() {
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .defaultMode)
        }
        runLoopSource = nil
        dismissTask?.cancel()
        activity = nil
    }

    func compactView(_ side: CompactSide) -> AnyView {
        AnyView(BatteryCompactView(side: side, reading: reading, isLow: activity == .lowBattery))
    }

    func fullView(_ size: FullViewSize) -> AnyView {
        AnyView(BatteryFullView(reading: reading, size: size))
    }

    /// Система зовёт это при любом изменении заряда, питания или оценки времени.
    func refresh() {
        reading = read()
        problem = reading == nil ? "Встроенная батарея не найдена" : nil
        guard let reading else { return }

        switch alerts.update(with: reading) {
        case .pluggedIn: show(.charging)
        case .low: show(.lowBattery)
        case nil:
            // Зарядку уже отключили: сообщать о ней больше незачем.
            if activity == .charging, !reading.isPluggedIn { activity = nil }
        }
    }

    private func show(_ activity: IslandActivity) {
        self.activity = activity
        dismissTask?.cancel()
        dismissTask = Task { [weak self] in
            try? await Task.sleep(for: Self.alertDuration)
            guard !Task.isCancelled else { return }
            self?.activity = nil
        }
    }

    private func subscribe() {
        guard runLoopSource == nil else { return }
        // Модуль снимает подписку в stop() и живёт до конца работы приложения.
        let context = Unmanaged.passUnretained(self).toOpaque()
        runLoopSource = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            let module = Unmanaged<BatteryModule>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { module.refresh() }
        }, context)?.takeRetainedValue()
        if let runLoopSource {
            CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .defaultMode)
        }
    }
}

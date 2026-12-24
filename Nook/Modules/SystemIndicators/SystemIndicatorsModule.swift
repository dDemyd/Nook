import AppKit
import NookCore
import Observation
import SwiftUI

@MainActor @Observable
final class SystemIndicatorsModule: PresentableModule, DeviceUsageProvider {
    private static let displayDuration = Duration.milliseconds(1500)
    /// Клавиша или мышь за это время до изменения яркости означают, что её менял человек.
    private static let userActivityWindow: TimeInterval = 1

    let id = ModuleID.systemIndicators
    let placement = ModulePlacement.compactOnly
    let problem: String? = nil
    private(set) var notice: String?
    private(set) var activity: IslandActivity?
    private(set) var indicator: SystemIndicator?
    private(set) var devicesInUse: Set<DeviceInUse> = []

    @ObservationIgnored private let sensors: [any SystemSensor]
    @ObservationIgnored private var tracker = SystemIndicatorTracker()
    @ObservationIgnored private var dismissTask: Task<Void, Never>?
    @ObservationIgnored private var wakeObserver: (any NSObjectProtocol)?

    init(sensors: [any SystemSensor]? = nil) {
        self.sensors = sensors ?? [OutputSensor(), BrightnessSensor(), MicrophoneSensor(), CameraSensor()]
    }

    func start() async {
        tracker = SystemIndicatorTracker()
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.tracker.systemDidWake(at: .now) }
        }
        sensors.forEach { $0.start { [weak self] in self?.handle($0) } }
        notice = sensors.lazy.compactMap(\.problem).first
    }

    func stop() {
        sensors.forEach { $0.stop() }
        wakeObserver.map(NSWorkspace.shared.notificationCenter.removeObserver)
        wakeObserver = nil
        dismissTask?.cancel()
        activity = nil
        devicesInUse = []
    }

    func compactView(_ side: CompactSide) -> AnyView {
        AnyView(SystemIndicatorCompactView(side: side, indicator: indicator))
    }

    func fullView(_ size: FullViewSize) -> AnyView { AnyView(EmptyView()) }

    private func handle(_ event: SystemEvent) {
        switch event {
        case .output(let output):
            show(tracker.update(output: output, at: .now))
        case .brightness(let level):
            show(tracker.update(brightness: level, isUserActive: Self.isUserActive, at: .now))
        case .microphone(let isActive):
            setInUse(.microphone, isActive)
        case .camera(let isActive):
            setInUse(.camera, isActive)
        }
    }

    private func setInUse(_ device: DeviceInUse, _ isActive: Bool) {
        guard devicesInUse.contains(device) != isActive else { return }
        if isActive { devicesInUse.insert(device) } else { devicesInUse.remove(device) }
    }

    private func show(_ new: SystemIndicator?) {
        guard let new else { return }
        indicator = new
        activity = .systemLevel
        dismissTask?.cancel()
        dismissTask = Task { [weak self] in
            try? await Task.sleep(for: Self.displayDuration)
            guard !Task.isCancelled else { return }
            self?.activity = nil
        }
    }

    private static var isUserActive: Bool {
        // Все биты означают «любое событие», отдельной константы в Swift нет.
        guard let anyInput = CGEventType(rawValue: ~0) else { return true }
        let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
        return idle < userActivityWindow
    }
}

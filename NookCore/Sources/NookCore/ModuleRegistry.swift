import Foundation
import Observation

/// Включает и выключает модули и помнит выбор между запусками.
@MainActor @Observable
public final class ModuleRegistry {
    /// Храним выключенные, а не включённые: новый модуль тогда включён сразу.
    private static let disabledKey = "disabledModules"

    private let modules: [ModuleID: any IslandModule]
    private var disabled: Set<String>

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var running: Set<ModuleID> = []
    @ObservationIgnored private var transitions: [ModuleID: Task<Void, Never>] = [:]

    public init(modules: [any IslandModule], defaults: UserDefaults = .standard) {
        self.modules = Dictionary(uniqueKeysWithValues: modules.map { ($0.id, $0) })
        self.defaults = defaults
        disabled = Set(defaults.stringArray(forKey: Self.disabledKey) ?? [])
    }

    public func isEnabled(_ id: ModuleID) -> Bool {
        !disabled.contains(id.rawValue)
    }

    public func setEnabled(_ isEnabled: Bool, for id: ModuleID) {
        guard isEnabled != self.isEnabled(id) else { return }
        if isEnabled {
            disabled.remove(id.rawValue)
        } else {
            disabled.insert(id.rawValue)
        }
        defaults.set(disabled.sorted(), forKey: Self.disabledKey)
        update(id)
    }

    /// `nil`, если такого модуля в приложении ещё нет.
    public func status(of id: ModuleID) -> ModuleStatus? {
        guard let module = modules[id] else { return nil }
        guard isEnabled(id) else { return .disabled }
        return module.problem.map { .unavailable(reason: $0) } ?? .active
    }

    /// Работающие модули в постоянном порядке, для раскрытого островка.
    public var activeModules: [any IslandModule] {
        ModuleID.allCases
            .filter { status(of: $0) == .active }
            .compactMap { modules[$0] }
    }

    public func module(_ id: ModuleID) -> (any IslandModule)? {
        modules[id]
    }

    public var compactSlots: CompactSlots? {
        let activities = Dictionary(uniqueKeysWithValues: activeModules.compactMap { module in
            module.activity.map { (module.id, $0) }
        })
        return ActivityArbiter.slots(for: activities)
    }

    public func startEnabledModules() {
        modules.keys.forEach(update)
    }

    /// Для выхода из приложения: ждать незавершённых запусков уже некогда.
    public func stopAll() {
        transitions.values.forEach { $0.cancel() }
        running.forEach { modules[$0]?.stop() }
        running = []
    }

    /// Приводит модуль к выбранному состоянию. У каждого модуля своя очередь, поэтому
    /// долгий запуск одного не задерживает других, а частые переключения не пересекаются.
    private func update(_ id: ModuleID) {
        guard let module = modules[id] else { return }
        let previous = transitions[id]
        previous?.cancel()
        transitions[id] = Task {
            await previous?.value
            guard !Task.isCancelled, isEnabled(id) != running.contains(id) else { return }
            guard isEnabled(id) else {
                running.remove(id)
                module.stop()
                return
            }
            running.insert(id)
            await module.start()
            // Пока модуль запускался, его переключили: дальше решит следующая задача.
            if Task.isCancelled, running.remove(id) != nil {
                module.stop()
            }
        }
    }

    func waitForTransitions() async {
        for transition in transitions.values {
            await transition.value
        }
    }
}

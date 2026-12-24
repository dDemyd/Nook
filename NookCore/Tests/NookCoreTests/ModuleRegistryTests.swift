import Foundation
import Testing
@testable import NookCore

@MainActor
private final class FakeModule: IslandModule {
    let id: ModuleID
    var problem: String?
    var activity: IslandActivity?
    private(set) var calls: [String] = []
    /// Запуск ждёт отмены, как модуль с открытым запросом разрешения.
    var startHangs = false

    init(_ id: ModuleID) { self.id = id }

    func start() async {
        calls.append("start")
        if startHangs { try? await Task.sleep(for: .seconds(60)) }
    }

    func stop() { calls.append("stop") }
}

@MainActor
struct ModuleRegistryTests {
    private let defaults: UserDefaults

    init() throws {
        let suite = "NookCoreTests.\(UUID().uuidString)"
        defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
    }

    @Test func modulesAreEnabledByDefault() async {
        let battery = FakeModule(.battery)
        let registry = ModuleRegistry(modules: [battery], defaults: defaults)
        registry.startEnabledModules()
        await registry.waitForTransitions()
        #expect(battery.calls == ["start"])
        #expect(registry.status(of: .battery) == .active)
    }

    @Test func disablingStopsOnlyThatModule() async {
        let battery = FakeModule(.battery), timer = FakeModule(.timer)
        let registry = ModuleRegistry(modules: [battery, timer], defaults: defaults)
        registry.startEnabledModules()
        await registry.waitForTransitions()
        registry.setEnabled(false, for: .battery)
        await registry.waitForTransitions()
        #expect(battery.calls == ["start", "stop"])
        #expect(timer.calls == ["start"])
        #expect(registry.status(of: .battery) == .disabled)
        #expect(registry.status(of: .timer) == .active)
    }

    @Test func choiceSurvivesRelaunch() async {
        ModuleRegistry(modules: [FakeModule(.battery)], defaults: defaults).setEnabled(false, for: .battery)

        let battery = FakeModule(.battery)
        let relaunched = ModuleRegistry(modules: [battery], defaults: defaults)
        relaunched.startEnabledModules()
        await relaunched.waitForTransitions()
        #expect(battery.calls.isEmpty)
        #expect(!relaunched.isEnabled(.battery))
    }

    @Test func brokenModuleReportsReasonAndLeavesOthersWorking() async {
        let calendar = FakeModule(.calendar), music = FakeModule(.nowPlaying)
        calendar.problem = "Нет доступа"
        calendar.activity = .timerFinished
        music.activity = .music
        let registry = ModuleRegistry(modules: [calendar, music], defaults: defaults)
        registry.startEnabledModules()
        await registry.waitForTransitions()
        #expect(registry.status(of: .calendar) == .unavailable(reason: "Нет доступа"))
        #expect(registry.status(of: .nowPlaying) == .active)
        #expect(registry.compactSlots == CompactSlots(left: .nowPlaying, right: .nowPlaying))
        #expect(registry.activeModules.map(\.id) == [.nowPlaying])
    }

    @Test func disabledModuleLeavesIsland() {
        let music = FakeModule(.nowPlaying)
        music.activity = .music
        let registry = ModuleRegistry(modules: [music], defaults: defaults)
        registry.setEnabled(false, for: .nowPlaying)
        #expect(registry.compactSlots == nil)
    }

    @Test(.timeLimit(.minutes(1)))
    func hungStartNeitherBlocksOthersNorItsOwnStop() async {
        let calendar = FakeModule(.calendar), battery = FakeModule(.battery)
        calendar.startHangs = true
        let registry = ModuleRegistry(modules: [calendar, battery], defaults: defaults)
        registry.startEnabledModules()
        while calendar.calls.isEmpty || battery.calls.isEmpty { await Task.yield() }

        registry.setEnabled(false, for: .calendar)
        await registry.waitForTransitions()
        #expect(calendar.calls == ["start", "stop"])
    }

    @Test(.timeLimit(.minutes(1)))
    func quickOffAndOnRestartsInterruptedModule() async {
        let calendar = FakeModule(.calendar)
        calendar.startHangs = true
        let registry = ModuleRegistry(modules: [calendar], defaults: defaults)
        registry.startEnabledModules()
        while calendar.calls.isEmpty { await Task.yield() }

        calendar.startHangs = false
        registry.setEnabled(false, for: .calendar)
        registry.setEnabled(true, for: .calendar)
        await registry.waitForTransitions()
        #expect(calendar.calls == ["start", "stop", "start"])
    }

    @Test func stopAllStopsRunningModules() async {
        let battery = FakeModule(.battery), timer = FakeModule(.timer)
        let registry = ModuleRegistry(modules: [battery, timer], defaults: defaults)
        registry.setEnabled(false, for: .timer)
        registry.startEnabledModules()
        await registry.waitForTransitions()
        registry.stopAll()
        #expect(battery.calls == ["start", "stop"])
        #expect(timer.calls.isEmpty)
    }

    @Test func missingModuleHasNoStatus() {
        #expect(ModuleRegistry(modules: [], defaults: defaults).status(of: .shelf) == nil)
    }
}

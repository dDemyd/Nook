import AppKit
import NookCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Остальные модули добавляются сюда по мере готовности.
    let registry = ModuleRegistry(modules: [
        NowPlayingModule(), TimerModule(), BatteryModule(), ShelfModule(), CalendarModule(),
        SystemIndicatorsModule(),
    ])
    private var notchWindowController: NotchWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        notchWindowController = NotchWindowController(registry: registry)
        registry.startEnabledModules()
    }

    func applicationWillTerminate(_ notification: Notification) {
        registry.stopAll()
    }
}

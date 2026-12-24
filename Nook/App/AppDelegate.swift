import AppKit
import NookCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Модули добавляются сюда по мере готовности, начиная с этапа 3.
    let registry = ModuleRegistry(modules: [])
    private var notchWindowController: NotchWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        notchWindowController = NotchWindowController()
        registry.startEnabledModules()
    }

    func applicationWillTerminate(_ notification: Notification) {
        registry.stopAll()
    }
}

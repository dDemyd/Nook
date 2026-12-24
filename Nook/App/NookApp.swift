import SwiftUI

@main
struct NookApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate

    var body: some Scene {
        MenuBarExtra("Nook", systemImage: "rectangle.topthird.inset.filled") {
            MenuBarContent()
        }
        Settings {
            SettingsView(registry: appDelegate.registry)
        }
    }
}

private struct MenuBarContent: View {
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        Button("Настройки…") {
            // У приложения без иконки в Dock окно иначе откроется позади остальных.
            NSApplication.shared.activate(ignoringOtherApps: true)
            openSettings()
        }
        .keyboardShortcut(",")
        Divider()
        Button("Выйти из Nook") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q")
    }
}

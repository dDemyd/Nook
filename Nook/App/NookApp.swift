import SwiftUI

@main
struct NookApp: App {
    var body: some Scene {
        MenuBarExtra("Nook", systemImage: "rectangle.topthird.inset.filled") {
            Button("Выйти из Nook") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q")
        }
    }
}

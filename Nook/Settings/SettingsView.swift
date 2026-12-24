import SwiftUI

/// Переключатели модулей и автозапуск появятся на этапе 2.
struct SettingsView: View {
    var body: some View {
        ContentUnavailableView(
            "Настроек пока нет",
            systemImage: "gearshape",
            description: Text("Здесь будут модули и автозапуск.")
        )
        .frame(width: 420, height: 260)
    }
}

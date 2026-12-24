import Observation
import ServiceManagement

/// Автозапуск. Правду хранит система: пользователь может изменить его и в её настройках.
@MainActor @Observable
final class LoginItem {
    private(set) var status = SMAppService.mainApp.status
    private(set) var errorMessage: String?

    /// «Ждёт разрешения» тоже считаем включённым: приложение уже зарегистрировано.
    var isOn: Bool { status == .enabled || needsApproval }
    var needsApproval: Bool { status == .requiresApproval }

    func refresh() {
        status = SMAppService.mainApp.status
    }

    func setOn(_ isOn: Bool) {
        errorMessage = nil
        do {
            if isOn {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        refresh()
        // Без разрешения пользователя register() бросает ошибку, но это не сбой.
        if needsApproval { errorMessage = nil }
    }

    func openSystemSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}

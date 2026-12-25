import NookCore
import SwiftUI

struct SettingsView: View {
    let registry: ModuleRegistry
    @State private var loginItem = LoginItem()

    var body: some View {
        Form {
            Section("Общие") {
                LoginItemRow(loginItem: loginItem)
            }
            Section("Модули") {
                ForEach(ModuleID.allCases, id: \.self) { id in
                    ModuleRow(id: id, registry: registry)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 460, height: 580)
        .onAppear(perform: loginItem.refresh)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            loginItem.refresh()
        }
    }
}

private struct LoginItemRow: View {
    let loginItem: LoginItem

    var body: some View {
        Toggle(isOn: Binding(get: { loginItem.isOn }, set: loginItem.setOn)) {
            Text("Запускать при входе в систему")
            if let message = loginItem.errorMessage {
                WarningText("Не удалось изменить: \(message)")
            }
        }
        if loginItem.needsApproval {
            LabeledContent {
                Button("Открыть…", action: loginItem.openSystemSettings)
            } label: {
                WarningText("Разрешите автозапуск Nook в системных настройках")
            }
        }
    }
}

private struct ModuleRow: View {
    let id: ModuleID
    let registry: ModuleRegistry

    var body: some View {
        let status = registry.status(of: id)
        Toggle(isOn: Binding(
            get: { status != nil && registry.isEnabled(id) },
            set: { registry.setEnabled($0, for: id) }
        )) {
            Label {
                VStack(alignment: .leading, spacing: 2) {
                    Text(id.title)
                    detail(for: status)
                }
            } icon: {
                Image(systemName: id.symbol)
                    .frame(width: 22)
            }
        }
        .disabled(status == nil)
        if status == .active, let battery = registry.module(id) as? BatteryModule {
            Toggle(isOn: Bindable(battery).showsLargeBlock) {
                Text("Крупный блок заряда")
                Text("С оставшимся временем, вместо строки у чёлки")
                    .font(.caption)
            }
            .padding(.leading, 32)
        }
        if let url = (registry.module(id) as? any PresentableModule)?.problemSettingsURL, registry.isEnabled(id) {
            LabeledContent("Разрешите доступ в системных настройках") {
                Button("Открыть…") { NSWorkspace.shared.open(url) }
            }
            .font(.caption)
        }
    }

    @ViewBuilder
    private func detail(for status: ModuleStatus?) -> some View {
        switch status {
        case nil:
            Text("Появится в следующих версиях").font(.caption).foregroundStyle(.secondary)
        case .unavailable(let reason):
            WarningText(reason)
        case .active, .disabled:
            if status == .active, let notice = registry.module(id)?.notice {
                WarningText(notice)
            } else {
                Text(id.summary).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

private struct WarningText: View {
    private let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Label(text, systemImage: "exclamationmark.triangle.fill")
            .font(.caption)
            .foregroundStyle(.orange)
    }
}

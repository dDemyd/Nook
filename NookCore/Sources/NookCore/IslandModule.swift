/// Модуль островка. О других модулях не знает, с ними работает только `ModuleRegistry`.
@MainActor
public protocol IslandModule: AnyObject {
    var id: ModuleID { get }

    /// Почему модуль сейчас не может работать; `nil`, если всё в порядке.
    /// Может меняться на ходу, например когда отозвали разрешение.
    var problem: String? { get }

    /// Предупреждение для настроек: модуль работает, но не полностью.
    var notice: String? { get }

    /// Что модуль хочет показать в свёрнутом островке. Кратковременные события
    /// модуль убирает сам, вернув `nil`.
    var activity: IslandActivity? { get }

    /// Долгие ожидания должны учитывать отмену задачи: модуль могут выключить до их конца.
    func start() async

    /// Снимает все подписки и завершает процессы. Вызывается и после прерванного `start()`.
    func stop()
}

public extension IslandModule {
    var notice: String? { nil }
}

public enum ModuleStatus: Equatable, Sendable {
    case disabled
    case active
    case unavailable(reason: String)
}

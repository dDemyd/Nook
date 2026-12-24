import NookCore

enum SystemEvent {
    case output(AudioOutput?)
    case brightness(Double)
    case microphone(isActive: Bool)
    case camera(isActive: Bool)
}

/// Следит за одной частью системы. Сразу после запуска сообщает текущее значение.
@MainActor
protocol SystemSensor: AnyObject {
    /// Почему датчик не работает на этом Mac.
    var problem: String? { get }
    func start(_ send: @escaping (SystemEvent) -> Void)
    func stop()
}

extension SystemSensor {
    var problem: String? { nil }
}

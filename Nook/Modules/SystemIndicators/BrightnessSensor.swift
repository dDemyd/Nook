import AppKit

/// Яркость встроенного экрана. Открытого способа узнать её нет, поэтому функции берём из
/// системной библиотеки во время работы: если их уберут, пропадёт только этот индикатор.
@MainActor
final class BrightnessSensor: SystemSensor {
    private typealias GetBrightness = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias Register = @convention(c) (
        CGDirectDisplayID, UnsafeRawPointer?, CFNotificationCallback
    ) -> Int32

    private struct Functions {
        let getBrightness: GetBrightness
        let register: Register

        init?() {
            let path = "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices"
            guard let library = dlopen(path, RTLD_LAZY),
                  let getBrightness = dlsym(library, "DisplayServicesGetBrightness"),
                  let register = dlsym(library, "DisplayServicesRegisterForBrightnessChangeNotifications")
            else { return nil }
            self.getBrightness = unsafeBitCast(getBrightness, to: GetBrightness.self)
            self.register = unsafeBitCast(register, to: Register.self)
        }
    }

    private let functions = Functions()
    private var send: ((SystemEvent) -> Void)?
    /// Подписка на экран одна на всё время работы: лишние уведомления отсекает `send`.
    private var registered: Set<CGDirectDisplayID> = []
    private var screenObserver: (any NSObjectProtocol)?

    var problem: String? {
        functions == nil ? "Яркость в этой версии macOS недоступна, остальное работает" : nil
    }

    func start(_ send: @escaping (SystemEvent) -> Void) {
        self.send = send
        // Встроенный экран пропадает, пока крышка закрыта.
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.update() }
        }
        update()
    }

    func stop() {
        send = nil
        screenObserver.map(NotificationCenter.default.removeObserver)
        screenObserver = nil
    }

    private func update() {
        guard let send, let functions, let display = Self.builtInDisplay else { return }
        if registered.insert(display).inserted {
            _ = functions.register(display, Unmanaged.passUnretained(self).toOpaque(), Self.callback)
        }
        var level: Float = 0
        guard functions.getBrightness(display, &level) == 0 else { return }
        send(.brightness(Double(level)))
    }

    private static var builtInDisplay: CGDirectDisplayID? {
        NSScreen.screens
            .compactMap { $0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID }
            .first { CGDisplayIsBuiltin($0) != 0 }
    }

    // Приходит в фоновом потоке. Датчик живёт до конца работы приложения.
    private static let callback: CFNotificationCallback = { _, observer, _, _, info in
        guard let observer else { return }
        let sensor = Unmanaged<BrightnessSensor>.fromOpaque(observer).takeUnretainedValue()
        // Автояркость присылает десятки уведомлений в секунду. Значение уже в них,
        // а запрос к системе на каждое заметно грузил бы процессор.
        let level = (info as NSDictionary?)?["value"] as? Double
        Task { @MainActor in
            if let level { sensor.send?(.brightness(level)) } else { sensor.update() }
        }
    }
}

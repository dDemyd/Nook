import CoreMediaIO
import Foundation

/// Смотрит, включена ли камера в любой программе. Само изображение не читает,
/// поэтому разрешение на камеру не нужно.
@MainActor
final class CameraSensor: SystemSensor {
    private static let system = CMIOObjectID(kCMIOObjectSystemObject)
    private static let deviceList = address(kCMIOHardwarePropertyDevices)
    private static let isRunning = address(kCMIODevicePropertyDeviceIsRunningSomewhere)

    private var send: (SystemEvent) -> Void = { _ in }
    private var cameras: [CMIOObjectID] = []
    private var isStarted = false

    func start(_ send: @escaping (SystemEvent) -> Void) {
        self.send = send
        isStarted = true
        listen(Self.system, Self.deviceList)
        update()
    }

    func stop() {
        isStarted = false
        unlisten(Self.system, Self.deviceList)
        cameras.forEach { unlisten($0, Self.isRunning) }
        cameras = []
        send = { _ in }
    }

    private func update() {
        guard isStarted else { return }
        let current = Self.cameras()
        if current != cameras {
            cameras.forEach { unlisten($0, Self.isRunning) }
            current.forEach { listen($0, Self.isRunning) }
            cameras = current
        }
        send(.camera(isActive: current.contains(where: Self.isRunning)))
    }

    // MARK: - CoreMediaIO

    private static func address(_ selector: Int) -> CMIOObjectPropertyAddress {
        CMIOObjectPropertyAddress(
            mSelector: CMIOObjectPropertySelector(selector),
            mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeGlobal),
            mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementMain)
        )
    }

    private static func cameras() -> [CMIOObjectID] {
        var address = deviceList
        var size: UInt32 = 0
        guard CMIOObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr else { return [] }
        let stride = MemoryLayout<CMIOObjectID>.size
        var cameras = [CMIOObjectID](repeating: 0, count: Int(size) / stride)
        var used: UInt32 = 0
        guard CMIOObjectGetPropertyData(system, &address, 0, nil, size, &used, &cameras) == noErr else { return [] }
        return Array(cameras.prefix(Int(used) / stride))
    }

    private static func isRunning(_ camera: CMIOObjectID) -> Bool {
        var address = isRunning
        var value: UInt32 = 0
        var used: UInt32 = 0
        let size = UInt32(MemoryLayout<UInt32>.size)
        return CMIOObjectGetPropertyData(camera, &address, 0, nil, size, &used, &value) == noErr && value != 0
    }

    private var context: UnsafeMutableRawPointer { Unmanaged.passUnretained(self).toOpaque() }

    private func listen(_ object: CMIOObjectID, _ address: CMIOObjectPropertyAddress) {
        var address = address
        CMIOObjectAddPropertyListener(object, &address, Self.callback, context)
    }

    private func unlisten(_ object: CMIOObjectID, _ address: CMIOObjectPropertyAddress) {
        var address = address
        CMIOObjectRemovePropertyListener(object, &address, Self.callback, context)
    }

    // Датчик живёт до конца работы приложения, поэтому ссылка на него всегда верна.
    private static let callback: CMIOObjectPropertyListenerProc = { _, _, _, context in
        guard let context else { return noErr }
        let sensor = Unmanaged<CameraSensor>.fromOpaque(context).takeUnretainedValue()
        Task { @MainActor in sensor.update() }
        return noErr
    }
}

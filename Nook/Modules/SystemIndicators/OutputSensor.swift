import AudioToolbox
import CoreAudio
import NookCore

/// Громкость и устройство, на которое идёт звук.
@MainActor
final class OutputSensor: SystemSensor {
    private static let volume = kAudioHardwareServiceDeviceProperty_VirtualMainVolume

    private var send: (SystemEvent) -> Void = { _ in }
    private var device = AudioObjectID(kAudioObjectUnknown)
    private lazy var systemListeners = AudioListeners { [weak self] in self?.update() }
    private lazy var deviceListeners = AudioListeners { [weak self] in self?.update() }

    func start(_ send: @escaping (SystemEvent) -> Void) {
        self.send = send
        systemListeners.add(.system, kAudioHardwarePropertyDefaultOutputDevice)
        update()
    }

    func stop() {
        systemListeners.removeAll()
        deviceListeners.removeAll()
        device = AudioObjectID(kAudioObjectUnknown)
        send = { _ in }
    }

    private func update() {
        let current = AudioObjectID.system.value(
            kAudioHardwarePropertyDefaultOutputDevice, default: AudioObjectID(kAudioObjectUnknown)
        ) ?? AudioObjectID(kAudioObjectUnknown)
        if current != device {
            device = current
            deviceListeners.removeAll()
            guard current != kAudioObjectUnknown else { return send(.output(nil)) }
            for property in [Self.volume, kAudioDevicePropertyMute, kAudioDevicePropertyDataSource] {
                deviceListeners.add(current, property, scope: kAudioDevicePropertyScopeOutput)
            }
        }
        send(.output(current == kAudioObjectUnknown ? nil : AudioOutput(device: current)))
    }
}

private extension AudioOutput {
    @MainActor
    init(device: AudioObjectID) {
        let scope = kAudioDevicePropertyScopeOutput
        self.init(
            id: device,
            kind: Kind(device: device),
            volume: device.value(
                kAudioHardwareServiceDeviceProperty_VirtualMainVolume, scope: scope, default: Float32(0)
            ).map(Double.init),
            isMuted: device.value(kAudioDevicePropertyMute, scope: scope, default: UInt32(0)) == 1
        )
    }
}

private extension AudioOutput.Kind {
    init(device: AudioObjectID) {
        let terminals = device.objects(kAudioDevicePropertyStreams, scope: kAudioDevicePropertyScopeOutput)
            .compactMap { $0.value(kAudioStreamPropertyTerminalType, default: UInt32(0)) }
        if terminals.contains(kAudioStreamTerminalTypeHeadphones) {
            self = .headphones
            return
        }
        switch device.value(kAudioDevicePropertyTransportType, default: UInt32(0)) {
        case kAudioDeviceTransportTypeBuiltIn: self = .speakers
        // Колонку от наушников Bluetooth не отличает, наушники вероятнее.
        case kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE: self = .headphones
        default: self = .other
        }
    }
}

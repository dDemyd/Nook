import CoreAudio

/// Смотрит, записывает ли звук хоть один процесс. По самому устройству этого не понять:
/// гарнитура считается занятой и тогда, когда на ней просто играет музыка.
@MainActor
final class MicrophoneSensor: SystemSensor {
    private var send: (SystemEvent) -> Void = { _ in }
    private var processes: [AudioObjectID] = []
    private lazy var listListeners = AudioListeners { [weak self] in self?.update() }
    private lazy var processListeners = AudioListeners { [weak self] in self?.update() }

    func start(_ send: @escaping (SystemEvent) -> Void) {
        self.send = send
        listListeners.add(.system, kAudioHardwarePropertyProcessObjectList)
        update()
    }

    func stop() {
        listListeners.removeAll()
        processListeners.removeAll()
        processes = []
        send = { _ in }
    }

    private func update() {
        let current = AudioObjectID.system.objects(kAudioHardwarePropertyProcessObjectList)
        if current != processes {
            processes = current
            processListeners.removeAll()
            current.forEach { processListeners.add($0, kAudioProcessPropertyIsRunningInput) }
        }
        send(.microphone(isActive: current.contains {
            $0.value(kAudioProcessPropertyIsRunningInput, default: UInt32(0)) == 1
        }))
    }
}

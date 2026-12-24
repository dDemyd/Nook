import CoreAudio
import Foundation

extension AudioObjectID {
    static let system = AudioObjectID(kAudioObjectSystemObject)

    func value<Value: BitwiseCopyable>(
        _ selector: AudioObjectPropertySelector, scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
        default initial: Value
    ) -> Value? {
        var address = AudioObjectPropertyAddress(selector, scope)
        var value = initial
        var size = UInt32(MemoryLayout<Value>.size)
        let status = AudioObjectGetPropertyData(self, &address, 0, nil, &size, &value)
        return status == noErr ? value : nil
    }

    func objects(
        _ selector: AudioObjectPropertySelector, scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal
    ) -> [AudioObjectID] {
        var address = AudioObjectPropertyAddress(selector, scope)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(self, &address, 0, nil, &size) == noErr else { return [] }
        var objects = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(self, &address, 0, nil, &size, &objects) == noErr else { return [] }
        // Между двумя вызовами список мог стать короче.
        return Array(objects.prefix(Int(size) / MemoryLayout<AudioObjectID>.size))
    }
}

extension AudioObjectPropertyAddress {
    init(
        _ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal
    ) {
        self.init(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }
}

/// Подписки на свойства CoreAudio. Владелец должен жить до конца работы приложения:
/// уведомление может прийти и сразу после отписки.
@MainActor
final class AudioListeners {
    private var active: [(object: AudioObjectID, address: AudioObjectPropertyAddress)] = []
    private let onChange: () -> Void

    init(onChange: @escaping () -> Void) {
        self.onChange = onChange
    }

    func add(
        _ object: AudioObjectID, _ selector: AudioObjectPropertySelector,
        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal
    ) {
        var address = AudioObjectPropertyAddress(selector, scope)
        guard AudioObjectAddPropertyListener(object, &address, Self.callback, context) == noErr else { return }
        active.append((object, address))
    }

    func removeAll() {
        for (object, address) in active {
            var address = address
            AudioObjectRemovePropertyListener(object, &address, Self.callback, context)
        }
        active = []
    }

    private var context: UnsafeMutableRawPointer { Unmanaged.passUnretained(self).toOpaque() }

    // Функция, а не блок: блок из Swift каждый раз новый, и отписаться им нельзя.
    private static let callback: AudioObjectPropertyListenerProc = { _, _, _, context in
        guard let context else { return noErr }
        let listeners = Unmanaged<AudioListeners>.fromOpaque(context).takeUnretainedValue()
        Task { @MainActor in listeners.onChange() }
        return noErr
    }
}

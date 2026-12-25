import Foundation

/// Откуда берутся сведения о музыке и куда уходят команды.
@MainActor
public protocol NowPlayingProvider: AnyObject {
    /// - Parameters:
    ///   - onUpdate: все плееры, о которых известно провайдеру; пусто, если ничего не играет.
    ///   - onFailure: провайдер больше не может работать.
    func start(onUpdate: @escaping ([Playback]) -> Void, onFailure: @escaping () -> Void)
    func stop()
    func send(_ command: PlaybackCommand, to playerID: String)
}

/// Берёт данные у основного провайдера, а если тот сломался, переходит на запасной.
/// Одновременно они не работают, поэтому один трек не может прийти дважды.
@MainActor
public final class NowPlayingCenter {
    public private(set) var playback: Playback?
    public private(set) var usesFallback = false
    public var onChange: () -> Void = {}

    private let primary: any NowPlayingProvider
    private let fallback: any NowPlayingProvider
    private var selector = SourceSelector()

    public init(primary: any NowPlayingProvider, fallback: any NowPlayingProvider) {
        self.primary = primary
        self.fallback = fallback
    }

    public func start() {
        usesFallback = false
        primary.start(
            onUpdate: { [weak self] in self?.update($0) },
            onFailure: { [weak self] in self?.switchToFallback() }
        )
    }

    public func stop() {
        primary.stop()
        fallback.stop()
        selector = SourceSelector()
        playback = nil
    }

    public func send(_ command: PlaybackCommand) {
        guard let playback else { return }
        if case .seek(let position) = command {
            // Ответа плеера не ждём, иначе полоска на миг вернулась бы на старое место.
            self.playback = playback.sought(to: position, at: .now)
            onChange()
        }
        (usesFallback ? fallback : primary).send(command, to: playback.playerID)
    }

    private func switchToFallback() {
        guard !usesFallback else { return }
        primary.stop()
        usesFallback = true
        update([])
        fallback.start(onUpdate: { [weak self] in self?.update($0) }, onFailure: {})
    }

    private func update(_ playbacks: [Playback]) {
        let now = Date.now
        playback = selector.select(from: playbacks, at: now)?.continuing(playback, at: now)
        onChange()
    }
}

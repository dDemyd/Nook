import AppKit
import NookCore

/// Запасной источник: Music и Spotify через AppleScript. Скрипты выполняет `osascript`,
/// чтобы запрос разрешения и медленный плеер не останавливали островок.
@MainActor
final class ScriptProvider: NowPlayingProvider {
    private var playbacks: [ScriptablePlayer: Playback] = [:]
    private var refreshes: [ScriptablePlayer: Task<Void, Never>] = [:]
    /// Плееры, которые изменились, пока выполнялся предыдущий запрос.
    private var outdated: Set<ScriptablePlayer> = []
    private var observers: [(center: NotificationCenter, token: any NSObjectProtocol)] = []
    private var onUpdate: ([Playback]) -> Void = { _ in }

    func start(onUpdate: @escaping ([Playback]) -> Void, onFailure: @escaping () -> Void) {
        self.onUpdate = onUpdate
        for player in ScriptablePlayer.allCases {
            observe(DistributedNotificationCenter.default(), .init(player.changeNotification)) { [weak self] in
                self?.refresh(player)
            }
            refresh(player)
        }
        observe(NSWorkspace.shared.notificationCenter, NSWorkspace.didTerminateApplicationNotification) {
            [weak self] in self?.removeClosedPlayers()
        }
    }

    func stop() {
        observers.forEach { $0.center.removeObserver($0.token) }
        observers = []
        refreshes.values.forEach { $0.cancel() }
        refreshes = [:]
        outdated = []
        playbacks = [:]
        onUpdate = { _ in }
    }

    func send(_ command: PlaybackCommand, to playerID: String) {
        guard let player = ScriptablePlayer(rawValue: playerID), player.isRunning else { return }
        Task { [weak self] in
            _ = await Self.run(player.commandScript(command))
            // О смене трека и паузе плеер сообщает сам, а о перемотке нет.
            if case .seek = command { self?.refresh(player) }
        }
    }

    private func observe(
        _ center: NotificationCenter, _ name: Notification.Name, _ action: @escaping @MainActor () -> Void
    ) {
        let token = center.addObserver(forName: name, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated(action)
        }
        observers.append((center, token))
    }

    /// Обращение к закрытому плееру запустило бы его, поэтому сначала проверяем, что он открыт.
    private func refresh(_ player: ScriptablePlayer) {
        guard player.isRunning else { return }
        guard refreshes[player] == nil else {
            outdated.insert(player)
            return
        }
        refreshes[player] = Task { [weak self] in
            let state = await Self.state(of: player)
            guard !Task.isCancelled, let self else { return }
            refreshes[player] = nil
            playbacks[player] = player.isRunning ? state : nil
            onUpdate(Array(playbacks.values))
            if outdated.remove(player) != nil { refresh(player) }
        }
    }

    private func removeClosedPlayers() {
        let open = playbacks.filter { $0.key.isRunning }
        guard open.count != playbacks.count else { return }
        playbacks = open
        onUpdate(Array(open.values))
    }

    private static func state(of player: ScriptablePlayer) async -> Playback? {
        guard let reply = await run(player.stateScript),
              let (state, artworkURL) = PlayerReply.playback(from: reply, player: player, at: .now)
        else { return nil }
        var playback = state
        switch player {
        case .music:
            playback.artwork = await run(ScriptablePlayer.musicArtworkScript).flatMap(PlayerReply.artwork)
        case .spotify:
            if let artworkURL { playback.artwork = try? await URLSession.shared.data(from: artworkURL).0 }
        }
        return playback
    }

    private static func run(_ script: String) async -> String? {
        await Subprocess.output(of: "/usr/bin/osascript", ["-e", script])
    }
}

private extension ScriptablePlayer {
    var isRunning: Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: rawValue).isEmpty
    }
}

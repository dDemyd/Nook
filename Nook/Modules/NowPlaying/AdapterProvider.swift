import Foundation
import NookCore
import os

/// Любой источник звука в системе. С macOS 15.4 эти сведения доступны только процессам
/// Apple, поэтому библиотеку адаптера загружает системный `/usr/bin/perl`.
@MainActor
final class AdapterProvider: NowPlayingProvider {
    private nonisolated static let perl = "/usr/bin/perl"
    private static let restartDelay = Duration.seconds(1)

    private let script: String
    private let framework: String
    private let testClient: String
    private var task: Task<Void, Never>?
    private var process: Process?

    init(bundle: Bundle = .main) {
        let contents = bundle.bundleURL.appending(path: "Contents")
        script = contents.appending(path: "Resources/mediaremote-adapter.pl").path
        framework = contents.appending(path: "Frameworks/MediaRemoteAdapter.framework").path
        testClient = contents.appending(path: "Helpers/MediaRemoteAdapterTestClient").path
    }

    func start(onUpdate: @escaping ([Playback]) -> Void, onFailure: @escaping () -> Void) {
        task = Task { [weak self] in
            guard let test = self?.testArguments else { return }
            // Без этой проверки закрытый системой доступ выглядел бы как «ничего не играет».
            let works = await Subprocess.output(of: Self.perl, test) != nil
            var limiter = RestartLimiter()
            while works, !Task.isCancelled {
                await self?.stream(onUpdate)
                guard !Task.isCancelled else { return }
                onUpdate([])
                guard limiter.allowsRestart(at: .now) else { break }
                try? await Task.sleep(for: Self.restartDelay)
            }
            if !Task.isCancelled { onFailure() }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
        process?.terminate()
        process = nil
    }

    func send(_ command: PlaybackCommand, to playerID: String) {
        let arguments = if case .seek(let position) = command {
            ["seek", "\(Int(position * 1_000_000))"]
        } else {
            ["send", "\(command.mediaRemoteID)"]
        }
        try? Subprocess.make(Self.perl, [script, framework] + arguments).run()
    }

    private var testArguments: [String] { [script, framework, testClient, "test"] }

    /// Возвращается, когда процесс завершился.
    private func stream(_ onUpdate: ([Playback]) -> Void) async {
        // --no-diff: каждая строка самодостаточна, состояние между ними хранить не нужно.
        let process = Subprocess.make(
            Self.perl, [script, framework, "stream", "--no-diff", "--micros", "--debounce=100"]
        )
        let pipe = Pipe()
        process.standardOutput = pipe
        guard (try? process.run()) != nil else { return }
        self.process = process
        for await update in Self.updates(from: pipe.fileHandleForReading) {
            onUpdate(update.playback.map { [$0] } ?? [])
        }
    }

    /// Разбирает вывод вне главного потока: строка с обложкой занимает сотни килобайт.
    private nonisolated static func updates(from handle: FileHandle) -> AsyncStream<AdapterUpdate> {
        AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let buffer = OSAllocatedUnfairLock(initialState: LineBuffer())
            handle.readabilityHandler = { handle in
                let chunk = handle.availableData
                guard !chunk.isEmpty else {
                    handle.readabilityHandler = nil
                    continuation.finish()
                    return
                }
                for line in buffer.withLock({ $0.append(chunk) }) {
                    if let update = AdapterUpdate(line: line, receivedAt: .now) { continuation.yield(update) }
                }
            }
        }
    }
}

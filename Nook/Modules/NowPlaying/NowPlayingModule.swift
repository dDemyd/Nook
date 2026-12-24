import ImageIO
import NookCore
import Observation
import SwiftUI

@MainActor @Observable
final class NowPlayingModule: PresentableModule {
    /// Между треками плееры ненадолго замолкают. Если убирать музыку сразу,
    /// островок схлопывался бы и раскрывался при каждой смене трека.
    private static let settleDelay = Duration.seconds(2)
    private nonisolated static let artworkPixels = 160

    let id = ModuleID.nowPlaying
    let placement = ModulePlacement.page
    let problem: String? = nil
    private(set) var notice: String?
    private(set) var activity: IslandActivity?
    private(set) var playback: Playback?
    private(set) var artwork: CGImage?

    @ObservationIgnored private let center: NowPlayingCenter
    @ObservationIgnored private var settleTask: Task<Void, Never>?
    @ObservationIgnored private var artworkTask: Task<Void, Never>?
    @ObservationIgnored private var artworkData: Data?

    init(primary: any NowPlayingProvider = AdapterProvider(), fallback: any NowPlayingProvider = ScriptProvider()) {
        center = NowPlayingCenter(primary: primary, fallback: fallback)
        center.onChange = { [weak self] in self?.update() }
    }

    func start() async {
        center.start()
    }

    func stop() {
        center.stop()
        settleTask?.cancel()
        settleTask = nil
        notice = nil
        activity = nil
        playback = nil
        showArtwork(nil)
    }

    func send(_ command: PlaybackCommand) {
        center.send(command)
    }

    func compactView(_ side: CompactSide) -> AnyView {
        AnyView(NowPlayingCompactView(side: side, module: self))
    }

    func fullView(_ size: FullViewSize) -> AnyView {
        AnyView(NowPlayingFullView(module: self))
    }

    private func update() {
        notice = center.usesFallback
            ? "Универсальный режим недоступен: видны только Музыка и Spotify, нужно разрешение «Автоматизация»"
            : nil
        if let current = center.playback {
            playback = current
            showArtwork(current.artwork)
        }
        if center.playback?.isPlaying == true {
            settleTask?.cancel()
            settleTask = nil
            activity = .music
        } else if settleTask == nil {
            settleTask = Task { [weak self] in
                try? await Task.sleep(for: Self.settleDelay)
                guard !Task.isCancelled else { return }
                self?.settle()
            }
        }
    }

    /// Музыка действительно остановилась, это не пауза между треками.
    private func settle() {
        settleTask = nil
        activity = nil
        guard center.playback == nil else { return }
        playback = nil
        showArtwork(nil)
    }

    private func showArtwork(_ data: Data?) {
        guard data != artworkData else { return }
        artworkData = data
        artworkTask?.cancel()
        artworkTask = Task { [weak self] in
            // Обложка нового трека приходит чуть позже названия: до неё держим прежнюю.
            if data == nil { try? await Task.sleep(for: .seconds(1)) }
            let image = await Self.thumbnail(from: data)
            guard !Task.isCancelled else { return }
            self?.artwork = image
        }
    }

    @concurrent
    private static func thumbnail(from data: Data?) async -> CGImage? {
        guard let data, let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: artworkPixels,
        ] as CFDictionary)
    }
}

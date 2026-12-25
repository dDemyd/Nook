import ImageIO
import NookCore
import Observation
import SwiftUI

struct Cover {
    var image: CGImage?
    /// Цвет обложки; `nil`, если она бесцветная.
    var tint: CGColor?
    /// Обложка прошлого трека: её видно в начале переворота.
    var previousImage: CGImage?
    /// Сколько раз обложка сменилась вместе с треком.
    var flips = 0
}

@MainActor @Observable
final class NowPlayingModule: PresentableModule {
    /// Между треками плееры ненадолго замолкают. Если убирать музыку сразу,
    /// островок схлопывался бы и раскрывался при каждой смене трека.
    private static let settleDelay = Duration.seconds(2)
    /// Обложка нового трека часто приходит чуть позже названия.
    private static let artworkDelay = Duration.milliseconds(600)
    private nonisolated static let artworkPixels = 160

    let id = ModuleID.nowPlaying
    let placement = ModulePlacement.page
    let problem: String? = nil
    private(set) var notice: String?
    private(set) var activity: IslandActivity?
    private(set) var playback: Playback?
    private(set) var cover = Cover()

    @ObservationIgnored private let center: NowPlayingCenter
    @ObservationIgnored private var settleTask: Task<Void, Never>?
    @ObservationIgnored private var artworkTask: Task<Void, Never>?
    @ObservationIgnored private var artworkData: Data?
    /// Название трека, чья обложка показана или загружается.
    @ObservationIgnored private var coverTitle: String?
    @ObservationIgnored private var needsFlip = false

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
        clearCover()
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
            showCover(current.artwork, title: current.title)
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
        clearCover()
    }

    private func clearCover() {
        artworkTask?.cancel()
        artworkData = nil
        coverTitle = nil
        needsFlip = false
        cover = Cover()
    }

    private func showCover(_ data: Data?, title: String) {
        let isNewTrack = title != coverTitle
        guard isNewTrack || data != artworkData else { return }
        // Пока обложка та же или её нет, настоящая может быть ещё в пути: держим прежнюю.
        let mayArriveLater = data == nil || data == artworkData
        // Первую обложку показываем сразу, переворачивать ещё нечего.
        if isNewTrack, coverTitle != nil { needsFlip = true }
        coverTitle = title
        artworkData = data
        artworkTask?.cancel()
        artworkTask = Task { [weak self] in
            if mayArriveLater { try? await Task.sleep(for: Self.artworkDelay) }
            let loaded = await Self.load(data)
            guard !Task.isCancelled else { return }
            self?.replaceCover(image: loaded.image, tint: loaded.tint)
        }
    }

    private func replaceCover(image: CGImage?, tint: CGColor?) {
        if needsFlip {
            cover.previousImage = cover.image
            cover.flips += 1
        }
        needsFlip = false
        cover.image = image
        cover.tint = tint
    }

    @concurrent
    private static func load(_ data: Data?) async -> (image: CGImage?, tint: CGColor?) {
        guard let image = thumbnail(from: data) else { return (nil, nil) }
        return (image, ArtworkTint.color(of: image))
    }

    private nonisolated static func thumbnail(from data: Data?) -> CGImage? {
        guard let data, let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: artworkPixels,
        ] as CFDictionary)
    }
}

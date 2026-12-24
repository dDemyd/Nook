import AppKit
import NookCore
import Observation
import QuickLookThumbnailing
import SwiftUI

@MainActor @Observable
final class ShelfModule: PresentableModule, FileDropReceiver {
    nonisolated static let thumbnailSize: CGFloat = 48

    let id = ModuleID.shelf
    let placement = ModulePlacement.page
    let problem: String? = nil
    let activity: IslandActivity? = nil
    var isDropTargeted = false
    private(set) var items: [ShelfItem] = []
    /// Файлы, которые программа-источник ещё не дописала.
    private(set) var pendingCount = 0
    private(set) var errorMessage: String?

    @ObservationIgnored private let store: ShelfStore

    init(store: ShelfStore = .standard) {
        self.store = store
    }

    func start() async {
        refresh()
    }

    /// Содержимое остаётся на диске и вернётся, когда модуль включат снова.
    func stop() {
        isDropTargeted = false
        items = []
    }

    func compactView(_ side: CompactSide) -> AnyView { AnyView(EmptyView()) }

    func fullView(_ size: FullViewSize) -> AnyView { AnyView(ShelfFullView(module: self)) }

    // MARK: - Содержимое

    func refresh() {
        store.refresh()
        items = store.items
    }

    func remove(_ item: ShelfItem) {
        perform("Не удалось убрать файл") { try store.remove(item.id) }
    }

    func clear() {
        perform("Не удалось очистить полку") { try store.clear() }
    }

    private func perform(_ failure: String, _ action: () throws -> Void) {
        errorMessage = nil
        do { try action() } catch { errorMessage = failure }
        items = store.items
    }

    // MARK: - Приём файлов

    func canReceive(_ pasteboard: NSPasteboard) -> Bool {
        DroppedFiles.areContained(in: pasteboard)
    }

    func receive(_ pasteboard: NSPasteboard) -> Bool {
        let urls = DroppedFiles.urls(in: pasteboard)
        guard urls.isEmpty else {
            perform("Не удалось добавить файл") { try urls.reversed().forEach(store.add) }
            return true
        }
        let promises = DroppedFiles.promises(in: pasteboard)
        promises.forEach(receive)
        return !promises.isEmpty
    }

    private func receive(_ promise: NSFilePromiseReceiver) {
        let folder = FileManager.default.temporaryDirectory.appending(path: "Nook-\(UUID().uuidString)")
        perform("Не удалось получить файл") {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            pendingCount += DroppedFiles.receive(promise, into: folder) { [weak self] in
                self?.finishReceiving($0, from: folder)
            }
        }
    }

    private func finishReceiving(_ result: Result<URL, any Error>, from folder: URL) {
        pendingCount = max(0, pendingCount - 1)
        perform("Не удалось получить файл") { try store.adopt(result.get()) }
        // Обещание может дать несколько файлов: папку убираем после последнего.
        if (try? FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty) == true {
            try? FileManager.default.removeItem(at: folder)
        }
    }

    @concurrent
    static func thumbnail(for url: URL) async -> CGImage? {
        let request = QLThumbnailGenerator.Request(
            fileAt: url, size: CGSize(width: thumbnailSize, height: thumbnailSize),
            scale: 2, representationTypes: .all
        )
        return try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request).cgImage
    }
}

private extension ShelfStore {
    static var standard: ShelfStore {
        ShelfStore(directory: .applicationSupportDirectory.appending(path: "Nook/Shelf")) {
            // Не удаляем насовсем: у файла из браузера другой копии может не быть.
            try FileManager.default.trashItem(at: $0, resultingItemURL: nil)
        }
    }
}

import AppKit

/// Файлы, которые перетаскивает другая программа. Finder отдаёт сами файлы, а браузеры
/// и Почта только обещания: файл они создают уже после того, как его отпустили.
@MainActor
enum DroppedFiles {
    static let types = [NSPasteboard.PasteboardType.fileURL]
        + NSFilePromiseReceiver.readableDraggedTypes.map { NSPasteboard.PasteboardType($0) }

    private static let filesOnly: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
    /// Запись обещанного файла может занять время, главный поток её не ждёт.
    private static let queue = OperationQueue()

    static func areContained(in pasteboard: NSPasteboard) -> Bool {
        pasteboard.canReadObject(forClasses: [NSURL.self], options: filesOnly)
            || pasteboard.canReadObject(forClasses: [NSFilePromiseReceiver.self])
    }

    static func urls(in pasteboard: NSPasteboard) -> [URL] {
        pasteboard.readObjects(forClasses: [NSURL.self], options: filesOnly) as? [URL] ?? []
    }

    static func promises(in pasteboard: NSPasteboard) -> [NSFilePromiseReceiver] {
        pasteboard.readObjects(forClasses: [NSFilePromiseReceiver.self]) as? [NSFilePromiseReceiver] ?? []
    }

    /// Просит создать обещанные файлы в папке и сообщает о каждом.
    /// - Returns: сколько файлов ожидать.
    static func receive(
        _ promise: NSFilePromiseReceiver, into folder: URL,
        completion: @escaping @MainActor @Sendable (Result<URL, any Error>) -> Void
    ) -> Int {
        promise.receivePromisedFiles(
            atDestination: folder, options: [:], operationQueue: queue, reader: reader(completion)
        )
        return promise.fileNames.count
    }

    /// Вызывается в фоновой очереди, поэтому замыкание создаём вне главного потока.
    private nonisolated static func reader(
        _ completion: @escaping @MainActor @Sendable (Result<URL, any Error>) -> Void
    ) -> @Sendable (URL, (any Error)?) -> Void {
        { url, error in
            let result: Result<URL, any Error> = error.map { .failure($0) } ?? .success(url)
            Task { @MainActor in completion(result) }
        }
    }
}

import Foundation

public struct ShelfItem: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let name: String
    /// `nil`, если файл удалили или его диск отключён.
    public let url: URL?
    /// Файл лежит в папке Nook, оригинала на диске нет.
    public let isCopy: Bool
}

/// Содержимое полки на диске. Файлы пользователя хранит ссылками и никогда не меняет,
/// а собственные копии держит только для файлов, у которых нет постоянного места.
public final class ShelfStore {
    private struct Record: Codable {
        let id: UUID
        var name: String
        /// Закладка находит файл и после перемещения. `nil` у собственных копий.
        var bookmark: Data?
    }

    /// Новые в начале.
    public private(set) var items: [ShelfItem] = []

    private let directory: URL
    private let discard: (URL) throws -> Void
    private var records: [Record]

    private var index: URL { directory.appending(path: "items.json") }

    /// - Parameter discard: как избавляться от собственных копий.
    public init(directory: URL, discard: @escaping (URL) throws -> Void) {
        self.directory = directory
        self.discard = discard
        records = (try? JSONDecoder().decode(
            [Record].self, from: Data(contentsOf: directory.appending(path: "items.json"))
        )) ?? []
        refresh()
    }

    /// Заново находит файлы: их могли переместить, переименовать или удалить.
    public func refresh() {
        var hasChanges = false
        items = records.indices.map { position in
            let url = locate(&records[position], hasChanges: &hasChanges)
            let record = records[position]
            return ShelfItem(id: record.id, name: record.name, url: url, isCopy: record.bookmark == nil)
        }
        if hasChanges { try? save() }
    }

    /// Кладёт на полку файл с диска. У временных файлов постоянного места нет, их копируем.
    public func add(_ url: URL) throws {
        guard !Self.isTemporary(url) else {
            return try addCopy(named: url.lastPathComponent) { try FileManager.default.copyItem(at: url, to: $0) }
        }
        let path = url.standardizedFileURL.path
        guard !items.contains(where: { $0.url?.standardizedFileURL.path == path }) else { return }
        try insert(Record(id: UUID(), name: url.lastPathComponent, bookmark: url.bookmarkData()))
    }

    /// Забирает себе файл, который программа-источник создала специально для Nook.
    public func adopt(_ url: URL) throws {
        try addCopy(named: url.lastPathComponent) { try FileManager.default.moveItem(at: url, to: $0) }
    }

    public func remove(_ id: ShelfItem.ID) throws {
        try remove { $0.id == id }
    }

    public func clear() throws {
        try remove { _ in true }
    }

    // MARK: - Внутреннее

    private func locate(_ record: inout Record, hasChanges: inout Bool) -> URL? {
        guard let bookmark = record.bookmark else {
            let url = copyFolder(of: record.id).appending(path: record.name)
            return FileManager.default.fileExists(atPath: url.path) ? url : nil
        }
        var isStale = false
        guard let url = try? URL(
            resolvingBookmarkData: bookmark, options: [.withoutUI, .withoutMounting], bookmarkDataIsStale: &isStale
        ), !Self.isInTrash(url), FileManager.default.fileExists(atPath: url.path) else { return nil }

        if isStale, let fresh = try? url.bookmarkData() {
            record.bookmark = fresh
            hasChanges = true
        }
        if record.name != url.lastPathComponent {
            record.name = url.lastPathComponent
            hasChanges = true
        }
        return url
    }

    private func addCopy(named name: String, place: (URL) throws -> Void) throws {
        let record = Record(id: UUID(), name: name, bookmark: nil)
        let folder = copyFolder(of: record.id)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        do {
            try place(folder.appending(path: name))
            try insert(record)
        } catch {
            try? FileManager.default.removeItem(at: folder)
            throw error
        }
    }

    private func insert(_ record: Record) throws {
        records.insert(record, at: 0)
        do {
            try save()
        } catch {
            records.removeFirst()
            throw error
        }
        refresh()
    }

    private func remove(where shouldRemove: (Record) -> Bool) throws {
        // Чего не удалось убрать, остаётся на полке.
        defer { refresh() }
        for record in records.filter(shouldRemove) {
            if record.bookmark == nil { try discardCopy(record) }
            records.removeAll { $0.id == record.id }
            try save()
        }
    }

    /// Папка копии вычисляется из номера записи, поэтому файл вне папки Nook сюда не попадёт.
    private func discardCopy(_ record: Record) throws {
        let folder = copyFolder(of: record.id)
        let file = folder.appending(path: record.name)
        if FileManager.default.fileExists(atPath: file.path) { try discard(file) }
        try? FileManager.default.removeItem(at: folder)
    }

    private func copyFolder(of id: UUID) -> URL {
        directory.appending(path: "Files/\(id.uuidString)", directoryHint: .isDirectory)
    }

    private func save() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONEncoder().encode(records).write(to: index, options: .atomic)
    }

    private static func isTemporary(_ url: URL) -> Bool {
        // Временные папки всех программ пользователя лежат рядом, в /private/var/folders.
        let path = url.resolvingSymlinksInPath().path
        return ["/private/var/folders/", "/var/folders/", "/private/tmp/", "/tmp/"].contains(where: path.hasPrefix)
    }

    private static func isInTrash(_ url: URL) -> Bool {
        url.pathComponents.contains { $0 == ".Trash" || $0 == ".Trashes" }
    }
}

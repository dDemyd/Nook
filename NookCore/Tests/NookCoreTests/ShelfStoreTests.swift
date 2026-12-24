import Foundation
import Testing
@testable import NookCore

/// Папка теста лежит не во временной папке: временные файлы полка копирует.
final class ShelfStoreTests {
    private let root = URL.homeDirectory.appending(path: "Library/Caches/NookCoreTests/\(UUID().uuidString)")
    private let files = FileManager.default
    private var shelf: URL { root.appending(path: "Shelf") }

    init() throws {
        try files.createDirectory(at: root, withIntermediateDirectories: true)
    }

    deinit {
        try? FileManager.default.removeItem(at: root)
    }

    private func makeStore() -> ShelfStore {
        ShelfStore(directory: shelf) { try FileManager.default.removeItem(at: $0) }
    }

    private func makeFile(_ name: String, in folder: URL? = nil) throws -> URL {
        let url = (folder ?? root).appending(path: name)
        try Data(name.utf8).write(to: url)
        return url
    }

    private func makeTemporaryFile(_ name: String) throws -> URL {
        let folder = files.temporaryDirectory.appending(path: "NookCoreTests-\(UUID().uuidString)")
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        return try makeFile(name, in: folder)
    }

    private func copiesOnDisk() -> [String] {
        (try? files.contentsOfDirectory(atPath: shelf.appending(path: "Files").path)) ?? []
    }

    @Test func clearingKeepsOriginals() throws {
        let store = makeStore()
        let original = try makeFile("original.txt")
        let downloaded = try makeTemporaryFile("image.png")
        try store.add(original)
        try store.adopt(downloaded)
        #expect(store.items.map(\.isCopy) == [true, false])

        try store.clear()
        #expect(store.items.isEmpty)
        #expect(files.fileExists(atPath: original.path))
        #expect(copiesOnDisk().isEmpty)
    }

    @Test func removingOneKeepsOthers() throws {
        let store = makeStore()
        let first = try makeFile("a.txt"), second = try makeFile("b.txt")
        try store.add(first)
        try store.add(second)
        try store.remove(store.items[0].id)
        #expect(store.items.map(\.name) == ["a.txt"])
        #expect(files.fileExists(atPath: second.path))
    }

    @Test func movedAndRenamedFileIsFound() throws {
        let store = makeStore()
        let original = try makeFile("before.txt")
        try store.add(original)
        let folder = root.appending(path: "Other")
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        try files.moveItem(at: original, to: folder.appending(path: "after.txt"))

        store.refresh()
        #expect(store.items.map(\.name) == ["after.txt"])
        #expect(store.items[0].url?.deletingLastPathComponent().lastPathComponent == "Other")
    }

    @Test func deletedFileIsMarkedAndCanBeRemoved() throws {
        let store = makeStore()
        let original = try makeFile("gone.txt")
        try store.add(original)
        try files.removeItem(at: original)
        store.refresh()
        #expect(store.items.map(\.name) == ["gone.txt"])
        #expect(store.items[0].url == nil)
        try store.remove(store.items[0].id)
        #expect(store.items.isEmpty)
    }

    @Test func trashedFileCountsAsDeleted() throws {
        let store = makeStore()
        let original = try makeFile("trashed.txt")
        try store.add(original)
        let trash = root.appending(path: ".Trash")
        try files.createDirectory(at: trash, withIntermediateDirectories: true)
        try files.moveItem(at: original, to: trash.appending(path: "trashed.txt"))
        store.refresh()
        #expect(store.items[0].url == nil)
    }

    @Test func contentsSurviveRelaunch() throws {
        let store = makeStore()
        try store.add(makeFile("a.txt"))
        try store.adopt(makeTemporaryFile("b.png"))
        #expect(makeStore().items == store.items)
        #expect(store.items.allSatisfy { $0.url != nil })
    }

    @Test func temporaryFileIsCopiedAndSourceStays() throws {
        let store = makeStore()
        let source = try makeTemporaryFile("shot.png")
        try store.add(source)
        #expect(files.fileExists(atPath: source.path))
        try files.removeItem(at: source)
        store.refresh()
        #expect(store.items[0].isCopy)
        #expect(store.items[0].url != nil)
    }

    @Test func sameFileIsAddedOnce() throws {
        let store = makeStore()
        let original = try makeFile("a.txt")
        try store.add(original)
        try store.add(original)
        #expect(store.items.count == 1)
    }

    @Test func copiesWithSameNameDoNotCollide() throws {
        let store = makeStore()
        try store.adopt(makeTemporaryFile("image.png"))
        try store.adopt(makeTemporaryFile("image.png"))
        #expect(Set(store.items.compactMap(\.url)).count == 2)
    }

    @Test func copyThatCannotBeDiscardedStays() throws {
        struct Failure: Error {}
        let store = ShelfStore(directory: shelf) { _ in throw Failure() }
        try store.adopt(makeTemporaryFile("image.png"))
        #expect(throws: Failure.self) { try store.clear() }
        #expect(store.items[0].url != nil)
    }
}

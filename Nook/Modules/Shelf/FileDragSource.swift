import AppKit
import SwiftUI

/// Отдаёт файл в другие программы. Перетаскивание из SwiftUI не подходит: получатель
/// видел бы копию без права переместить оригинал.
struct FileDragSource: NSViewRepresentable {
    let url: URL
    let isCopy: Bool
    let image: CGImage?
    let onEnd: () -> Void

    func makeNSView(context: Context) -> FileDragSourceView { FileDragSourceView() }

    func updateNSView(_ view: FileDragSourceView, context: Context) {
        view.source = self
    }
}

final class FileDragSourceView: NSView, NSDraggingSource {
    private static let threshold: CGFloat = 3

    var source: FileDragSource?
    private var mouseDownEvent: NSEvent?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// Без вызова `super`: иначе событие ушло бы дальше и `mouseDragged` сюда не пришёл бы.
    override func mouseDown(with event: NSEvent) {
        mouseDownEvent = event
    }

    override func mouseUp(with event: NSEvent) {
        mouseDownEvent = nil
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start = mouseDownEvent, let source else { return }
        let offset = CGVector(
            dx: event.locationInWindow.x - start.locationInWindow.x,
            dy: event.locationInWindow.y - start.locationInWindow.y
        )
        guard hypot(offset.dx, offset.dy) > Self.threshold else { return }
        mouseDownEvent = nil
        beginDraggingSession(with: [draggingItem(for: source)], event: start, source: self)
    }

    func draggingItem(for source: FileDragSource) -> NSDraggingItem {
        let item = NSDraggingItem(pasteboardWriter: source.url as NSURL)
        let image = source.image.map { NSImage(cgImage: $0, size: bounds.size) }
            ?? NSWorkspace.shared.icon(forFile: source.url.path)
        item.setDraggingFrame(bounds, contents: image)
        return item
    }

    /// Оригинал ведёт себя как в Finder: внутри одного диска перемещается. Собственную
    /// копию только копируем, иначе она пропала бы с полки.
    func draggingSession(
        _ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext
    ) -> NSDragOperation {
        source?.isCopy == true ? .copy : [.copy, .move, .link, .generic]
    }

    func draggingSession(_ session: NSDraggingSession, endedAt point: NSPoint, operation: NSDragOperation) {
        source?.onEnd()
    }
}

import AppKit
import SwiftUI

/// Прозрачная панель поверх меню-бара, которая не забирает фокус у активного приложения.
final class NotchPanel: NSPanel {
    var onMouseDown: ((CGPoint) -> Void)?

    init() {
        super.init(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
    }

    /// SwiftUI-вид нельзя делать самим `contentView`: тогда он сам управляет размером окна,
    /// спорит с `NotchWindowController`, и AppKit бросает исключение о зацикленной разметке.
    func embed(_ view: NSView, size: CGSize) {
        contentView = TopCenteredContainer(content: view, contentSize: size)
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// AppKit по умолчанию сдвигает окна под меню-бар.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDown {
            onMouseDown?(convertPoint(toScreen: event.locationInWindow))
        }
        super.sendEvent(event)
    }
}

/// Держит содержимое постоянного размера у середины верхнего края, а окно его только
/// обрезает. Если бы содержимое меняло размер вместе с окном, SwiftUI перерисовал бы
/// его кадром позже и островок дёргался бы вбок.
private final class TopCenteredContainer: NSView {
    private let content: NSView
    private let contentSize: CGSize

    init(content: NSView, contentSize: CGSize) {
        self.content = content
        self.contentSize = contentSize
        super.init(frame: CGRect(origin: .zero, size: contentSize))
        addSubview(content)
        placeContent()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) не поддерживается") }

    override func resizeSubviews(withOldSize oldSize: NSSize) {
        placeContent()
    }

    private func placeContent() {
        content.frame = CGRect(
            x: bounds.midX - contentSize.width / 2,
            y: bounds.maxY - contentSize.height,
            width: contentSize.width,
            height: contentSize.height
        )
    }
}

/// Содержимое панели: сообщает о движении курсора и принимает первый клик без активации.
final class NotchHostingView<Content: View>: NSHostingView<Content> {
    var onMouseMove: (() -> Void)?

    required init(rootView: Content) {
        super.init(rootView: rootView)
        // Размер окна задаёт контроллер, а отступ под чёлку здесь не нужен.
        sizingOptions = []
        safeAreaRegions = []
        addTrackingArea(NSTrackingArea(
            rect: .zero,
            // Движение нужно, потому что окно чуть больше чёлки: курсор входит в неё уже внутри окна.
            options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect],
            owner: self
        ))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) не поддерживается") }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        onMouseMove?()
    }

    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        onMouseMove?()
    }

    override func mouseMoved(with event: NSEvent) {
        super.mouseMoved(with: event)
        onMouseMove?()
    }
}

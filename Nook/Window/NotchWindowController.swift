import AppKit
import NookCore
import SwiftUI

/// Держит панель на чёлке и переводит события мыши и экрана в состояния островка.
@MainActor
final class NotchWindowController: NSObject {
    /// За это время пружина успевает успокоиться, и окно можно уменьшить незаметно.
    private static let settleDelay = Duration.milliseconds(700)

    private let registry: ModuleRegistry
    private let panel = NotchPanel()
    private let model = IslandModel()
    private var machine = IslandStateMachine()
    private var outsideClickMonitors: [Any] = []
    private var shrinkTask: Task<Void, Never>?

    init(registry: ModuleRegistry) {
        self.registry = registry
        super.init()
        let view = NotchHostingView(rootView: IslandView(model: model, registry: registry) { [weak self] in
            self?.send(.click)
        })
        view.onMouseMove = { [weak self] in self?.updateHover() }
        panel.embed(view, size: IslandLayout.maxWindowSize, dropDelegate: self)
        panel.onMouseDown = { [weak self] point in self?.handleMouseDown(at: point) }

        NotificationCenter.default.addObserver(
            self, selector: #selector(updateScreen),
            name: NSApplication.didChangeScreenParametersNotification, object: nil
        )
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(updateScreen),
            name: NSWorkspace.didWakeNotification, object: nil
        )
        updateScreen()
        observeActivity()
    }

    // MARK: - События модулей

    private func observeActivity() {
        let slots = withObservationTracking {
            registry.compactSlots
        } onChange: { [weak self] in
            // Вызывается до изменения, поэтому новое значение читаем на следующем шаге.
            Task { @MainActor in self?.observeActivity() }
        }
        guard slots != model.slots else { return }
        render(machine.state, slots: slots, animation: animation(for: .collapsed))
    }

    // MARK: - Экран

    @objc private func updateScreen() {
        guard let geometry = NSScreen.screens.lazy.compactMap(NotchGeometry.init(screen:)).first else {
            send(.screenLost)
            panel.orderOut(nil)
            model.layout = nil
            return
        }
        let layout = IslandLayout(geometry: geometry)
        if model.layout != layout {
            model.layout = layout
            panel.setFrame(layout.windowFrame(for: machine.state, showsActivity: model.showsActivity), display: true)
        }
        panel.orderFrontRegardless()
    }

    // MARK: - События

    private func handleMouseDown(at point: CGPoint) {
        guard let layout = model.layout else { return }
        let isInside = layout.islandContains(point, in: machine.state, showsActivity: model.showsActivity)
        send(isInside ? .click : .clickOutside)
    }

    /// Сверяется с положением курсора, а не с типом события: пока окно сжимается,
    /// оно больше островка, а при смене размера AppKit может не прислать вход или выход.
    private func updateHover() {
        guard let layout = model.layout else { return }
        let isInside = layout.islandContains(
            NSEvent.mouseLocation, in: machine.state, showsActivity: model.showsActivity
        )
        send(isInside ? .mouseEntered : .mouseExited)
    }

    private func send(_ event: IslandEvent) {
        let oldState = machine.state
        machine.handle(event)
        guard machine.state != oldState else { return }
        updateOutsideClickMonitors(isExpanded: machine.state == .expanded)
        if machine.state == .expanded { openShownPage() }
        render(machine.state, slots: model.slots, animation: animation(for: machine.state))
    }

    /// Открывает то, что было видно в свёрнутом островке; иначе остаётся прошлая страница.
    private func openShownPage() {
        guard let id = model.slots?.left,
              (registry.module(id) as? any PresentableModule)?.placement == .page else { return }
        model.page = id
    }

    private func render(_ state: IslandState, slots: CompactSlots?, animation: Animation) {
        resizeWindow(for: state, showsActivity: slots != nil)
        withAnimation(animation) {
            model.state = state
            model.slots = slots
        }
    }

    private func animation(for state: IslandState) -> Animation {
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            return .easeOut(duration: 0.12)
        }
        return switch state {
        // Без отскока: на таком малом изменении он выглядит как дрожание.
        case .hovering: .smooth(duration: 0.25)
        case .expanded: .spring(response: 0.4, dampingFraction: 0.75)
        case .collapsed: .smooth(duration: 0.3)
        }
    }

    // MARK: - Окно

    /// Растёт окно до анимации, а сжимается после неё, чтобы не обрезать островок.
    private func resizeWindow(for state: IslandState, showsActivity: Bool) {
        shrinkTask?.cancel()
        shrinkTask = nil
        guard let layout = model.layout else { return }

        let target = layout.windowFrame(for: state, showsActivity: showsActivity)
        guard !target.contains(panel.frame) else {
            panel.setFrame(target, display: true)
            return
        }
        shrinkTask = Task { [weak self] in
            try? await Task.sleep(for: Self.settleDelay)
            guard !Task.isCancelled, let self else { return }
            panel.setFrame(target, display: true)
            updateHover()
        }
    }

    // MARK: - Клик вне островка

    private func updateOutsideClickMonitors(isExpanded: Bool) {
        guard isExpanded else {
            outsideClickMonitors.forEach(NSEvent.removeMonitor)
            outsideClickMonitors = []
            return
        }
        guard outsideClickMonitors.isEmpty else { return }

        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        let global = NSEvent.addGlobalMonitorForEvents(matching: clicks) { [weak self] _ in
            MainActor.assumeIsolated { self?.send(.clickOutside) }
        }
        // Глобальный монитор не видит кликов по окнам самого Nook, например по настройкам.
        let local = NSEvent.addLocalMonitorForEvents(matching: clicks) { [weak self] event in
            MainActor.assumeIsolated {
                if let self, event.window !== self.panel { self.send(.clickOutside) }
            }
            return event
        }
        outsideClickMonitors = [global, local].compactMap { $0 }
    }
}

private extension NotchGeometry {
    init?(screen: NSScreen) {
        self.init(
            screenFrame: screen.frame,
            topInset: screen.safeAreaInsets.top,
            leftWidth: screen.auxiliaryTopLeftArea?.width,
            rightWidth: screen.auxiliaryTopRightArea?.width
        )
    }
}

// MARK: - Перетаскивание файлов

extension NotchWindowController: NotchPanelDropDelegate {
    private var dropReceiver: (any FileDropReceiver)? {
        registry.activeModules.lazy.compactMap { $0 as? any FileDropReceiver }.first
    }

    func dragMoved(_ drag: any NSDraggingInfo) -> NSDragOperation {
        // Источник внутри Nook означает, что файл тащат с самой полки.
        guard let dropReceiver, drag.draggingSource == nil, dropReceiver.canReceive(drag.draggingPasteboard)
        else { return [] }
        guard isOverIsland(drag) else {
            dragLeft()
            return []
        }
        // Вызывается непрерывно, пока файл держат: лишний раз вид не обновляем.
        if !dropReceiver.isDropTargeted {
            dropReceiver.isDropTargeted = true
            model.page = dropReceiver.id
            send(.dragEntered)
        }
        let allowed = drag.draggingSourceOperationMask
        return allowed.contains(.copy) ? .copy : allowed.intersection([.generic, .link])
    }

    /// Раскрытый островок принимает файлы и на прозрачном запасе окна, иначе он
    /// закрывался бы, стоит чуть промахнуться мимо края.
    private func isOverIsland(_ drag: any NSDraggingInfo) -> Bool {
        guard machine.state != .expanded, let layout = model.layout else { return machine.state == .expanded }
        let point = panel.convertPoint(toScreen: drag.draggingLocation)
        return layout.islandContains(point, in: machine.state, showsActivity: model.showsActivity)
    }

    func dragLeft() {
        guard let dropReceiver, dropReceiver.isDropTargeted else { return }
        dropReceiver.isDropTargeted = false
        send(.dragExited)
    }

    /// После этого островок открыт, пока курсор на нём: видно, что файл на полке.
    func drop(_ drag: any NSDraggingInfo) -> Bool {
        guard let dropReceiver, dropReceiver.isDropTargeted else { return false }
        dropReceiver.isDropTargeted = false
        return dropReceiver.receive(drag.draggingPasteboard)
    }
}

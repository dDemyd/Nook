import NookCore
import SwiftUI

struct IslandView: View {
    let model: IslandModel
    let registry: ModuleRegistry
    let onOpen: () -> Void

    var body: some View {
        if let layout = model.layout {
            island(
                layout.metrics(for: model.state, showsActivity: model.showsActivity),
                notch: layout.geometry.notchRect.size
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }

    private func island(_ metrics: IslandLayout.Metrics, notch: CGSize) -> some View {
        let isExpanded = model.state == .expanded
        let shape = IslandShape(earRadius: metrics.earRadius, bottomRadius: metrics.bottomRadius)

        return Color.black
            .overlay {
                if isExpanded {
                    ExpandedIslandView(model: model, registry: registry, notchHeight: notch.height)
                        .padding(.horizontal, metrics.earRadius)
                        .transition(.opacity)
                } else if let slots = model.slots {
                    CompactIslandView(slots: slots, registry: registry, notchWidth: notch.width)
                        .transition(.opacity)
                }
            }
            // Обрезаем весь островок, а не содержимое: только его форма анимируется
            // с самого начала, и текст не выглядывает за край при раскрытии.
            .clipShape(shape)
            .background {
                shape
                    .fill(.black)
                    .shadow(color: .black.opacity(isExpanded ? 0.35 : 0), radius: 12, y: 6)
            }
            .frame(width: metrics.outerWidth, height: metrics.bodySize.height)
            .overlay(alignment: .topTrailing) { deviceDot(notchHeight: notch.height) }
            .environment(\.colorScheme, .dark)
            .accessibilityElement(children: isExpanded ? .contain : .ignore)
            .accessibilityLabel("Островок Nook")
            .accessibilityAddTraits(isExpanded ? [] : .isButton)
            .accessibilityAction { onOpen() }
    }
}

private extension IslandView {
    /// Точка вплотную к чёлке: на ней самой пикселей нет. При наведении островок
    /// занимает это место, а в раскрытом виде устройства показаны значками.
    @ViewBuilder
    func deviceDot(notchHeight: CGFloat) -> some View {
        let devices = registry.devicesInUse
        if let device = devices.contains(.camera) ? .camera : devices.first {
            Circle()
                .fill(device.color)
                .frame(width: 5, height: 5)
                .frame(height: notchHeight)
                .offset(x: 7)
                .opacity(model.state == .collapsed ? 1 : 0)
        }
    }
}

private extension ModuleRegistry {
    var devicesInUse: Set<DeviceInUse> {
        activeModules.lazy.compactMap { $0 as? any DeviceUsageProvider }.first?.devicesInUse ?? []
    }
}

private struct DevicesInUseView: View {
    let devices: Set<DeviceInUse>

    var body: some View {
        HStack(spacing: 8) {
            ForEach([DeviceInUse.camera, .microphone].filter(devices.contains), id: \.self) { device in
                Image(systemName: device.symbol)
                    .foregroundStyle(device.color)
                    .accessibilityLabel(device.label)
            }
        }
        .font(.system(size: 11, weight: .semibold))
    }
}

/// События по бокам чёлки. Середина пустая: там сама чёлка.
private struct CompactIslandView: View {
    let slots: CompactSlots
    let registry: ModuleRegistry
    let notchWidth: CGFloat

    var body: some View {
        HStack(spacing: notchWidth) {
            side(.left, of: slots.left)
            side(.right, of: slots.right)
        }
    }

    private func side(_ side: CompactSide, of id: ModuleID) -> some View {
        (registry.module(id) as? any PresentableModule)?
            .compactView(side)
            .frame(width: IslandLayout.compactSideWidth)
    }
}

private struct ExpandedIslandView: View {
    let model: IslandModel
    let registry: ModuleRegistry
    let notchHeight: CGFloat

    var body: some View {
        let modules = registry.activeModules.compactMap { $0 as? any PresentableModule }
        let pages = modules.filter { $0.placement == .page }
        let sidebar = modules.filter { $0.placement == .sidebar }
        // Без единой страницы главное место достаётся первому из боковых модулей.
        let main = pages.first { $0.id == model.page } ?? pages.first ?? sidebar.first

        Group {
            if let main {
                HStack(spacing: 16) {
                    main.fullView(.main)
                        .id(main.id)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    ForEach(sidebar.filter { $0.id != main.id }, id: \.id) { module in
                        Divider()
                        module.fullView(.side)
                    }
                }
                .padding(.top, 6)
                .padding(.bottom, 14)
            } else {
                Text("Здесь пока нечего показать")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .padding(.top, notchHeight)
        .padding(.horizontal, 24)
        .overlay(alignment: .topLeading) {
            PageSwitcher(pages: pages.map(\.id), selected: main?.id) { model.page = $0 }
                .frame(height: notchHeight)
                .padding(.leading, 12)
        }
        .overlay(alignment: .topTrailing) {
            DevicesInUseView(devices: registry.devicesInUse)
                .frame(height: notchHeight)
                .padding(.trailing, 20)
        }
    }
}

/// Значки страниц слева от чёлки: это место в раскрытом островке иначе пустует.
/// До чёлки там около 107 точек, четыре значка занимают их почти целиком.
private struct PageSwitcher: View {
    let pages: [ModuleID]
    let selected: ModuleID?
    let onSelect: (ModuleID) -> Void

    var body: some View {
        if pages.count > 1 {
            HStack(spacing: 1) {
                ForEach(pages, id: \.self) { id in
                    Button { onSelect(id) } label: {
                        Image(systemName: id.symbol)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.white.opacity(id == selected ? 1 : 0.4))
                            .frame(width: 22, height: 20)
                            .background(.white.opacity(id == selected ? 0.15 : 0), in: .capsule)
                            .contentShape(.capsule)
                    }
                    .accessibilityLabel(id.title)
                    .accessibilityAddTraits(id == selected ? .isSelected : [])
                }
            }
            .buttonStyle(.plain)
        }
    }
}

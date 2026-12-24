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
                    ExpandedIslandView(registry: registry)
                        .padding(.top, notch.height)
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
            .environment(\.colorScheme, .dark)
            .accessibilityElement(children: isExpanded ? .contain : .ignore)
            .accessibilityLabel("Островок Nook")
            .accessibilityAddTraits(isExpanded ? [] : .isButton)
            .accessibilityAction { onOpen() }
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
    let registry: ModuleRegistry

    var body: some View {
        let modules = registry.activeModules.compactMap { $0 as? any PresentableModule }
        Group {
            if modules.isEmpty {
                Text("Нет включённых модулей")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                HStack(spacing: 16) {
                    modules[0].fullView(.main)
                    ForEach(modules.dropFirst(), id: \.id) { module in
                        Divider()
                        module.fullView(.side)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 6)
                .padding(.bottom, 14)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

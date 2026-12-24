import NookCore
import SwiftUI

struct IslandView: View {
    let model: IslandModel
    let onOpen: () -> Void

    var body: some View {
        if let layout = model.layout {
            island(layout.metrics(for: model.state), notchHeight: layout.geometry.notchRect.height)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }

    private func island(_ metrics: IslandLayout.Metrics, notchHeight: CGFloat) -> some View {
        let isExpanded = model.state == .expanded
        let shape = IslandShape(earRadius: metrics.earRadius, bottomRadius: metrics.bottomRadius)

        return Color.black
            .overlay {
                if isExpanded {
                    ExpandedIslandView()
                        .padding(.top, notchHeight)
                        .padding(.horizontal, metrics.earRadius)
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
            .accessibilityElement(children: isExpanded ? .contain : .ignore)
            .accessibilityLabel("Островок Nook")
            .accessibilityAddTraits(isExpanded ? [] : .isButton)
            .accessibilityAction { onOpen() }
    }
}

/// Место для полных видов модулей, они появятся на следующих этапах.
private struct ExpandedIslandView: View {
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "square.grid.2x2")
                .font(.title2)
            Text("Здесь появятся модули")
                .font(.callout)
        }
        .foregroundStyle(.white.opacity(0.7))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

import NookCore
import SwiftUI

struct ShelfFullView: View {
    let module: ShelfModule

    var body: some View {
        VStack(spacing: 4) {
            if module.items.isEmpty, module.pendingCount == 0 {
                placeholder
            } else {
                files
            }
            if !module.items.isEmpty || module.errorMessage != nil { footer }
        }
        .foregroundStyle(.white)
        .buttonStyle(.plain)
        .background {
            if module.isDropTargeted {
                RoundedRectangle(cornerRadius: 12).fill(.white.opacity(0.12)).padding(-6)
            }
        }
        .onAppear(perform: module.refresh)
    }

    private var placeholder: some View {
        VStack(spacing: 6) {
            Image(systemName: "tray.and.arrow.down").font(.title2)
            Text("Перетащите сюда файлы").font(.callout)
        }
        .foregroundStyle(.white.opacity(module.isDropTargeted ? 1 : 0.5))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var files: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 6) {
                if module.pendingCount > 0 {
                    ProgressView()
                        .controlSize(.small)
                        .frame(width: ShelfModule.thumbnailSize, height: ShelfModule.thumbnailSize)
                        .accessibilityLabel("Файл загружается")
                }
                ForEach(module.items) { ShelfTile(item: $0, module: module) }
            }
        }
        .scrollIndicators(.never)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var footer: some View {
        HStack {
            if let message = module.errorMessage {
                Text(message).foregroundStyle(.orange)
            } else {
                Text("Файлов: \(module.items.count)").foregroundStyle(.white.opacity(0.45))
            }
            Spacer()
            Button("Очистить полку", action: module.clear)
                .foregroundStyle(.white.opacity(0.8))
                .disabled(module.items.isEmpty)
        }
        .font(.system(size: 11, weight: .medium))
        .lineLimit(1)
    }
}

private struct ShelfTile: View {
    let item: ShelfItem
    let module: ShelfModule
    @State private var thumbnail: CGImage?

    var body: some View {
        VStack(spacing: 3) {
            preview
                .frame(width: ShelfModule.thumbnailSize, height: ShelfModule.thumbnailSize)
                .overlay {
                    if let url = item.url {
                        FileDragSource(url: url, isCopy: item.isCopy, image: thumbnail, onEnd: module.refresh)
                    }
                }
            Text(item.name)
                .font(.system(size: 10))
                .lineLimit(1)
                .truncationMode(.middle)
                .opacity(item.url == nil ? 0.45 : 0.8)
        }
        .frame(width: 62)
        .overlay(alignment: .topTrailing) { removeButton }
        .task(id: item.url) {
            thumbnail = if let url = item.url { await ShelfModule.thumbnail(for: url) } else { nil }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(item.url == nil ? "\(item.name), файл не найден" : item.name)
    }

    @ViewBuilder
    private var preview: some View {
        if item.url == nil {
            Image(systemName: "questionmark.folder").font(.title2).opacity(0.45)
        } else if let thumbnail {
            Image(decorative: thumbnail, scale: 2).resizable().aspectRatio(contentMode: .fit)
        } else {
            Color.clear
        }
    }

    private var removeButton: some View {
        Button { module.remove(item) } label: {
            Image(systemName: "xmark")
                .font(.system(size: 7, weight: .heavy))
                .frame(width: 15, height: 15)
                .background(Color(white: 0.3), in: .circle)
                .contentShape(.circle)
        }
        .accessibilityLabel("Убрать с полки")
    }
}

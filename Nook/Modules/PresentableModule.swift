import AppKit
import NookCore
import SwiftUI

enum CompactSide {
    case left
    case right
}

enum FullViewSize {
    /// Главное место раскрытого островка.
    case main
    /// Узкая колонка рядом с главным модулем.
    case side
}

/// Модуль, который умеет рисовать себя в островке.
@MainActor
protocol PresentableModule: IslandModule {
    /// Занимает главное место раскрытого островка; между такими модулями переключаются.
    /// Остальные всегда видны узкой колонкой сбоку.
    var isPage: Bool { get }
    /// Раздел системных настроек, где можно исправить `problem`.
    var problemSettingsURL: URL? { get }
    /// Событие сбоку от чёлки. Место узкое: `IslandLayout.compactSideWidth` на высоту чёлки.
    func compactView(_ side: CompactSide) -> AnyView
    /// Содержимое раскрытого островка.
    func fullView(_ size: FullViewSize) -> AnyView
}

extension PresentableModule {
    var problemSettingsURL: URL? { nil }
}

/// Модуль, который принимает файлы, перетащенные на островок.
@MainActor
protocol FileDropReceiver: PresentableModule {
    /// Файл держат над островком.
    var isDropTargeted: Bool { get set }
    func canReceive(_ pasteboard: NSPasteboard) -> Bool
    /// `false`, если принимать оказалось нечего.
    func receive(_ pasteboard: NSPasteboard) -> Bool
}

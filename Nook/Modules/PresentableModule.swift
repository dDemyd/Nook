import AppKit
import NookCore
import SwiftUI

enum CompactSide {
    case left
    case right
}

/// Где модуль находится в раскрытом островке.
enum ModulePlacement {
    /// Занимает главное место; между такими модулями переключаются.
    case page
    /// Всегда виден узкой колонкой сбоку.
    case sidebar
    /// Всегда виден короткой строкой справа от чёлки, напротив значков страниц.
    case badge
    /// Показывает события только в свёрнутом островке.
    case compactOnly
}

enum FullViewSize {
    /// Главное место раскрытого островка.
    case main
    /// Узкая колонка рядом с главным модулем.
    case side
    /// Строка высотой с чёлку.
    case badge
}

/// Модуль, который умеет рисовать себя в островке.
@MainActor
protocol PresentableModule: IslandModule {
    var placement: ModulePlacement { get }
    /// Раздел системных настроек, где можно исправить `problem`.
    var problemSettingsURL: URL? { get }
    /// Событие сбоку от чёлки. Место узкое: `CompactSlots.sideWidth` на высоту чёлки.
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

/// Устройства, о работе которых пользователь должен знать.
enum DeviceInUse {
    case camera
    case microphone

    var symbol: String { self == .camera ? "video.fill" : "mic.fill" }
    /// Как у точек самой macOS.
    var color: Color { self == .camera ? .green : .orange }
    var label: String { self == .camera ? "Камера включена" : "Микрофон включён" }
}

/// Модуль, который знает, какие устройства сейчас работают.
@MainActor
protocol DeviceUsageProvider: PresentableModule {
    var devicesInUse: Set<DeviceInUse> { get }
}

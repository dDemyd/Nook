import NookCore
import SwiftUI

enum CompactSide {
    case left
    case right
}

/// Модуль, который умеет рисовать себя в островке.
@MainActor
protocol PresentableModule: IslandModule {
    /// Событие сбоку от чёлки. Место узкое: `IslandLayout.compactSideWidth` на высоту чёлки.
    func compactView(_ side: CompactSide) -> AnyView
    /// Содержимое раскрытого островка.
    func fullView() -> AnyView
}

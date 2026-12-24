import CoreGraphics

/// Размеры островка и его окна для каждого состояния.
public struct IslandLayout: Equatable, Sendable {
    public struct Metrics: Equatable, Sendable {
        public let bodySize: CGSize
        /// Радиус вогнутых скруглений, которыми островок переходит в край экрана.
        public let earRadius: CGFloat
        public let bottomRadius: CGFloat

        public var outerWidth: CGFloat { bodySize.width + earRadius * 2 }
    }

    private static let hoverGrowth = CGSize(width: 16, height: 6)
    private static let expandedSize = CGSize(width: 400, height: 150)
    private static let expandedEarRadius: CGFloat = 12
    /// Место вокруг раскрытого островка под отскок пружины и тень.
    private static let expandedMargin = CGSize(width: 32, height: 40)

    /// Ширина места под событие с каждой стороны чёлки.
    public static let compactSideWidth: CGFloat = 52

    /// Размер окна в раскрытом виде, больше оно не бывает.
    public static let maxWindowSize = CGSize(
        width: expandedSize.width + (expandedEarRadius + expandedMargin.width) * 2,
        height: expandedSize.height + expandedMargin.height
    )

    public let geometry: NotchGeometry

    public init(geometry: NotchGeometry) {
        self.geometry = geometry
    }

    /// - Parameter showsActivity: по бокам чёлки показано событие модуля.
    public func metrics(for state: IslandState, showsActivity: Bool = false) -> Metrics {
        var idle = geometry.notchRect.size
        if showsActivity { idle.width += Self.compactSideWidth * 2 }
        switch state {
        case .collapsed:
            return Metrics(bodySize: idle, earRadius: 0, bottomRadius: 12)
        case .hovering:
            let size = CGSize(
                width: idle.width + Self.hoverGrowth.width,
                height: idle.height + Self.hoverGrowth.height
            )
            // Та же форма, что в покое, только крупнее: уголки у края экрана при таком
            // малом росте выглядят как стекающая капля.
            return Metrics(bodySize: size, earRadius: 0, bottomRadius: 13)
        case .expanded:
            return Metrics(bodySize: Self.expandedSize, earRadius: Self.expandedEarRadius, bottomRadius: 28)
        }
    }

    /// Окно не больше, чем нужно: лишняя площадь мешала бы кликать по меню-бару.
    /// AppKit округляет координаты окна до
    /// целых, поэтому расширяем до них сами: иначе центр сдвигался бы между состояниями.
    public func windowFrame(for state: IslandState, showsActivity: Bool = false) -> CGRect {
        // В покое окно сразу размером с наведение, чтобы не менять его под курсором.
        let size = state == .expanded
            ? Self.maxWindowSize
            : metrics(for: .hovering, showsActivity: showsActivity).bodySize
        return topCentered(size).integral
    }

    /// Попадает ли точка в сам островок, а не в прозрачный запас окна.
    public func islandContains(
        _ point: CGPoint, in state: IslandState, showsActivity: Bool = false
    ) -> Bool {
        var rect = topCentered(metrics(for: state, showsActivity: showsActivity).bodySize)
        // Курсор, прижатый к верху экрана, имеет y == maxY, а CGRect.contains
        // верхнюю границу не включает.
        rect.size.height += 1
        return rect.contains(point)
    }

    private func topCentered(_ size: CGSize) -> CGRect {
        CGRect(
            x: geometry.notchRect.midX - size.width / 2,
            y: geometry.screenFrame.maxY - size.height,
            width: size.width,
            height: size.height
        )
    }
}

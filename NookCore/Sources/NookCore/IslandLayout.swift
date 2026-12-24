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

    public let geometry: NotchGeometry

    public init(geometry: NotchGeometry) {
        self.geometry = geometry
    }

    public func metrics(for state: IslandState) -> Metrics {
        let notch = geometry.notchRect.size
        switch state {
        case .collapsed:
            return Metrics(bodySize: notch, earRadius: 0, bottomRadius: 12)
        case .hovering:
            let size = CGSize(
                width: notch.width + Self.hoverGrowth.width,
                height: notch.height + Self.hoverGrowth.height
            )
            // Та же форма, что в покое, только крупнее: уголки у края экрана при таком
            // малом росте выглядят как стекающая капля.
            return Metrics(bodySize: size, earRadius: 0, bottomRadius: 13)
        case .expanded:
            return Metrics(bodySize: Self.expandedSize, earRadius: 12, bottomRadius: 28)
        }
    }

    /// Окно не больше, чем нужно: лишняя площадь мешала бы кликать по меню-бару.
    /// Запас оставлен на отскок пружины и тень. AppKit округляет координаты окна до
    /// целых, поэтому расширяем до них сами: иначе центр сдвигался бы между состояниями.
    public func windowFrame(for state: IslandState) -> CGRect {
        // В покое окно сразу размером с наведение. Если менять его в момент наведения,
        // содержимое на один кадр остаётся на старом месте и островок дёргается.
        let metrics = metrics(for: state == .collapsed ? .hovering : state)
        let margin = state == .expanded ? CGSize(width: 32, height: 40) : .zero
        return topCentered(CGSize(
            width: metrics.outerWidth + margin.width * 2,
            height: metrics.bodySize.height + margin.height
        )).integral
    }

    /// Попадает ли точка в сам островок, а не в прозрачный запас окна.
    public func islandContains(_ point: CGPoint, in state: IslandState) -> Bool {
        var rect = topCentered(metrics(for: state).bodySize)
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

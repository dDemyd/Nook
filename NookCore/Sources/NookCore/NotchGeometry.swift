import CoreGraphics

/// Положение чёлки в глобальных координатах AppKit (начало внизу слева).
public struct NotchGeometry: Equatable, Sendable {
    public let screenFrame: CGRect
    public let notchRect: CGRect

    /// - Parameters:
    ///   - topInset: `NSScreen.safeAreaInsets.top`
    ///   - leftWidth: ширина `NSScreen.auxiliaryTopLeftArea`
    ///   - rightWidth: ширина `NSScreen.auxiliaryTopRightArea`
    /// - Returns: `nil`, если у экрана нет чёлки.
    public init?(screenFrame: CGRect, topInset: CGFloat, leftWidth: CGFloat?, rightWidth: CGFloat?) {
        guard topInset > 0, let leftWidth, let rightWidth else { return nil }
        let width = screenFrame.width - leftWidth - rightWidth
        guard width > 0 else { return nil }

        self.screenFrame = screenFrame
        notchRect = CGRect(
            x: screenFrame.minX + leftWidth,
            y: screenFrame.maxY - topInset,
            width: width,
            height: topInset
        )
    }
}

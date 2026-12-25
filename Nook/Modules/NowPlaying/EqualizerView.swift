import AppKit
import SwiftUI

/// Декоративный эквалайзер: настоящий спектр потребовал бы записи звука.
/// Анимацию ведёт Core Animation, поэтому часами играющая музыка не нагружает процессор.
struct EqualizerView: NSViewRepresentable {
    let isAnimating: Bool
    let color: CGColor

    func makeNSView(context: Context) -> EqualizerNSView { EqualizerNSView() }

    func updateNSView(_ view: EqualizerNSView, context: Context) {
        view.isAnimating = isAnimating
        view.color = color
    }
}

final class EqualizerNSView: NSView {
    static let size = CGSize(width: 18, height: 14)
    private static let periods: [CFTimeInterval] = [0.45, 0.6, 0.38, 0.52]
    private static let animationKey = "bounce"
    private static let restingScale = 0.25

    var isAnimating = false {
        didSet { if isAnimating != oldValue { updateAnimation() } }
    }

    var color = CGColor.white {
        // Слой сам плавно переходит к новому цвету.
        didSet { if color != oldValue { bars.forEach { $0.backgroundColor = color } } }
    }

    private let bars = periods.map { _ in CALayer() }

    init() {
        super.init(frame: CGRect(origin: .zero, size: Self.size))
        wantsLayer = true
        for (index, bar) in bars.enumerated() {
            bar.backgroundColor = color
            bar.cornerRadius = 1.5
            bar.bounds.size = CGSize(width: 3, height: Self.size.height)
            bar.position = CGPoint(x: 1.5 + CGFloat(index) * 5, y: Self.size.height / 2)
            bar.transform = CATransform3DMakeScale(1, Self.restingScale, 1)
            layer?.addSublayer(bar)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) не используется") }

    /// Клики должны доставаться островку.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        updateAnimation()
    }

    private func updateAnimation() {
        let runs = isAnimating && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        for (bar, period) in zip(bars, Self.periods) {
            guard runs else {
                bar.removeAnimation(forKey: Self.animationKey)
                continue
            }
            let bounce = CABasicAnimation(keyPath: "transform.scale.y")
            bounce.fromValue = Self.restingScale
            bounce.toValue = 1
            bounce.duration = period
            bounce.autoreverses = true
            bounce.repeatCount = .infinity
            bounce.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            bounce.isRemovedOnCompletion = false
            bar.add(bounce, forKey: Self.animationKey)
        }
    }
}

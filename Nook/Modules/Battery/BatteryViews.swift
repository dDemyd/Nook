import NookCore
import SwiftUI

struct BatteryCompactView: View {
    let side: CompactSide
    let reading: BatteryReading?
    let isLow: Bool

    var body: some View {
        if let reading {
            switch side {
            case .left:
                BatteryGlyph(reading: reading, fillsOnAppear: !isLow)
                    .frame(width: 25, height: 12)
            case .right:
                Text("\(reading.level)%")
                    .font(.system(size: 11, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(reading.tint)
            }
        }
    }
}

struct BatteryFullView: View {
    let reading: BatteryReading?
    let size: FullViewSize

    var body: some View {
        if let reading {
            Group {
                switch size {
                case .main: main(reading)
                case .side: side(reading)
                case .badge: badge(reading)
                }
            }
            .foregroundStyle(.white)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Батарея, \(reading.level)%, \(reading.statusText)")
        }
    }
}

private extension BatteryFullView {
    func main(_ reading: BatteryReading) -> some View {
        HStack(spacing: 18) {
            BatteryGlyph(reading: reading, fillsOnAppear: false)
                .frame(width: 72, height: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(reading.level)%")
                    .font(.system(size: 28, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                Text(reading.statusText)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
    }

    func side(_ reading: BatteryReading) -> some View {
        VStack(spacing: 5) {
            BatteryGlyph(reading: reading, fillsOnAppear: false)
                .frame(width: 42, height: 20)
            Text("\(reading.level)%")
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .monospacedDigit()
            Text(reading.statusText)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .frame(width: 76)
    }

    func badge(_ reading: BatteryReading) -> some View {
        VStack(alignment: .trailing, spacing: 1) {
            // Рядом со значками камеры и микрофона батарейке места может не хватить.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 4) {
                    percent(reading)
                    BatteryGlyph(reading: reading, fillsOnAppear: false)
                        .frame(width: 20, height: 10)
                }
                percent(reading)
            }
            if let time = reading.remainingTime {
                Text(time)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.white.opacity(0.55))
                    .fixedSize()
            }
        }
    }

    func percent(_ reading: BatteryReading) -> some View {
        Text("\(reading.level)%")
            .font(.system(size: 11, weight: .semibold))
            .monospacedDigit()
            .fixedSize()
    }
}

/// Батарейка с точным уровнем: системный символ умеет только шаги по 25%.
private struct BatteryGlyph: View {
    let reading: BatteryReading
    /// Плавно заполнить от нуля при появлении, для подключения зарядки.
    let fillsOnAppear: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isFilled = false

    var body: some View {
        GeometryReader { proxy in
            let height = proxy.size.height
            let inset = max(1.5, height * 0.12)
            let body = CGSize(width: proxy.size.width - height * 0.22, height: height)
            let level = isFilled || !fillsOnAppear ? CGFloat(reading.level) / 100 : 0

            HStack(spacing: height * 0.08) {
                RoundedRectangle(cornerRadius: height * 0.3, style: .continuous)
                    .strokeBorder(.white.opacity(0.45), lineWidth: max(1, height * 0.06))
                    .overlay(alignment: .leading) {
                        RoundedRectangle(cornerRadius: height * 0.2, style: .continuous)
                            .fill(reading.tint)
                            .frame(width: max(inset, (body.width - inset * 2) * level))
                            .padding(inset)
                    }
                    .overlay {
                        if reading.isPluggedIn {
                            Image(systemName: "bolt.fill")
                                .font(.system(size: height * 0.62, weight: .bold))
                                .foregroundStyle(.white)
                                .shadow(color: .black.opacity(0.6), radius: 1)
                        }
                    }
                    .frame(width: body.width)
                Capsule()
                    .fill(.white.opacity(0.45))
                    .frame(width: height * 0.14, height: height * 0.36)
            }
        }
        .onAppear {
            guard fillsOnAppear else { return }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.9)) { isFilled = true }
        }
    }
}

private extension BatteryReading {
    var tint: Color {
        if isPluggedIn { return .green }
        return level <= BatteryAlerts.lowThresholds.max() ?? 0 ? .red : .white
    }

    var statusText: String {
        if isCharging {
            return remainingTime.map { "До полной \($0)" } ?? "Заряжается"
        }
        if isPluggedIn { return level >= 100 ? "Заряжена" : "Подключена к сети" }
        return remainingTime.map { "Осталось \($0)" } ?? "От батареи"
    }

    /// До разрядки, а на зарядке до полного заряда.
    var remainingTime: String? {
        minutesRemaining.map(Self.format)
    }

    static func format(minutes: Int) -> String {
        Duration.seconds(minutes * 60).formatted(
            .units(allowed: [.hours, .minutes], width: .abbreviated)
                .locale(Locale(identifier: "ru"))
        )
        // В узкой колонке строка должна переноситься перед временем, а не внутри него.
        .replacingOccurrences(of: " ", with: "\u{00A0}")
    }
}

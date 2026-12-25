import CoreGraphics
import Foundation

/// Цвет обложки, которым можно рисовать на чёрном.
public enum ArtworkTint {
    private static let side = 32
    private static let hueCount = 24
    /// Более блёклые и тёмные точки цвета не добавляют.
    private static let minSaturation = 0.25
    private static let minBrightness = 0.2
    /// Сколько цвета должно быть в среднем на точку обложки, чтобы не счесть его случайным.
    private static let minWeight = 0.02
    /// Тёмно-синий и бордовый на чёрном почти не видны, поэтому осветляем до этой яркости.
    private static let minLuminance = 0.25

    /// `nil`, если обложка чёрно-белая или почти бесцветная.
    public static func color(of image: CGImage) -> CGColor? {
        guard let pixels = pixels(of: image) else { return nil }
        var hues = [HueSum](repeating: HueSum(), count: hueCount)
        for pixel in pixels {
            let brightness = pixel.max()
            let saturation = brightness > 0 ? (brightness - pixel.min()) / brightness : 0
            guard saturation > minSaturation, brightness > minBrightness else { continue }
            // Яркие точки заметнее, поэтому и весят больше.
            let weight = saturation * brightness
            hues[Int(hue(of: pixel) * Double(hueCount)) % hueCount].add(pixel, weight: weight)
        }

        // Соседние оттенки считаем вместе: один цвет часто попадает на границу.
        let groups = hues.indices.map { index in
            [index - 1, index, index + 1].reduce(into: HueSum()) { sum, neighbor in
                sum.add(hues[(neighbor + hueCount) % hueCount])
            }
        }
        guard let best = groups.max(by: { $0.weight < $1.weight }),
              best.weight > Double(pixels.count) * minWeight else { return nil }
        let color = visibleOnBlack(best.color / best.weight)
        return CGColor(srgbRed: color.x, green: color.y, blue: color.z, alpha: 1)
    }

    private struct HueSum {
        var color = SIMD3<Double>()
        var weight = 0.0

        mutating func add(_ pixel: SIMD3<Double>, weight: Double) {
            color += pixel * weight
            self.weight += weight
        }

        mutating func add(_ other: HueSum) {
            color += other.color
            weight += other.weight
        }
    }

    private static func pixels(of image: CGImage) -> [SIMD3<Double>]? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB), let context = CGContext(
            data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.interpolationQuality = .medium
        context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
        guard let data = context.data else { return nil }
        let bytes = data.assumingMemoryBound(to: UInt8.self)
        return (0..<side * side).map { index in
            SIMD3(Double(bytes[index * 4]), Double(bytes[index * 4 + 1]), Double(bytes[index * 4 + 2])) / 255
        }
    }

    /// От 0 до 1; у серого оттенка нет, такие точки сюда не попадают.
    private static func hue(of pixel: SIMD3<Double>) -> Double {
        let top = pixel.max()
        let range = top - pixel.min()
        let sector = if top == pixel.x {
            (pixel.y - pixel.z) / range
        } else if top == pixel.y {
            (pixel.z - pixel.x) / range + 2
        } else {
            (pixel.x - pixel.y) / range + 4
        }
        return (sector < 0 ? sector + 6 : sector) / 6
    }

    /// Сначала усиливаем сам цвет и лишь потом подмешиваем белый: так он меньше блёкнет.
    private static func visibleOnBlack(_ color: SIMD3<Double>) -> SIMD3<Double> {
        let vivid = color / max(color.max(), minBrightness)
        let missing = minLuminance - luminance(of: vivid)
        guard missing > 0 else { return luminance(of: color) > minLuminance ? color : vivid }
        // Яркость растёт вместе с долей белого, поэтому нужную долю ищем делением пополам.
        var range = 0.0...1.0
        for _ in 0..<8 {
            let middle = (range.lowerBound + range.upperBound) / 2
            let isEnough = luminance(of: mix(vivid, white: middle)) > minLuminance
            range = isEnough ? range.lowerBound...middle : middle...range.upperBound
        }
        return mix(vivid, white: range.upperBound)
    }

    private static func mix(_ color: SIMD3<Double>, white share: Double) -> SIMD3<Double> {
        color * (1 - share) + SIMD3(repeating: share)
    }

    static func luminance(of color: SIMD3<Double>) -> Double {
        func linear(_ value: Double) -> Double {
            value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(color.x) + 0.7152 * linear(color.y) + 0.0722 * linear(color.z)
    }
}

import CoreGraphics
import Testing
@testable import NookCore

struct ArtworkTintTests {
    private typealias RGB = SIMD3<Double>

    /// Полосы заданной ширины слева направо.
    private func tint(_ stripes: [(RGB, share: Double)]) throws -> RGB? {
        let size = 200
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(CGContext(
            data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        var x = 0.0
        for (color, share) in stripes {
            context.setFillColor(CGColor(srgbRed: color.x, green: color.y, blue: color.z, alpha: 1))
            context.fill(CGRect(x: x, y: 0, width: share * Double(size), height: Double(size)))
            x += share * Double(size)
        }
        let image = try #require(context.makeImage())
        let color = ArtworkTint.color(of: image)
        return color?.components.map { RGB($0[0], $0[1], $0[2]) }
    }

    @Test func picksMainColorNotBackground() throws {
        let found = try tint([(RGB(0.05, 0.05, 0.05), 0.6), (RGB(0.9, 0.5, 0.1), 0.3), (RGB(0.2, 0.7, 0.3), 0.1)])
        let color = try #require(found)
        #expect(color.x > color.y && color.y > color.z)
    }

    @Test func keepsBrightColorAsIs() throws {
        let found = try tint([(RGB(0.3, 0.8, 0.9), 1)])
        let color = try #require(found)
        #expect(abs(color.x - 0.3) < 0.02 && abs(color.y - 0.8) < 0.02 && abs(color.z - 0.9) < 0.02)
    }

    @Test func colorlessArtworkHasNoTint() throws {
        #expect(try tint([(RGB(0, 0, 0), 0.5), (RGB(1, 1, 1), 0.5)]) == nil)
        #expect(try tint([(RGB(0.5, 0.48, 0.46), 1)]) == nil)
        #expect(try tint([(RGB(0.5, 0.5, 0.5), 0.99), (RGB(1, 0, 0), 0.01)]) == nil)
    }

    @Test func smallBrightAccentIsEnough() throws {
        #expect(try tint([(RGB(0, 0, 0), 0.9), (RGB(1, 0, 0), 0.1)]) != nil)
    }

    @Test(arguments: [SIMD3(0.0, 0.0, 1.0), SIMD3(0.3, 0.0, 0.05), SIMD3(0.1, 0.05, 0.3), SIMD3(1.0, 0.0, 0.0)])
    func darkColorBecomesVisibleOnBlack(_ source: SIMD3<Double>) throws {
        let found = try tint([(source, 1)])
        let color = try #require(found)
        #expect(ArtworkTint.luminance(of: color) > 0.24)
        // Оттенок прежний: главный канал остался главным.
        #expect((0..<3).max { color[$0] < color[$1] } == (0..<3).max { source[$0] < source[$1] })
    }

    /// Красный лежит на стыке начала и конца круга оттенков.
    @Test func redsOnBothSidesOfHueCircleAddUp() throws {
        let found = try tint([(RGB(0.9, 0.1, 0.15), 0.3), (RGB(0.9, 0.15, 0.1), 0.3), (RGB(0.1, 0.7, 0.2), 0.4)])
        let color = try #require(found)
        #expect(color.x > color.y && color.x > color.z)
    }
}

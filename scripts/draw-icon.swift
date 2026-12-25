// Рисует иконку приложения во всех размерах. Запуск из корня проекта:
//   swift scripts/draw-icon.swift
import AppKit
import SwiftUI

/// Островок, свисающий с верхнего края, с вогнутыми уголками.
struct Island: Shape {
    let ear: CGFloat
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        let left = rect.minX + ear, right = rect.maxX - ear, bottom = rect.maxY
        // Насколько близко к углу стоят опорные точки: так скругление плавнее дуги.
        let handle = radius * 0.4
        var path = Path()
        path.move(to: rect.origin)
        path.addQuadCurve(to: CGPoint(x: left, y: rect.minY + ear), control: CGPoint(x: left, y: rect.minY))
        path.addLine(to: CGPoint(x: left, y: bottom - radius))
        path.addCurve(
            to: CGPoint(x: left + radius, y: bottom),
            control1: CGPoint(x: left, y: bottom - handle), control2: CGPoint(x: left + handle, y: bottom)
        )
        path.addLine(to: CGPoint(x: right - radius, y: bottom))
        path.addCurve(
            to: CGPoint(x: right, y: bottom - radius),
            control1: CGPoint(x: right - handle, y: bottom), control2: CGPoint(x: right, y: bottom - handle)
        )
        path.addLine(to: CGPoint(x: right, y: rect.minY + ear))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY), control: CGPoint(x: right, y: rect.minY))
        path.closeSubpath()
        return path
    }
}

struct Eye: View {
    var body: some View {
        ZStack {
            Capsule().fill(.white).frame(width: 150, height: 190)
            Circle().fill(.black).frame(width: 88)
                .overlay { Circle().fill(.white).frame(width: 28).offset(x: 16, y: -18) }
                .offset(x: 14, y: 34)
        }
    }
}

/// Плитка 824 на поле 1024, как в шаблоне Apple для macOS.
struct Icon: View {
    private let tile = RoundedRectangle(cornerRadius: 185, style: .continuous)

    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(
                colors: [Color(red: 0.5, green: 0.88, blue: 1), Color(red: 0.24, green: 0.48, blue: 1)],
                startPoint: .top, endPoint: .bottom
            )
            Circle().fill(.white).frame(width: 500).blur(radius: 140).offset(x: -200, y: 480).opacity(0.45)
            Island(ear: 56, radius: 180)
                .frame(width: 700, height: 470)
                .shadow(color: Color(red: 0.04, green: 0.16, blue: 0.5).opacity(0.5), radius: 34, y: 22)
            HStack(spacing: 56) {
                Eye()
                Eye()
            }
            .offset(y: 190)
        }
        .foregroundStyle(.black)
        .frame(width: 824, height: 824)
        .clipShape(tile)
        .overlay {
            tile.strokeBorder(
                LinearGradient(colors: [.white.opacity(0.35), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom),
                lineWidth: 3
            )
        }
        .background { tile.fill(.black).shadow(color: .black.opacity(0.35), radius: 14, y: 12) }
        .frame(width: 1024, height: 1024)
    }
}

@MainActor
func drawAll() throws {
    let folder = URL(filePath: "Nook/Assets.xcassets/AppIcon.appiconset")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let renderer = ImageRenderer(content: Icon())
    var images: [[String: String]] = []
    for points in [16, 32, 128, 256, 512] {
        for scale in [1, 2] {
            let name = "icon_\(points)@\(scale)x.png"
            renderer.scale = CGFloat(points * scale) / 1024
            guard let image = renderer.cgImage,
                  let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
            else { fatalError("Не удалось нарисовать \(name)") }
            try png.write(to: folder.appending(path: name))
            images.append(["idiom": "mac", "size": "\(points)x\(points)", "scale": "\(scale)x", "filename": name])
        }
    }
    let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
    try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
        .write(to: folder.appending(path: "Contents.json"))
}

try MainActor.assumeIsolated { try drawAll() }

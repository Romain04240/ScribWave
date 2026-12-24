// ScribWave replaces the inherited symbol with its own speech-bubble waveform.
import AppKit
import SwiftUI

struct BrandMark: View {
    var size: CGFloat = 34

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.225, style: .continuous)
            .fill(LinearGradient(
                colors: [Color(red: 0.075, green: 0.18, blue: 0.31),
                         Color(red: 0.025, green: 0.065, blue: 0.14)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            ))
            .overlay {
                BrandGlyph()
                    .stroke(style: StrokeStyle(lineWidth: size * 0.047, lineCap: .round, lineJoin: .round))
                    .foregroundStyle(LinearGradient(
                        stops: [.init(color: Color(red: 0.30, green: 0.97, blue: 0.76), location: 0.66),
                                .init(color: Color(red: 1, green: 0.84, blue: 0.60), location: 0.94)],
                        startPoint: .leading, endPoint: .trailing
                    ))
            }
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

struct BrandGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
        }

        return Path { path in
            path.move(to: point(0.82, 0.40))
            path.addCurve(to: point(0.18, 0.47), control1: point(0.72, 0.10), control2: point(0.22, 0.12))
            path.addQuadCurve(to: point(0.26, 0.69), control: point(0.16, 0.59))
            path.addLine(to: point(0.22, 0.81))
            path.addLine(to: point(0.36, 0.75))
            path.addCurve(to: point(0.81, 0.62), control1: point(0.54, 0.85), control2: point(0.74, 0.76))

            path.move(to: point(0.29, 0.51))
            path.addLine(to: point(0.36, 0.51))
            path.addLine(to: point(0.42, 0.38))
            path.addLine(to: point(0.49, 0.61))
            path.addLine(to: point(0.55, 0.43))
            path.addLine(to: point(0.61, 0.51))
            path.addLine(to: point(0.79, 0.51))
        }
    }
}

extension BrandGlyph {
    @MainActor static let menuBarImage: NSImage = {
        let tile: CGFloat = 23
        let lineWidth: CGFloat = 1.25
        let glyph = BrandGlyph().path(in: CGRect(x: 0, y: 0, width: tile, height: tile))
        let bounds = glyph.boundingRect.insetBy(dx: -lineWidth / 2, dy: -lineWidth / 2)
        let image = NSImage(size: bounds.size, flipped: true) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.translateBy(x: -bounds.minX, y: -bounds.minY)
            context.addPath(glyph.cgPath)
            context.setLineWidth(lineWidth)
            context.setLineCap(.round)
            context.setLineJoin(.round)
            context.strokePath()
            return true
        }
        image.isTemplate = true
        return image
    }()
}

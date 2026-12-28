import QuartzCore
import SwiftUI

struct Vinyl: OrbArtwork {
    var palette: [Color] { [0xfff9ed, 0xf8f5ee, 0x9faec4, 0xfff9ed].map(color) }

    func drawShell(in context: inout GraphicsContext) {
        let disc = disk(at: center, radius: 41.5)
        glow(in: &context, at: center, radius: 50, color: .black.opacity(0.85))
        context.fill(disc, with: .conicGradient(
            Gradient(colors: [0x18171c, 0x565760, 0x19191e, 0x09090d, 0x46484e, 0x141315, 0x18171c].map(color)),
            center: center, angle: .degrees(35)))
        context.stroke(disc, with: .color(.white.opacity(0.51)), lineWidth: 0.6)
        for i in 0..<22 {
            let radius = 19 + Double(i)
            let paint = Color.white.opacity(i.isMultiple(of: 6) ? 0.33 : 0.15)
            context.stroke(disk(at: center, radius: radius), with: .color(paint), lineWidth: 0.4)
        }
        context.fill(disk(at: center, radius: 18.8), with: .radialGradient(
            Gradient(colors: [0x7a0925, 0xd5253e, 0xf45640].map(color)),
            center: center, startRadius: 5, endRadius: 19))
        context.stroke(disk(at: center, radius: 17), with: .color(.white.opacity(0.48)), lineWidth: 0.4)
    }

    @MainActor
    func install(in stage: OrbStage) {
        stage.spin(in: stage.motion.bounds.insetBy(dx: 14, dy: 14), seconds: 12) { context in
            let flash = Color.white.opacity(0.32)
            for i in 0..<2 {
                let angle = 0.6 + .pi * Double(i)
                var band = Path()
                band.addArc(center: center, radius: 29.8, startAngle: .radians(angle - 0.54),
                            endAngle: .radians(angle + 0.54), clockwise: false)
                let sheen = Gradient(colors: [.clear, flash, .white.opacity(0.06), flash.opacity(0.5), .clear])
                context.stroke(band, with: .linearGradient(sheen,
                    startPoint: point(radius: 30, angle: angle - 0.54),
                    endPoint: point(radius: 30, angle: angle + 0.54)), lineWidth: 21.4)
            }
            for i in 0..<3 {
                let p = point(radius: 14, angle: -1.7 + Double(i) * 0.14)
                context.fill(disk(at: p, radius: 0.57), with: .color(.white.opacity(0.72)))
            }
        }
        stage.texture(draw: tonearm)
    }

    private func tonearm(in context: inout GraphicsContext) {
        let pivot = CGPoint(x: 94, y: 26)
        let steel = GraphicsContext.Shading.linearGradient(
            Gradient(colors: [0xfefdf9, 0x7f838e, 0xffffff, 0x9897a4].map(color)),
            startPoint: CGPoint(x: 90, y: 21), endPoint: CGPoint(x: 98, y: 31))
        context.fill(disk(at: pivot, radius: 6), with: .color(color(0x161820)))
        context.fill(disk(at: pivot, radius: 5), with: steel)
        let arm = path([(94, 26), (89, 35), (79, 41)])
        context.stroke(arm, with: .color(.black.opacity(0.8)),
                       style: StrokeStyle(lineWidth: 4.8, lineCap: .round, lineJoin: .round))
        context.stroke(arm, with: steel, style: StrokeStyle(lineWidth: 2.7, lineCap: .round, lineJoin: .round))
        context.fill(disk(at: pivot, radius: 2.1), with: .color(color(0x35363d)))
        context.translateBy(x: 79, y: 41)
        context.rotate(by: .degrees(-32))
        context.fill(Path(roundedRect: CGRect(x: -4, y: -3.2, width: 9, height: 6.4), cornerRadius: 1.2),
                     with: .color(color(0x090a0e)))
        context.fill(Path(CGRect(x: -4, y: -2, width: 6, height: 4)), with: .color(color(0xef3445)))
        context.fill(Path(CGRect(x: -4, y: -2, width: 6, height: 1)), with: .color(color(0xffafa5)))
    }
}

import AppKit
import QuartzCore
import SwiftUI

struct Sakura: OrbArtwork {
    var palette: [Color] { [0xffd6de, 0xff85ad, 0xed5194, 0xffd6de].map(color) }

    func drawShell(in context: inout GraphicsContext) {
        let shell = disk(at: center, radius: 38.5)
        glow(in: &context, at: center, radius: 53, color: color(0xe54180).opacity(0.45))
        context.fill(shell, with: .radialGradient(
            Gradient(colors: [0x190e20, 0x301028, 0x661739, 0x3d122c].map(color)),
            center: center, startRadius: 10, endRadius: 39))
        context.stroke(shell, with: .linearGradient(
            Gradient(colors: [color(0xffc1da), color(0xb84269), color(0xff97bd)]),
            startPoint: CGPoint(x: 39, y: 23), endPoint: CGPoint(x: 74, y: 88)), lineWidth: 0.65)
        moon(in: &context)
        for i in 0..<17 {
            let p = point(radius: 26 + 3 * sin(Double(i) * 5.15), angle: Double(i) * 2.4)
            let size = 0.55 + 0.3 * sin(Double(i) * 1.6)
            context.fill(disk(at: p, radius: size), with: .color(color(0xffbfd9).opacity(0.52)))
        }
        branch(in: &context, flowering: true)
        var opposite = context
        opposite.translateBy(x: 117, y: 107)
        opposite.rotate(by: .radians(.pi - 0.12))
        opposite.scaleBy(x: 0.94, y: 0.94)
        branch(in: &opposite, flowering: false)
    }

    private func moon(in context: inout GraphicsContext) {
        let moon = CGPoint(x: 65, y: 35)
        glow(in: &context, at: moon, radius: 16, color: color(0xff7da1).opacity(0.5))
        context.fill(disk(at: moon, radius: 5.6), with: .linearGradient(
            Gradient(colors: [color(0xfff3db), color(0xff8c9e)]),
            startPoint: CGPoint(x: 65, y: 31), endPoint: CGPoint(x: 65, y: 41)))
        let mist = GraphicsContext.Shading.linearGradient(
            Gradient(colors: [.clear, color(0xbd4765), .clear]),
            startPoint: CGPoint(x: 45, y: 37), endPoint: CGPoint(x: 73, y: 37))
        context.stroke(path([(45, 37), (73, 37)]), with: mist, lineWidth: 1.3)
        context.stroke(path([(50, 39.5), (70, 39.5)]), with: mist, lineWidth: 0.6)
        for i in 0..<7 {
            let y = 74 + Double(i) * 1.4
            let x = 63 + sin(Double(i) * 4.6) * 2
            let r = 2 + Double(i) * 0.8
            context.stroke(path([(x - r, y), (x + r, y)]),
                           with: .color(color(0xff97a6).opacity(0.5 - 0.04 * Double(i))), lineWidth: 0.7)
        }
    }

    private func branch(in context: inout GraphicsContext, flowering: Bool) {
        var wood = Path()
        wood.move(to: CGPoint(x: 19, y: 55))
        wood.addCurve(to: CGPoint(x: 27, y: 24), control1: CGPoint(x: 10, y: 39),
                      control2: CGPoint(x: 22, y: 34))
        wood.addQuadCurve(to: CGPoint(x: 49, y: 13), control: CGPoint(x: 36, y: 16))
        wood.move(to: CGPoint(x: 14, y: 46))
        wood.addQuadCurve(to: CGPoint(x: 21, y: 39), control: CGPoint(x: 17, y: 40))
        wood.move(to: CGPoint(x: 19, y: 34))
        wood.addQuadCurve(to: CGPoint(x: 16, y: 23), control: CGPoint(x: 19, y: 27))
        context.stroke(wood, with: .color(color(0x371225)), lineWidth: 1.9)
        context.stroke(wood, with: .color(color(0xcd6686)), lineWidth: 0.65)
        for bud in [CGPoint(x: 16, y: 23), CGPoint(x: 48, y: 13), CGPoint(x: 16, y: 48), CGPoint(x: 21, y: 39)] {
            context.fill(disk(at: bud, radius: 1.6), with: .color(color(0xee6894)))
            context.fill(disk(at: CGPoint(x: bud.x - 0.4, y: bud.y - 0.5), radius: 0.8),
                         with: .color(color(0xffcdce)))
        }
        if flowering {
            blossom(in: &context, at: CGPoint(x: 21, y: 39), radius: 3.9, rotation: 0.5)
        }
        blossom(in: &context, at: CGPoint(x: 15, y: 34), radius: flowering ? 5.1 : 3.9, rotation: -0.4)
        blossom(in: &context, at: CGPoint(x: 38, y: 17), radius: flowering ? 5.4 : 6.8, rotation: 0.35)
        blossom(in: &context, at: CGPoint(x: 26, y: 25), radius: flowering ? 8.4 : 6.1, rotation: -0.09)
    }

    private func blossom(in context: inout GraphicsContext, at point: CGPoint, radius: Double, rotation: Double) {
        glow(in: &context, at: point, radius: radius * 1.7, color: color(0xff4d81).opacity(0.65))
        var flower = context
        flower.translateBy(x: point.x, y: point.y)
        flower.rotate(by: .radians(rotation))
        flower.scaleBy(x: radius, y: radius)
        for i in 0..<5 {
            var leaf = flower
            leaf.scaleBy(x: 1, y: 0.96 + 0.09 * cos(Double(i) * 3.7))
            petal(in: &leaf)
            flower.rotate(by: .degrees(72))
        }
        for _ in 0..<8 {
            flower.fill(disk(at: CGPoint(x: 0, y: -0.22), radius: 0.052), with: .color(color(0xffce7c)))
            flower.rotate(by: .degrees(45))
        }
        flower.fill(disk(at: .zero, radius: 0.12), with: .color(color(0xffede2)))
    }

    private func petal(in context: inout GraphicsContext) {
        var shape = Path()
        shape.move(to: .zero)
        shape.addCurve(to: CGPoint(x: -0.14, y: -1), control1: CGPoint(x: -0.39, y: -0.26),
                       control2: CGPoint(x: -0.67, y: -0.96))
        shape.addLine(to: CGPoint(x: 0, y: -0.83))
        shape.addLine(to: CGPoint(x: 0.14, y: -1))
        shape.addCurve(to: .zero, control1: CGPoint(x: 0.72, y: -0.93),
                       control2: CGPoint(x: 0.31, y: -0.21))
        context.fill(shape, with: .linearGradient(
            Gradient(colors: [0xbc255a, 0xff96b6, 0xffedf0].map(color)),
            startPoint: .zero, endPoint: CGPoint(x: -0.11, y: -1)))
    }

    @MainActor
    func install(in stage: OrbStage) {
        // Shared petal texture, staggered loops. The two lanes keep the number clear.
        let frame = stage.motion.bounds.insetBy(dx: 52, dy: 52)
        let sprite = stage.texture(in: frame) { context in
            context.translateBy(x: center.x, y: center.y + 2.5)
            context.scaleBy(x: 4.5, y: 5)
            petal(in: &context)
        }
        for i in 0..<6 {
            let leaf = i == 0 ? sprite : CALayer()
            if i != 0 {
                leaf.bounds = sprite.bounds
                leaf.contents = sprite.contents
                stage.motion.addSublayer(leaf)
            }
            let lane = i.isMultiple(of: 2) ? 28.0 : 84.0
            let shift = Double(i) * 2.3
            var path: [CGPoint] = []
            for j in 0...40 {
                let t = Double(j) / 40
                let x = lane + 5 * sin(shift + t * 2 * .pi) + 14 * (t - 0.5)
                path.append(CGPoint(x: x, y: 92 - 72 * t))
            }
            let fall = CAKeyframeAnimation(keyPath: "position")
            fall.values = path.map { NSValue(point: $0) }
            let twirl = CABasicAnimation(keyPath: "transform.rotation.z")
            twirl.fromValue = shift
            twirl.toValue = shift + (i.isMultiple(of: 2) ? 6 : -6)
            let fade = CAKeyframeAnimation(keyPath: "opacity")
            fade.values = [0, 0.84, 0.7, 0]
            fade.keyTimes = [0, 0.16, 0.8, 1]
            let drift = CAAnimationGroup()
            drift.duration = 6.3 + Double(i) * 0.57
            let index = (i * 7 + 4) % 40
            drift.timeOffset = Double(index) / 40 * drift.duration
            drift.repeatCount = .infinity
            for animation in [fall, twirl, fade] { animation.duration = drift.duration }
            drift.animations = [fall, twirl, fade]
            leaf.position = path[index]
            leaf.opacity = 0.7
            leaf.setAffineTransform(CGAffineTransform(rotationAngle: shift))
            leaf.add(drift, forKey: "drift")
        }
    }
}
